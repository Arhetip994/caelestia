#include "tickingservice.hpp"

#include "../Config/dashboardconfig.hpp"
#include "../Config/rootnodes.hpp"

namespace caelestia::services {

TickingService::TickingService(QObject* parent)
    : Service(parent) {
    auto* dash = caelestia::config::ConfigSingleton::instance()->dashboard();
    applyInterval(dash->resourceUpdateInterval());
    QObject::connect(dash, &caelestia::config::DashboardConfig::resourceUpdateIntervalChanged, this, [this, dash] {
        applyInterval(dash->resourceUpdateInterval());
    });
}

int TickingService::updateInterval() const {
    return m_interval.load();
}

void TickingService::start() {
    m_running = true;
    QMetaObject::invokeMethod(
        this,
        [this] {
            if (!m_running) {
                return;
            }
            if (!m_workerTimer) {
                m_workerTimer = new QTimer(this);
                m_workerTimer->setSingleShot(false);
                QObject::connect(m_workerTimer, &QTimer::timeout, this, [this] {
                    if (m_running) {
                        tick();
                    }
                });
            }
            tick();
            const int ms = m_interval.load();
            if (ms > 0) {
                m_workerTimer->start(ms);
            }
        },
        Qt::QueuedConnection);
}

void TickingService::stop() {
    m_running = false;
    QMetaObject::invokeMethod(
        this,
        [this] {
            if (m_workerTimer) {
                m_workerTimer->stop();
            }
        },
        Qt::QueuedConnection);
}

void TickingService::applyInterval(int ms) {
    if (ms <= 0 || ms == m_interval.load()) {
        return;
    }
    m_interval.store(ms);
    QMetaObject::invokeMethod(
        this,
        [this, ms] {
            if (m_running && m_workerTimer) {
                m_workerTimer->start(ms);
            }
        },
        Qt::QueuedConnection);
    Q_EMIT updateIntervalChanged();
}

} // namespace caelestia::services
