#pragma once

#include "../Settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::config {

class IslandConfig : public settings::ObjectNode {
    CONFIG_NODE(IslandConfig, settings::ObjectNode)

    CONFIG_GLOBAL_PROPERTY(bool, enabled, true)
    CONFIG_GLOBAL_PROPERTY(QString, screen, "DP-3")
    CONFIG_GLOBAL_PROPERTY(int, topMargin, 8)
    CONFIG_GLOBAL_PROPERTY(qreal, scale, 1.0)
    CONFIG_GLOBAL_PROPERTY(bool, showLyricsInPill, true)
    CONFIG_GLOBAL_PROPERTY(bool, adaptiveColor, true)
    CONFIG_GLOBAL_PROPERTY(int, autoCollapseSeconds, 4)
    CONFIG_GLOBAL_PROPERTY(bool, bassCat, false)
    CONFIG_GLOBAL_PROPERTY(bool, hideInFullscreen, true)
    CONFIG_GLOBAL_PROPERTY(bool, hideInGameMode, true)
};

} // namespace caelestia::config
