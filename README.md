<div align="center">

<img src="assets/animatedlogo.svg" width="80" alt="Caelestia logo" />

# Caelestia KDE · Arhetip994

**English** · [Русский](README.ru.md)

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793d1?logo=arch-linux&logoColor=white&style=for-the-badge&labelColor=101418)](https://archlinux.org)
[![Fedora](https://img.shields.io/badge/Fedora-51A2DA?logo=fedora&logoColor=white&style=for-the-badge&labelColor=101418)](https://fedoraproject.org)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white&style=for-the-badge&labelColor=101418)](https://ubuntu.com)
[![KDE Plasma](https://img.shields.io/badge/Plasma_6-1D99F3?logo=kde&logoColor=white&style=for-the-badge&labelColor=101418)](https://kde.org/plasma-desktop)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-9bd0cc?style=for-the-badge&labelColor=101418)](LICENSE)

[![Discord](https://img.shields.io/badge/Discord-5865F2?logo=discord&logoColor=white&style=for-the-badge&labelColor=101418)](https://discord.gg/qTkpHrHp5H)

</div>

A fork of [Caelestia KDE 2.8.0](https://github.com/caelestia-kde/caelestia) for KDE Plasma 6 on Wayland.

| Desktop | Lock screen |
| --- | --- |
| ![Caelestia desktop](assets/shell-screenshot.png) | ![Caelestia lock screen](assets/lockscreen-screenshot.png) |

<!-- markdownlint-disable-next-line MD034 -- a bare URL is what GitHub turns into an inline video player -->
https://github.com/user-attachments/assets/38b24e7f-fdd9-43db-872b-8c0ac23a44fd

## Which branch should I use?

| Branch | When to use it |
| --- | --- |
| [main](https://github.com/Arhetip994/caelestia/tree/main) | Recommended for everyday use. Includes the shared fork features below. |
| [dev](https://github.com/Arhetip994/caelestia/tree/dev) | Try the new Dashboard metrics and memory optimizations before they reach `main`. Changes are still being tested. |
| [upstream](https://github.com/Arhetip994/caelestia/tree/upstream) | Reference snapshot of the original KDE port when this fork was created. |

[Compare main and dev](https://github.com/Arhetip994/caelestia/compare/main...dev) · [Installation](#installation)

### What main and dev share

- Launcher, Dashboard, Overview and Utilities load when opened and unload after 30 seconds of inactivity.
- The memory card lists the five process groups with the highest combined RSS.
- Desktop icons use tighter spacing and appear on `DP-3` or the first available screen if `DP-3` is disconnected.
- Nexus lets you choose and reorder 13 lyrics providers. It saves your preferences in `~/.config/caelestia/lyrics_providers.json`.

### What's new in dev

| Feature | `main` | `dev` |
| --- | --- | --- |
| Dashboard | Shows the five largest process groups by memory use | Also shows per-process load, NVIDIA GPU metrics, ZRAM usage and NVMe health where available |
| Nexus | Preloads a hidden settings window after 8 seconds | Creates the window on first use and loads 48 pages and 37 subpages on demand |
| Panel space | Uses transparent windows to reserve screen edges | Uses lightweight LayerShellQt windows when available |
| Drawer blur | Creates blur regions even when blur is off | Skips regions when blur is off and creates only the strips needed for the selected quality when it is on |

### Other changes in dev

- **Desktop and dock** create rename fields only while editing, release widget cards after the gallery fades out and skip app icons on screens where the standalone dock is disabled.
- **Images and previews** use smaller copies for the blurred lock transition and album glow. Release media loads on demand and idle window preview streams expire.
- **Stability** fixes address service timers and Wayland cleanup during shutdown. Tooltips now use spacing from the screen they appear on.

### Idle memory measurements

On a dual-monitor NVIDIA system (2560×1440 and 1080×1920), the shell used **about 47% less PSS** after the optimization pass. PSS counts private memory plus the shell’s proportional share of shared memory.

| Metric | Before optimization | After warm-up in `dev` |
| --- | ---: | ---: |
| PSS | 644 MiB | 340–342 MiB |
| RSS | 912 MiB | 568 MiB |
| USS | 611 MiB | 309 MiB |
| Render threads | 13 | 5 |

The baseline comes from the start of the optimization work. A direct comparison of the current branches would require a fresh measurement of `main`. Both branches keep the Nexus window in memory to restore your last page, so PSS can stay above the initial idle level after you close it.

### Upstream updates

When enabled, [Check upstream](https://github.com/Arhetip994/caelestia/actions/workflows/check-upstream.yml) checks daily for upstream commits and potential conflicts with `main`. Merges are manual.

## Installation

You need an Arch-based distribution, Fedora or Debian/Ubuntu with systemd, KDE Plasma 6 on Wayland, Qt 6.9+ and a current stable Rust toolchain with Cargo.

CMake builds `caelestia-lyrics` with the shell. On the first build, Cargo downloads dependencies including a pinned version of [yamusic-md3](https://github.com/Arhetip994/yamusic-md3).

To install `dev`, replace `--branch main` with `--branch dev` below.

```bash
git clone --branch main --recurse-submodules https://github.com/Arhetip994/caelestia.git ~/caelestia-kde-custom
cd ~/caelestia-kde-custom
bash install.sh
```

### Updating

- **Installer TUI:** run the installer and choose *Update*
- **GUI:** Nexus -> Updates -> select branch -> Install Updates
- **CLI:** `bash update.sh` and choose `main` (stable) or `dev` (bleeding edge)

Shell settings are preserved across updates.

### Uninstalling

Open *Settings*, go to the *About* page, and choose *Uninstall Caelestia*. That opens
the uninstaller in a terminal, where it asks for confirmation of its own.

You can also choose *Uninstall* from the installer TUI, or run the script from the
checkout directly:

```bash
bash ./uninstall.sh      # or: bash install.sh --uninstall
```

A packaged install has no script to run: the row names the package manager's command
instead.

## Keybinds

| Shortcut | Action |
| --- | --- |
| `Meta` | App launcher |
| `Meta + /` | Keybind cheatsheet |
| `Meta + X` | Wallpaper Switcher |
| `Meta + Enter` | Terminal |
| `Meta + Tab` | Overview |
| `Meta + 1-5` | Switch workspace |
| `Meta + B` | Notification sidebar |
| `Meta + V` | Clipboard history |
| `Meta + Shift + S` | Screenshot |
| `Meta + Shift + A` | Google Lens |
| `Meta + Shift + D` | Text recognition |
| `Meta + Ctrl + S` | Screen recorder |
| `Meta + Shift + C` | Color picker |
| `Meta + Shift + V` | Emoji selector |

## Configuring

Open Nexus (`Meta`, then `>Settings`).

- Appearance: wallpaper, colors, fonts, and the wallpaper slideshow
- Panels: every bar element, dashboard, launcher, sidebar and overview
- Desktop: window rules, the context menu, Krohnkite
- Shortcuts: rebind any built-in shortcut, or add a command shortcut
- Plugins: browse the store, or install a plugin you built yourself

Set the wallpaper from Appearance. The stock KDE wallpaper manager does not drive
the color scheme, so using it leaves the shell on stale colors.

Settings are written to `~/.config/caelestia/shell.json`.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| Widgets not appearing | Log out and back in, or run `caelestia shell -d` |
| Colors not applying | Run `caelestia scheme set -n dynamic`, or `caelestia wallpaper -f <image>`. See [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md#34-colors-not-applying) |
| Install failed mid-way | Re-run `bash ./scripts/setup.sh` |
| Full reset needed | See [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) |

For detailed logs, enable Debug Mode in Nexus -> About -> Advanced, then run
`caelestia shell -l`. Bug reports and questions go to
[GitHub Issues](https://github.com/caelestia-kde/caelestia/issues).

## Repository layout

```
installer/     TUI installer and the per-distro package lists
  tui/         C++ TUI source and its CMakeLists
  data/        menu.json, theme.json, tui.version
  distro/      per-distro package installation (arch, debian, fedora)
scripts/       install/update pipeline: the numbered steps and their shared lib/
src/           files copied onto the system, plus the vendored submodules
shell/         the QML shell and its C++ QML plugin
docs/          guides, plus design notes under docs/architecture/
tests/         bash tests for the step-script helpers
tools/         repo maintenance scripts, never shipped
assets/        the logo and screenshots used by the docs
.github/       workflows, issue and PR templates, CI checks
```

> [!NOTE]
> This repo is the KDE Plasma port of [`caelestia-dots/shell`](https://github.com/caelestia-dots/shell).
> For the original
> Hyprland dotfiles, see [`caelestia-dots/caelestia`](https://github.com/caelestia-dots/caelestia).

> Please do not contact the official Caelestia hyprland developers with questions regarding this KDE port.

> [!TIP]
> Questions, setups, or want to contribute? Join the [Discord](https://discord.gg/qTkpHrHp5H).

<a href="https://www.star-history.com/?repos=caelestia-kde%2Fcaelestia&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&theme=dark&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
 </picture>
</a>

## Credits

- [caelestia-dots/shell](https://github.com/caelestia-dots/shell) and the [Caelestia dotfiles](https://github.com/caelestia-dots/caelestia) by [@soramanew](https://github.com/soramanew) - the design language, shell and dotfiles this port is built on
- [ladybug-me](https://github.com/ladybug-me) - KDE port lead
- [0xSolanaceae](https://github.com/0xSolanaceae) - Head maintainer
- [Bali10050](https://github.com/Bali10050/Darkly) - Darkly Qt
- [wrymt](https://github.com/wrymt/darkly-gtk) - Darkly GTK
- [Haidir](https://bitbucket.org/dirn-typo/yet-another-monochrome-icon-set) - icon set
- [liixini](https://github.com/liixini/skwd-wall) - skwd-wall
- [luisbocanegra](https://github.com/luisbocanegra/plasma-audio-visualizer) - plasma-audio-visualizer
- [dim-ghub](https://github.com/dim-ghub/caelestia-shell) - v2.0.0 features
- [dharmx](https://github.com/dharmx/walls) - default wallpapers

## License

GPL-3.0-or-later - see [LICENSE](LICENSE).
