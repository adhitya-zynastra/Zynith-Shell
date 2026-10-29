#pragma once

#include <QList>
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <memory>

class QQuickWindow;

// The compositor's blur behind one window (ext-background-effect-v1), committed with the frame it belongs to.
//
// Quickshell's BackgroundEffect sends a window's region when the GUI thread polishes. Under the threaded render loop
// the GUI thread prepares the next frame while the render thread is still presenting the last one, so a region sent
// at polish could be committed with the buffer before it: behind a surface that grows or moves, the blur ran a frame
// ahead of the picture (frosted wallpaper past the card's edge) or a frame behind (a band of card with nothing
// blurred under it — grey over a bright window). Here the region a frame was built with is taken while the GUI thread
// is blocked for that frame's sync, and sent from the render thread before the frame is presented, so the buffer and
// its region reach the compositor in one commit (the native shell set both itself, together).
//
//   item: any item in the window (its window is the one blurred)
//   strips: [{x, y, w, h}] in the window's coordinates, whole pixels; their union is the region; empty: no blur
//   supported: the compositor offers the protocol and its blur
class BlurSurface : public QObject {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QQuickItem* item READ item WRITE setItem NOTIFY itemChanged)
    Q_PROPERTY(QVariantList strips READ strips WRITE setStrips NOTIFY stripsChanged)
    Q_PROPERTY(bool supported READ supported CONSTANT)

public:
    explicit BlurSurface(QObject* parent = nullptr);
    ~BlurSurface() override;

    QQuickItem* item() const { return m_item; }
    void setItem(QQuickItem* item);
    QVariantList strips() const { return m_strips; }
    void setStrips(const QVariantList& strips);
    bool supported() const;

    struct Shared;

signals:
    void itemChanged();
    void stripsChanged();

protected:
    bool eventFilter(QObject* watched, QEvent* event) override;

private:
    void attach();
    void detach();

    QPointer<QQuickItem> m_item;
    QPointer<QQuickWindow> m_window;
    QMetaObject::Connection m_itemWindow;
    QList<QMetaObject::Connection> m_connections;
    QVariantList m_strips;
    // what the render thread reads; kept alive by its connections while a frame is in flight
    std::shared_ptr<Shared> m_shared;
};
