#pragma once

#include <QFileInfo>
#include <QStandardPaths>
#include <QString>

// niri's config file for this session: $NIRI_CONFIG (the Zynith session sets it) or the default config.kdl.
inline QString niriConfigFile() {
    const QString env = qEnvironmentVariable("NIRI_CONFIG");
    if (!env.isEmpty())
        return QFileInfo(env).absoluteFilePath();
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/niri/config.kdl");
}

inline QString niriConfigDir() { return QFileInfo(niriConfigFile()).absolutePath(); }
