// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QWindow>
#include <array>
#include <memory>

namespace caelestia::services {

class EdgeZones : public QObject {
    Q_OBJECT
    QML_ELEMENT

public:
    using QObject::QObject;
    Q_INVOKABLE bool update(const QString& output, int left, int top, int right, int bottom);

private:
    std::array<std::unique_ptr<QWindow>, 4> m_windows;
};

} // namespace caelestia::services
