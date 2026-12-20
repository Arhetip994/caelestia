#!/usr/bin/env bash
set -euo pipefail

user_path_exists() {
    sudo -H -u "$REAL_USER" test -e "$1" || sudo -H -u "$REAL_USER" test -L "$1"
}

copy_user_file() {
    local src="$1"
    local dest="$2"
    local max_bytes="$3"

    local dest_dir base read_tmp dest_tmp actual_size
    dest_dir="$(dirname -- "$dest")"
    base="$(basename -- "$dest")"

    install -d -o root -g root -m 0755 "$dest_dir"

    read_tmp="$(mktemp)"
    dest_tmp="$(mktemp "$dest_dir/.${base}.tmp.XXXXXX")"

    fail_cleanup() {
        rm -f -- "$read_tmp" "$dest_tmp"
        return 1
    }

    if ! sudo -H -u "$REAL_USER" test -f "$src" || \
        ! sudo -H -u "$REAL_USER" test -r "$src"; then
        fail_cleanup
        return
    fi

    if ! sudo -H -u "$REAL_USER" head -c "$((max_bytes + 1))" -- "$src" | cat > "$read_tmp"; then
        fail_cleanup
        return
    fi

    actual_size="$(stat -c '%s' "$read_tmp")"

    if [[ "$actual_size" -gt "$max_bytes" ]]; then
        echo "WARNING: Skipping oversized file: $src" >&2
        fail_cleanup
        return
    fi

    if ! install -o root -g root -m 0644 "$read_tmp" "$dest_tmp"; then
        fail_cleanup
        return
    fi

    if ! mv -f -- "$dest_tmp" "$dest"; then
        fail_cleanup
        return
    fi

    rm -f -- "$read_tmp"
    return 0
}

sync_optional_user_file() {
    local src="$1"
    local dest="$2"
    local max_bytes="$3"
    local label="$4"

    if copy_user_file "$src" "$dest" "$max_bytes"; then
        echo "✓ Synced $label"
    else
        rm -f -- "$dest"

        if user_path_exists "$src"; then
            echo "WARNING: Skipping unreadable or invalid $label: $src" >&2
        fi
    fi
}

if [[ -n "${SUDO_USER:-}" ]]; then
    REAL_USER="$SUDO_USER"
else
    echo "ERROR: Cannot determine target user. Try running with sudo." >&2
    exit 1
fi

REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
if [[ -z "$REAL_HOME" ]] || [[ "$REAL_HOME" = "/" ]]; then
    echo "ERROR: Could not determine a valid home directory for $REAL_USER." >&2
    exit 1
fi

