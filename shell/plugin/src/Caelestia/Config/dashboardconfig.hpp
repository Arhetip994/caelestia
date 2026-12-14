#pragma once

#include "../Settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::config {

class DashboardPerformance : public settings::ObjectNode {
    CONFIG_NODE(DashboardPerformance, settings::ObjectNode)

    CONFIG_PROPERTY(bool, showBattery, true)
    CONFIG_PROPERTY(bool, showGpu, true)
    CONFIG_PROPERTY(bool, showCpu, true)
    CONFIG_PROPERTY(bool, showMemory, true)
    CONFIG_PROPERTY(bool, showStorage, true)
    CONFIG_PROPERTY(bool, showNetwork, true)
};

class DashboardCards : public settings::ObjectNode {
    CONFIG_NODE(DashboardCards, settings::ObjectNode)

    CONFIG_PROPERTY(bool, profile, true)
    CONFIG_PROPERTY(bool, weather, true)
    CONFIG_PROPERTY(bool, clock, true)
    CONFIG_PROPERTY(bool, calendar, true)
    CONFIG_PROPERTY(bool, resources, true)
    CONFIG_PROPERTY(bool, media, true)
    CONFIG_PROPERTY(bool, mediaLeft, false)
    CONFIG_PROPERTY(bool, profileFirst, false)
    CONFIG_PROPERTY(bool, resourcesFirst, false)
    CONFIG_PROPERTY(int, extraWidth, 0)
    CONFIG_PROPERTY(QString, customLayout, {})
};

class DashboardConfig : public settings::ObjectNode {
    CONFIG_NODE(DashboardConfig, settings::ObjectNode)

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(bool, showOnHover, true)
    CONFIG_PROPERTY(bool, showDashboard, true)
    CONFIG_PROPERTY(bool, showMedia, true)
    CONFIG_PROPERTY(bool, showPerformance, true)
    CONFIG_PROPERTY(bool, showWeather, true)
    CONFIG_PROPERTY(bool, showNotes, true)
    CONFIG_PROPERTY(bool, showTerminal, false)
    CONFIG_PROPERTY(bool, showHyprlandSplash, false)
    CONFIG_PROPERTY(bool, colorizeMediaGif, true)
    CONFIG_PROPERTY(bool, useMediaShapes, false)
    CONFIG_PROPERTY(bool, showClockSeconds, false)
    CONFIG_PROPERTY(bool, ambientColor, true)
    CONFIG_PROPERTY(qreal, ambientOpacity, 0.30)
    CONFIG_GLOBAL_PROPERTY(int, profilePicShape, 9)
    CONFIG_GLOBAL_PROPERTY(int, mediaUpdateInterval, 500)
    CONFIG_GLOBAL_PROPERTY(int, resourceUpdateInterval, 1000)
    CONFIG_PROPERTY(int, dragThreshold, 50)
    CONFIG_PROPERTY(int, hoverThickness, 10)
    CONFIG_PROPERTY(int, hoverWidth, 50)
    CONFIG_SUBOBJECT(DashboardPerformance, performance)
    CONFIG_SUBOBJECT(DashboardCards, cards)
};

} // namespace caelestia::config
