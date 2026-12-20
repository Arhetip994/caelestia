#pragma once

#include "../Settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::config {

class SddmConfig : public settings::ObjectNode {
    CONFIG_NODE(SddmConfig, settings::ObjectNode)

    // 0 follows the selected theme's default, 1 enables the welcome message,
    // and 2 disables it.
    CONFIG_GLOBAL_PROPERTY(int, welcomeMessageMode, 0)
    CONFIG_GLOBAL_PROPERTY(bool, backgroundVideoEnabled, true)
};

} // namespace caelestia::config