CAEL_STATE="$REAL_HOME/.local/state/caelestia"
THEME_DIR="/usr/share/sddm/themes/caelestia"
SHELL_CONFIG="$REAL_HOME/.config/caelestia/shell.json"
if [[ "${1:-}" = "--posthook" && "${2:-}" = "--shell-config" ]]; then
    if [[ "$#" -ne 3 || "$3" != /* ]]; then
        echo "ERROR: --shell-config requires an absolute path." >&2
        exit 1
    fi
    SHELL_CONFIG="$3"
fi

CAELESTIA_BIN=""
for candidate in "$REAL_HOME/.local/bin/caelestia" /usr/local/bin/caelestia /usr/bin/caelestia; do
    if [[ -x "$candidate" ]]; then
        CAELESTIA_BIN="$candidate"
        break
    fi
done
if [[ -z "$CAELESTIA_BIN" ]]; then
    CAELESTIA_BIN="$(command -v caelestia 2>/dev/null || true)"
fi

wallpaper_on_screen() {
    local target
    target="$(sudo -H -u "$REAL_USER" readlink -f "$CAEL_STATE/wallpaper/current" 2>/dev/null || true)"
    [[ -n "$target" ]] && sudo -H -u "$REAL_USER" test -f "$target"
}

FAILED=0
if [[ "${1:-}" = "--posthook" ]]; then
    : # Skip color generation when run as posthook (--posthook)
    echo "✓ Running as posthook, skipping color generation"
elif [[ -z "$CAELESTIA_BIN" ]]; then
    echo "Caelestia CLI not found, skipping color generation"
else
    mapfile -t SCHEME < <(sudo -H -u "$REAL_USER" "$CAELESTIA_BIN" scheme get --name --mode --variant 2>/dev/null)
    NAME="${SCHEME[0]:-}"
    MODE="${SCHEME[1]:-}"
    VARIANT="${SCHEME[2]:-}"
    if [[ -z "$NAME" || -z "$MODE" || -z "$VARIANT" ]]; then
        echo "Could not read Caelestia scheme, skipping color generation"
    elif [[ "$NAME" == "dynamic" ]] && ! wallpaper_on_screen; then
        echo "No wallpaper on screen yet, skipping color generation"
    elif regenerate="$(sudo -H -u "$REAL_USER" "$CAELESTIA_BIN" scheme set --name "$NAME" --mode "$MODE" --variant "$VARIANT" 2>&1)"; then
        echo "✓ Generated colors for scheme: $NAME/$MODE/$VARIANT"
    else
        echo "Could not regenerate the colors for $NAME/$MODE/$VARIANT:" >&2
        printf '%s\n' "$regenerate" | sed 's/^/  /' >&2
        FAILED=1
    fi
fi

is_plasmalogin_active() {
    local target
    target="$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || true)"

    case "$target" in
        *plasmalogin*) return 0 ;;
        *sddm*) return 1 ;;
    esac

    if systemctl is-active plasmalogin.service &>/dev/null || \
       systemctl is-enabled plasmalogin.service &>/dev/null; then
        return 0
    fi
    if systemctl is-active sddm.service &>/dev/null || \
       systemctl is-enabled sddm.service &>/dev/null; then
        return 1
    fi
    if [[ -e /etc/plasmalogin.conf ]] && ! command -v sddm >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

if is_plasmalogin_active; then
    PLASMALOGIN_HOME="$(getent passwd plasmalogin | cut -d: -f6)"
    if [[ -z "$PLASMALOGIN_HOME" || "$PLASMALOGIN_HOME" = "/" ]]; then
        PLASMALOGIN_HOME="/var/lib/plasmalogin"
    fi

    PLASMALOGIN_CONFIG="$PLASMALOGIN_HOME/.config"
    PLASMALOGIN_SCHEMES="$PLASMALOGIN_HOME/.local/share/color-schemes"
    PLASMALOGIN_WALLPAPERS="$PLASMALOGIN_HOME/wallpapers/caelestia"
    MAX_LOGIN_SCHEME_BYTES=$((1024 * 1024))
    MAX_LOGIN_WALLPAPER_BYTES=$((50 * 1024 * 1024))

    install -d -o root -g root -m 0755 "$PLASMALOGIN_CONFIG" "$PLASMALOGIN_SCHEMES" "$PLASMALOGIN_WALLPAPERS"

    for scheme in "$REAL_HOME"/.local/share/color-schemes/Matugen*.colors; do
        [[ -e "$scheme" ]] || continue
        copy_user_file "$scheme" "$PLASMALOGIN_SCHEMES/$(basename -- "$scheme")" "$MAX_LOGIN_SCHEME_BYTES" || true
    done

    for file in kdeglobals plasmarc kxkbrc kcminputrc plasma-localerc; do
        copy_user_file "$REAL_HOME/.config/$file" "$PLASMALOGIN_CONFIG/$file" "$((1024 * 1024))" || true
    done

    WALLPAPER_SOURCE="$(sudo -H -u "$REAL_USER" readlink -f "$CAEL_STATE/wallpaper/current" 2>/dev/null || true)"
    if [[ -n "$WALLPAPER_SOURCE" && -f "$WALLPAPER_SOURCE" ]]; then
        WALLPAPER_NAME="$(basename -- "$WALLPAPER_SOURCE")"
        if copy_user_file "$WALLPAPER_SOURCE" "$PLASMALOGIN_WALLPAPERS/$WALLPAPER_NAME" "$MAX_LOGIN_WALLPAPER_BYTES"; then
            for old in "$PLASMALOGIN_WALLPAPERS"/*; do
                [[ "$old" == "$PLASMALOGIN_WALLPAPERS/$WALLPAPER_NAME" ]] || rm -f -- "$old"
            done

            if command -v kwriteconfig6 >/dev/null 2>&1 \
                && kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --key WallpaperPluginId "org.kde.image" \
                && kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$PLASMALOGIN_WALLPAPERS/$WALLPAPER_NAME"; then
                echo "✓ Synced the login screen wallpaper"
            else
                echo "WARNING: could not write /etc/plasmalogin.conf, the wallpaper is where the greeter expects but is not selected" >&2
            fi
        else
            echo "No readable wallpaper found, leaving the login screen wallpaper unchanged."
        fi
    else
        echo "No readable wallpaper found, leaving the login screen wallpaper unchanged."
    fi

    chown -R plasmalogin:plasmalogin "$PLASMALOGIN_CONFIG" "$PLASMALOGIN_SCHEMES" "$PLASMALOGIN_WALLPAPERS" 2>/dev/null || true

    exit "$FAILED"
fi

sync_optional_user_file \
    "$REAL_HOME/.face.icon" \
    "$THEME_DIR/assets/avatar.face.icon" \
    "$((5 * 1024 * 1024))" \
    "avatar.face.icon"

sync_optional_user_file \
    "$REAL_HOME/.face" \
    "$THEME_DIR/assets/avatar.face" \
    "$((5 * 1024 * 1024))" \
    "avatar.face"

THEME_CONF_SRC="$CAEL_STATE/theme/sddm-theme.conf"
THEME_CONF_DEST="$THEME_DIR/theme.conf"
MAX_THEME_CONF_BYTES=$((1024 * 1024))

if copy_user_file "$THEME_CONF_SRC" "$THEME_CONF_DEST" "$MAX_THEME_CONF_BYTES"; then
    chmod 644 "$THEME_CONF_DEST"
    echo "✓ Synced theme.conf"
else
    echo "No exported theme.conf, keeping the installed one."
fi

# The shipped theme.conf says Linux, so the system information is written even
# when the user never exported a theme: otherwise the login screen would show a
# stale name and host on every other machine.
if [[ -f "$THEME_CONF_DEST" ]]; then
    sys_os="Linux"
    if [[ -f /etc/os-release ]]; then
        sys_os=$(grep -oP '^PRETTY_NAME="\K[^"]+' /etc/os-release || grep -oP '^PRETTY_NAME=\K.+' /etc/os-release || echo "Linux")
    fi
    sys_host=$(hostname 2>/dev/null || cat /etc/hostname 2>/dev/null || echo "localhost")

    sys_os_escaped=$(printf '%s' "$sys_os" | sed 's/[\/&]/\\&/g')
    sys_host_escaped=$(printf '%s' "$sys_host" | sed 's/[\/&]/\\&/g')

    sed -i "s/^os=.*/os=$sys_os_escaped/" "$THEME_CONF_DEST"
    sed -i "s/^host=.*/host=$sys_host_escaped/" "$THEME_CONF_DEST"
fi

# Apply only the SDDM options exposed by Nexus. Read the shell config as the
# desktop user and accept a small allowlist of validated values so generated
# theme colours and other theme settings remain intact.
if [[ -f "$THEME_CONF_DEST" ]]; then
    # Mini enables the welcome message by default; full disables it.
    WELCOME_DEFAULT=false
    [[ ! -d "$THEME_DIR/singletons" ]] || WELCOME_DEFAULT=true
    LOGIN_OVERRIDES="$(sudo -H -u "$REAL_USER" python3 - "$SHELL_CONFIG" "$WELCOME_DEFAULT" <<'PY'
import json
import sys

try:
    try:
        with open(sys.argv[1], "rb") as source:
            raw = source.read(8 * 1024 * 1024 + 1)
        if len(raw) > 8 * 1024 * 1024:
            raise ValueError("shell config is too large")
        config = json.loads(raw)
    except FileNotFoundError:
        config = {}
    settings = config.get("sddm", {}) if isinstance(config, dict) else {}
    if not isinstance(settings, dict):
        raise ValueError("invalid SDDM settings")

    welcome_mode = settings.get("welcomeMessageMode", 0)
    welcome_value = sys.argv[2]
    if isinstance(welcome_mode, int) and not isinstance(welcome_mode, bool):
        if welcome_mode == 1:
            welcome_value = "true"
        elif welcome_mode == 2:
            welcome_value = "false"
    print("enableWelcomeMessage=" + welcome_value)

    video_enabled = settings.get("backgroundVideoEnabled", True)
    if isinstance(video_enabled, bool):
        print("backgroundVideoEnabled=" + ("true" if video_enabled else "false"))
except (OSError, ValueError, json.JSONDecodeError) as error:
    print("WARNING: could not read SDDM settings: " + str(error), file=sys.stderr)
    raise SystemExit(1)
PY
)" || { LOGIN_OVERRIDES=""; FAILED=1; }

    if [[ -n "$LOGIN_OVERRIDES" ]]; then
        if ! python3 - "$THEME_CONF_DEST" "$LOGIN_OVERRIDES" <<'PY'
import re
import os
import stat
import sys
import tempfile

path, raw_overrides = sys.argv[1:]
allowed = {"enableWelcomeMessage", "backgroundVideoEnabled"}
overrides = {}
for line in raw_overrides.splitlines():
    key, sep, value = line.partition("=")
    if sep and key in allowed and value in {"true", "false"}:
        overrides[key] = value

if not overrides:
    raise SystemExit(0)

with open(path, "r", encoding="utf-8") as source:
    lines = source.readlines()
if lines and not lines[-1].endswith("\n"):
    lines[-1] += "\n"

output = []
in_general = False
seen = set()
for line in lines:
    section = re.match(r"^\s*\[([^]]+)\]\s*$", line)
    if section:
        if in_general:
            for key, value in overrides.items():
                if key not in seen:
                    output.append(f"{key}={value}\n")
                    seen.add(key)
        in_general = section.group(1).strip().lower() == "general"
        output.append(line)
        continue

    if in_general:
        match = re.match(r"^\s*([A-Za-z][A-Za-z0-9_]*)\s*=", line)
        if match and match.group(1) in overrides:
            key = match.group(1)
            output.append(f"{key}={overrides[key]}\n")
            seen.add(key)
            continue
    output.append(line)

if in_general:
    for key, value in overrides.items():
        if key not in seen:
            output.append(f"{key}={value}\n")
            seen.add(key)
elif not any(re.match(r"^\s*\[General\]\s*$", line, re.IGNORECASE) for line in lines):
    output.insert(0, "[General]\n")
    output[1:1] = [f"{key}={value}\n" for key, value in overrides.items()]

metadata = os.stat(path)
fd, temporary_path = tempfile.mkstemp(prefix=".theme.conf.", dir=os.path.dirname(path))
try:
    with os.fdopen(fd, "w", encoding="utf-8") as destination:
        destination.writelines(output)
        destination.flush()
        os.fsync(destination.fileno())
        os.fchmod(destination.fileno(), stat.S_IMODE(metadata.st_mode))
        os.fchown(destination.fileno(), metadata.st_uid, metadata.st_gid)
    os.replace(temporary_path, path)
except Exception:
    try:
        os.unlink(temporary_path)
    except OSError:
        pass
    raise
PY
        then
            echo "WARNING: could not apply SDDM settings" >&2
            FAILED=1
        else
            echo "✓ Applied SDDM settings"
        fi
    fi
fi

WALLPAPER_SRC="$CAEL_STATE/wallpaper/current"
MAX_WALLPAPER_BYTES=$((50 * 1024 * 1024))
MAX_VIDEO_WALLPAPER_BYTES=$((250 * 1024 * 1024))
WALLPAPER_DEST="$THEME_DIR/assets/background"

if command -v file >/dev/null 2>&1; then
    WALLPAPER_MIME="$(sudo -H -u "$REAL_USER" file -b --mime-type -L "$WALLPAPER_SRC" 2>/dev/null || true)"
    case "$WALLPAPER_MIME" in
        video/webm)       WALLPAPER_DEST="$THEME_DIR/assets/background.webm" ;;
        video/x-matroska) WALLPAPER_DEST="$THEME_DIR/assets/background.mkv" ;;
        video/quicktime)  WALLPAPER_DEST="$THEME_DIR/assets/background.mov" ;;
        video/x-msvideo)  WALLPAPER_DEST="$THEME_DIR/assets/background.avi" ;;
        video/*)
            WALLPAPER_TARGET="$(sudo -H -u "$REAL_USER" readlink -f "$WALLPAPER_SRC" 2>/dev/null || true)"
            TARGET_EXT="$(printf '%s' "${WALLPAPER_TARGET##*.}" | tr '[:upper:]' '[:lower:]')"
            case "$TARGET_EXT" in
                mp4|m4v|webm|mkv|mov|avi) WALLPAPER_DEST="$THEME_DIR/assets/background.$TARGET_EXT" ;;
                *)                        WALLPAPER_DEST="$THEME_DIR/assets/background.mp4" ;;
            esac
            ;;
    esac
fi

MAX_BYTES="$MAX_WALLPAPER_BYTES"
case "$WALLPAPER_DEST" in
    *.mp4|*.m4v|*.webm|*.mkv|*.mov|*.avi) MAX_BYTES="$MAX_VIDEO_WALLPAPER_BYTES" ;;
esac

if copy_user_file "$WALLPAPER_SRC" "$WALLPAPER_DEST" "$MAX_BYTES"; then
    for old in "$THEME_DIR/assets/background" "$THEME_DIR/assets/background."*; do
        if [[ -e "$old" ]] && [[ "$old" != "$WALLPAPER_DEST" ]]; then
            rm -f -- "$old"
        fi
    done
    echo "✓ Synced background"
else
    echo "No readable wallpaper found, leaving existing background unchanged."
fi

exit "$FAILED"
