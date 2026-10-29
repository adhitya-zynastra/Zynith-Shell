#include "blur_surface.h"

#include <QGuiApplication>
#include <QMutex>
#include <QMutexLocker>
#include <QPlatformSurfaceEvent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRect>
#include <QVector>
#include <QtGui/qguiapplication_platform.h>
#include <qpa/qplatformnativeinterface.h>
#include <qpa/qplatformwindow.h>

#include <wayland-client.h>

#include "ext-background-effect-v1-client-protocol.h"

namespace {

// the protocol's globals, bound once on the GUI thread on a queue of our own (only the manager's capabilities event
// is ever sent to it, during the binding roundtrips)
struct Globals {
    wl_compositor* compositor = nullptr;
    ext_background_effect_manager_v1* manager = nullptr;
    bool blur = false;
};

void onCapabilities(void* data, ext_background_effect_manager_v1*, uint32_t caps) {
    static_cast<Globals*>(data)->blur = caps & EXT_BACKGROUND_EFFECT_MANAGER_V1_CAPABILITY_BLUR;
}
const ext_background_effect_manager_v1_listener kManagerListener = {onCapabilities};

void onGlobal(void* data, wl_registry* registry, uint32_t name, const char* interface, uint32_t) {
    auto* g = static_cast<Globals*>(data);
    if (qstrcmp(interface, ext_background_effect_manager_v1_interface.name) == 0 && !g->manager) {
        g->manager = static_cast<ext_background_effect_manager_v1*>(wl_registry_bind(registry, name, &ext_background_effect_manager_v1_interface, 1));
        ext_background_effect_manager_v1_add_listener(g->manager, &kManagerListener, g);
    }
}
void onGlobalRemove(void*, wl_registry*, uint32_t) {}
const wl_registry_listener kRegistryListener = {onGlobal, onGlobalRemove};

Globals& globals() {
    static Globals g = [] {
        Globals out;
        auto* app = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>() : nullptr;
        if (!app || !app->display() || !app->compositor())
            return out;
        wl_display* display = app->display();
        out.compositor = app->compositor();
        wl_event_queue* queue = wl_display_create_queue(display);
        auto* wrapped = static_cast<wl_display*>(wl_proxy_create_wrapper(display));
        wl_proxy_set_queue(reinterpret_cast<wl_proxy*>(wrapped), queue);
        wl_registry* registry = wl_display_get_registry(wrapped);
        wl_proxy_wrapper_destroy(wrapped);
        wl_registry_add_listener(registry, &kRegistryListener, &out);
        // the globals, then the manager's capabilities
        wl_display_roundtrip_queue(display, queue);
        if (out.manager)
            wl_display_roundtrip_queue(display, queue);
        wl_registry_destroy(registry);
        return out;
    }();
    return g;
}

} // namespace

struct BlurSurface::Shared {
    QMutex lock;
    QQuickWindow* window = nullptr;
    // GUI thread: the region as it is now
    QVector<QRect> gui;
    // the region the frame being rendered was built with (taken while the GUI thread is blocked for its sync)
    QVector<QRect> frame;
    // what the compositor has
    QVector<QRect> sent;
    bool everSent = false;
    ext_background_effect_surface_v1* effect = nullptr;
    wl_surface* surface = nullptr;

