// SPDX-License-Identifier: GPL-3.0-only
#include "edgezones.hpp"

#ifdef CAELESTIA_HAVE_LAYER_SHELL_QT
#include <LayerShellQt/Window>
#include <QGuiApplication>
#include <QPainter>
#include <QRasterWindow>
#include <QScreen>
#endif

namespace caelestia::services {

#ifdef CAELESTIA_HAVE_LAYER_SHELL_QT
namespace {
// These surfaces only reserve work area. A raster buffer avoids a Qt Quick
// render thread and graphics context for each transparent pixel.
class EdgeWindow final : public QRasterWindow {
    void paintEvent(QPaintEvent*) override {
        QPainter painter(this);
        painter.setCompositionMode(QPainter::CompositionMode_Source);
        painter.fillRect(0, 0, width(), height(), Qt::transparent);
    }
};
} // namespace

bool EdgeZones::update(const QString& output, int left, int top, int right, int bottom) {
    using Layer = LayerShellQt::Window;
    QScreen* screen = nullptr;
    for (auto* candidate : QGuiApplication::screens()) {
        if (candidate->name() == output) {
            screen = candidate;
            break;
        }
    }
    if (!screen || !QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        m_windows = {};
        return false;
    }

    constexpr std::array edges{Layer::AnchorLeft, Layer::AnchorTop, Layer::AnchorRight, Layer::AnchorBottom};
    const std::array sizes{left, top, right, bottom};
    for (size_t i = 0; i < edges.size(); ++i) {
        auto& window = m_windows[i];
        if (sizes[i] <= 0) {
            window.reset();
            continue;
        }
        if (!window || window->screen() != screen) {
            window = std::make_unique<EdgeWindow>();
            window->setScreen(screen);
            window->setFlags(Qt::FramelessWindowHint | Qt::WindowTransparentForInput | Qt::WindowDoesNotAcceptFocus);
            auto format = window->format();
            format.setAlphaBufferSize(8);
            window->setFormat(format);
            window->resize(1, 1);
            auto* layer = Layer::get(window.get());
            layer->setScreen(screen);
            layer->setScope(QStringLiteral("panel"));
            layer->setLayer(Layer::LayerTop);
            layer->setAnchors(edges[i]);
            layer->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
        }
        auto* layer = Layer::get(window.get());
        if (layer->exclusionZone() != sizes[i]) {
            layer->setExclusiveZone(sizes[i]);
            // Commit the surface state even though the pixel itself never changes.
            static_cast<EdgeWindow*>(window.get())->update();
        }
        window->show();
    }
    return true;
}
#else
bool EdgeZones::update(const QString&, int, int, int, int) {
    return false;
}
#endif

} // namespace caelestia::services
