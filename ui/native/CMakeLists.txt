cmake_minimum_required(VERSION 3.21)
project(zynith-native LANGUAGES C CXX)

# Zynith.Native: the in-process C++ half of the UI. Only what QML should not do itself — compositor event
# parsing, sampling, signal processing, validated config writes. Built against Qt's public API, so it survives Qt minor updates — but for one QPA call (see BlurSurface below).

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(QT_NO_PRIVATE_MODULE_WARNING ON)
find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui GuiPrivate Qml Quick Network DBus)
find_package(PkgConfig REQUIRED)
pkg_check_modules(PIPEWIRE REQUIRED IMPORTED_TARGET libpipewire-0.3)
pkg_check_modules(TOMLPP REQUIRED IMPORTED_TARGET tomlplusplus)
pkg_check_modules(WAYLAND REQUIRED IMPORTED_TARGET wayland-client)
pkg_get_variable(WAYLAND_PROTOCOLS_DIR wayland-protocols pkgdatadir)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)

# ext-background-effect-v1 (BlurSurface), generated from the system's wayland-protocols
set(BLUR_XML ${WAYLAND_PROTOCOLS_DIR}/staging/ext-background-effect/ext-background-effect-v1.xml)
set(BLUR_GEN ${CMAKE_CURRENT_BINARY_DIR}/protocols)
file(MAKE_DIRECTORY ${BLUR_GEN})
add_custom_command(
    OUTPUT ${BLUR_GEN}/ext-background-effect-v1-client-protocol.h ${BLUR_GEN}/ext-background-effect-v1-protocol.c
    COMMAND ${WAYLAND_SCANNER} client-header ${BLUR_XML} ${BLUR_GEN}/ext-background-effect-v1-client-protocol.h
    COMMAND ${WAYLAND_SCANNER} private-code ${BLUR_XML} ${BLUR_GEN}/ext-background-effect-v1-protocol.c
    DEPENDS ${BLUR_XML})
qt_standard_project_setup(REQUIRES 6.5)

qt_add_library(zynith_native SHARED)
qt_add_qml_module(zynith_native
    URI Zynith.Native
    VERSION 1.0
    PLUGIN_TARGET zynith_nativeplugin
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/Zynith/Native
    SOURCES
        src/niri_state.h src/niri_state.cpp
        src/audio_spectrum.h src/audio_spectrum.cpp
        src/niri_config.h src/niri_config.cpp src/niri_paths.h
        src/network_state.h src/network_state.cpp
        src/backlight.h src/backlight.cpp
        src/core_client.h src/core_client.cpp
        src/config_file.h src/config_file.cpp
        src/command_server.h src/command_server.cpp
        src/thumbnails.h src/thumbnails.cpp
        src/private_store.h src/private_store.cpp
        src/spectrum_bars.h src/spectrum_bars.cpp
        src/display_config.h src/display_config.cpp
        src/frame_probe.h src/frame_probe.cpp
        src/account.h src/account.cpp
        src/blur_surface.h src/blur_surface.cpp
        ${BLUR_GEN}/ext-background-effect-v1-client-protocol.h ${BLUR_GEN}/ext-background-effect-v1-protocol.c
)

target_include_directories(zynith_native PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src ${BLUR_GEN})
target_compile_options(zynith_native PRIVATE -Wall -Wextra)
target_link_libraries(zynith_native PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Network Qt6::DBus PkgConfig::PIPEWIRE PkgConfig::TOMLPP PkgConfig::WAYLAND
    # one QPA call, QPlatformNativeInterface::nativeResourceForWindow("surface"), for the window's wl_surface
    # (BlurSurface); stable since Qt 5, the only private header used
    Qt6::GuiPrivate)

# backing library and plugin live side by side in the module directory
set_target_properties(zynith_native PROPERTIES LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/Zynith/Native)
set_target_properties(zynith_nativeplugin PROPERTIES BUILD_RPATH "$ORIGIN" INSTALL_RPATH "$ORIGIN")