    void latch() {
        QMutexLocker l(&lock);
        frame = gui;
    }
    // render thread, before the frame is presented: its region joins its commit
    void send() {
        QMutexLocker l(&lock);
        if (everSent && frame == sent)
            return;
        Globals& g = globals();
        if (!g.manager || !window)
            return;
        auto* native = QGuiApplication::platformNativeInterface();
        auto* surf = native ? static_cast<wl_surface*>(native->nativeResourceForWindow("surface", window)) : nullptr;
        if (!surf)
            return;
        if (effect && surf != surface) {
            ext_background_effect_surface_v1_destroy(effect);
            effect = nullptr;
        }
        if (!effect) {
            if (frame.isEmpty())
                return;
            effect = ext_background_effect_manager_v1_get_background_effect(g.manager, surf);
            surface = surf;
        }
        if (frame.isEmpty()) {
            ext_background_effect_surface_v1_set_blur_region(effect, nullptr);
        } else {
            wl_region* region = wl_compositor_create_region(g.compositor);
            for (const QRect& r : frame)
                wl_region_add(region, r.x(), r.y(), r.width(), r.height());
            ext_background_effect_surface_v1_set_blur_region(effect, region);
            wl_region_destroy(region);
        }
        sent = frame;
        everSent = true;
    }
    // GUI thread: the surface is going (or this object is): the effect must go first
    void release() {
        QMutexLocker l(&lock);
        if (effect)
            ext_background_effect_surface_v1_destroy(effect);
        effect = nullptr;
        surface = nullptr;
        sent.clear();
        everSent = false;
    }
};

BlurSurface::BlurSurface(QObject* parent)
    : QObject(parent)
    , m_shared(std::make_shared<Shared>()) {}

BlurSurface::~BlurSurface() {
    detach();
}

bool BlurSurface::supported() const {
    const Globals& g = globals();
    return g.manager && g.blur;
}

void BlurSurface::setItem(QQuickItem* item) {
    if (item == m_item)
        return;
    if (m_item)
        disconnect(m_itemWindow);
    m_item = item;
    if (m_item)
        m_itemWindow = connect(m_item, &QQuickItem::windowChanged, this, [this](QQuickWindow*) {
            detach();
            attach();
        });
    detach();
    attach();
    emit itemChanged();
}

void BlurSurface::setStrips(const QVariantList& strips) {
    m_strips = strips;
    // window coordinates to the surface's (they differ only under Qt's own scale factor)
    qreal factor = 1;
    if (m_window && m_window->handle() && m_window->handle()->devicePixelRatio() > 0)
        factor = m_window->devicePixelRatio() / m_window->handle()->devicePixelRatio();
    QVector<QRect> rects;
    rects.reserve(strips.size());
    for (const QVariant& v : strips) {
        const QVariantMap m = v.toMap();
        const QRect r(qRound(m.value("x").toDouble() * factor), qRound(m.value("y").toDouble() * factor), qRound(m.value("w").toDouble() * factor),
                      qRound(m.value("h").toDouble() * factor));
        if (r.width() > 0 && r.height() > 0)
            rects.append(r);
    }
    {
        QMutexLocker l(&m_shared->lock);
        if (rects == m_shared->gui)
            return;
        m_shared->gui = rects;
    }
    emit stripsChanged();
    // a region that changes without the picture changing still needs a frame to travel with
    if (m_window)
        m_window->update();
}

void BlurSurface::attach() {
    QQuickWindow* win = m_item ? m_item->window() : nullptr;
    if (!win)
        return;
    m_window = win;
    {
        QMutexLocker l(&m_shared->lock);
        m_shared->window = win;
    }
    win->installEventFilter(this);
    // direct: on the thread that runs the phase — sync with the GUI thread blocked, then rendering before present
    std::shared_ptr<Shared> shared = m_shared;
    m_connections << connect(win, &QQuickWindow::beforeSynchronizing, this, [shared]() { shared->latch(); }, Qt::DirectConnection)
                  << connect(win, &QQuickWindow::beforeRendering, this, [shared]() { shared->send(); }, Qt::DirectConnection);
    win->update();
}

void BlurSurface::detach() {
    for (const auto& c : m_connections)
        disconnect(c);
    m_connections.clear();
    if (m_window)
        m_window->removeEventFilter(this);
    m_shared->release();
    {
        QMutexLocker l(&m_shared->lock);
        m_shared->window = nullptr;
    }
    m_window = nullptr;
}

bool BlurSurface::eventFilter(QObject* watched, QEvent* event) {
    if (watched == m_window && event->type() == QEvent::PlatformSurface
        && static_cast<QPlatformSurfaceEvent*>(event)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)
        m_shared->release();
    return false;
}
