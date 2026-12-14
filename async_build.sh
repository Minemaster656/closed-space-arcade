#!/bin/bash

GODOT="/usr/bin/godot"
CONFIG="export_presets.cfg"
PROJECT_NAME="closed-space-arcade"

# --- Цвета -----------------------------------------------------------------
if [ -t 1 ]; then
    C_RESET=$'\e[0m'
    C_BOLD=$'\e[1m'
    C_DIM=$'\e[2m'
    C_RED=$'\e[31m'
    C_GREEN=$'\e[32m'
    C_YELLOW=$'\e[33m'
    C_BLUE=$'\e[34m'
    C_MAGENTA=$'\e[35m'
    C_CYAN=$'\e[36m'
else
    C_RESET=""; C_BOLD=""; C_DIM=""
    C_RED=""; C_GREEN=""; C_YELLOW=""
    C_BLUE=""; C_MAGENTA=""; C_CYAN=""
fi

# --- Хелперы для вывода ----------------------------------------------------
info()    { echo "${C_CYAN}${C_BOLD}[i]${C_RESET} $*"; }
ok()      { echo "${C_GREEN}${C_BOLD}[+]${C_RESET} $*"; }
warn()    { echo "${C_YELLOW}${C_BOLD}[!]${C_RESET} $*" >&2; }
err()     { echo "${C_RED}${C_BOLD}[x]${C_RESET} $*" >&2; }
section() { echo "${C_MAGENTA}${C_BOLD}=== $* ===${C_RESET}"; }
platform_tag() {
    local preset="$1"
    local color="$C_BLUE"
    case "$preset" in
        "Windows Desktop") color="$C_CYAN" ;;
        "Linux")           color="$C_GREEN" ;;
        "Android")         color="$C_YELLOW" ;;
        "Web")             color="$C_MAGENTA" ;;
    esac
    echo -n "${color}${C_BOLD}[$preset]${C_RESET}"
}

CURRENT_VERSION=$(grep -oP "^export_path=.*$" "$CONFIG" | grep -oP "v\d+(\.\d+)+" | tail -1)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILDS_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)/GodotBuilds"

section "Version"
if [ -z "$CURRENT_VERSION" ]; then
    warn "Version not found in $CONFIG"
    warn "Defaulting to v0.1"
    NEW_VERSION="v0.1"
else
    NEW_VERSION=$(echo "$CURRENT_VERSION" | awk -F'.' '{print $1"."$2+1}')
    info "Current version: ${C_BOLD}$CURRENT_VERSION${C_RESET}"
    info "New version:     ${C_BOLD}${C_GREEN}$NEW_VERSION${C_RESET}"
    sed -i "s|$CURRENT_VERSION|$NEW_VERSION|g" "$CONFIG"
fi

FULL_BASE_DIR="$BUILDS_DIR/$PROJECT_NAME/$NEW_VERSION"
mkdir -p "$FULL_BASE_DIR"/{windows,linux,android,web}

section "Build $NEW_VERSION (parallel)"
info "Output: ${C_BOLD}$FULL_BASE_DIR${C_RESET}"

# --- Определение каталога шаблонов экспорта --------------------------------
REAL_TEMPLATES_DIR="$HOME/.local/share/godot/export_templates"
REAL_CONFIG_DIR="$HOME/.config/godot"

section "Environment check"

GODOT_FULL_VERSION=$("$GODOT" --version 2>/dev/null | head -1 | tr -d '\r\n')
if [ -z "$GODOT_FULL_VERSION" ]; then
    err "'godot --version' ничего не вернул"
    exit 1
fi

GODOT_MM=$(echo "$GODOT_FULL_VERSION" | grep -oE '[0-9]+\.[0-9]+' | head -1)
if [ -z "$GODOT_MM" ]; then
    err "не удалось извлечь major.minor из '$GODOT_FULL_VERSION'"
    exit 1
fi

if [ ! -d "$REAL_TEMPLATES_DIR" ]; then
    err "каталог шаблонов не найден: $REAL_TEMPLATES_DIR"
    exit 1
fi

GODOT_VERSION=$(ls -1 "$REAL_TEMPLATES_DIR" 2>/dev/null \
    | while IFS= read -r d; do
        case "$d" in
            "${GODOT_MM}"|"${GODOT_MM}".*) echo "$d" ;;
        esac
    done \
    | sort -V | tail -1)

if [ -z "$GODOT_VERSION" ] || [ ! -d "$REAL_TEMPLATES_DIR/$GODOT_VERSION" ]; then
    err "подходящие шаблоны для Godot $GODOT_MM не найдены в $REAL_TEMPLATES_DIR"
    exit 1
fi

info "Godot full version: ${C_BOLD}$GODOT_FULL_VERSION${C_RESET}"
info "Export templates:   ${C_BOLD}$REAL_TEMPLATES_DIR/$GODOT_VERSION${C_RESET}"
# ---------------------------------------------------------------------------

declare -A EXPORT_PIDS
declare -A EXPORT_LOGS
declare -A EXPORT_STATUS
declare -A EXPORT_XDG

export_platform() {
    local preset="$1"
    local output="$2"
    local log_file="$3"
    local xdg_dir="$4"

    "$GODOT" --headless --export-release "$preset" "$output" >"$log_file" 2>&1

    local rc=$?
    if [ $rc -ne 0 ]; then
        return 1
    fi
    if grep -q "ERROR: Project export for preset \"$preset\" failed" "$log_file"; then
        return 1
    fi
    return 0
}

# Запуск всех экспортов в фоне
section "Launching exports"
for preset_info in \
    "Windows Desktop|$FULL_BASE_DIR/windows/closedspace.exe" \
    "Linux|$FULL_BASE_DIR/linux/closedspace.x86_64" \
    "Android|$FULL_BASE_DIR/android/closedspace.apk" \
    "Web|$FULL_BASE_DIR/web/index.html"; do

    IFS='|' read -r preset output <<< "$preset_info"
    safe_name=$(echo "$preset" | tr ' ' '_' | tr -cd '[:alnum:]_')
    xdg_dir="/tmp/godot_xdg_${safe_name}_$$"
    log_file="/tmp/godot_export_${safe_name}_$$.log"

    # 1. Изолированный XDG + проброс шаблонов экспорта
    mkdir -p "$xdg_dir"/{data,config,cache}
    mkdir -p "$xdg_dir/data/godot"
    ln -sfn "$REAL_TEMPLATES_DIR" "$xdg_dir/data/godot/export_templates"

    # 2. Проброс editor settings (пути к Java SDK / Android SDK)
    if [ -d "$REAL_CONFIG_DIR" ]; then
        mkdir -p "$xdg_dir/config/godot"
        cp -a "$REAL_CONFIG_DIR"/editor_settings-*.tres "$xdg_dir/config/godot/" 2>/dev/null || true
    fi

    # 3. Для Android дополнительно пробрасываем JAVA_HOME / ANDROID_HOME
    if [ "$preset" = "Android" ]; then
        if [ -z "$JAVA_HOME" ]; then
            JAVA_HOME=$(grep -h 'export/android/java_sdk_path' "$REAL_CONFIG_DIR"/editor_settings-*.tres 2>/dev/null \
                | sed -E 's/.*"(.*)".*/\1/' | tail -1)
        fi
        if [ -z "$ANDROID_HOME" ]; then
            ANDROID_HOME=$(grep -h 'export/android/android_sdk_path' "$REAL_CONFIG_DIR"/editor_settings-*.tres 2>/dev/null \
                | sed -E 's/.*"(.*)".*/\1/' | tail -1)
        fi
        if [ -z "$JAVA_HOME" ] || [ ! -d "$JAVA_HOME" ]; then
            warn "$(platform_tag "$preset") JAVA_HOME не задан или путь не существует — Android-экспорт может упасть"
        else
            info "$(platform_tag "$preset") JAVA_HOME=$JAVA_HOME"
        fi
        if [ -z "$ANDROID_HOME" ] || [ ! -d "$ANDROID_HOME" ]; then
            warn "$(platform_tag "$preset") ANDROID_HOME не задан или путь не существует"
        else
            info "$(platform_tag "$preset") ANDROID_HOME=$ANDROID_HOME"
        fi
    fi

    EXPORT_LOGS["$preset"]="$log_file"
    EXPORT_XDG["$preset"]="$xdg_dir"

    echo "$(platform_tag "$preset") ${C_DIM}started (log=$log_file)${C_RESET}"
    XDG_DATA_HOME="$xdg_dir/data" \
    XDG_CONFIG_HOME="$xdg_dir/config" \
    XDG_CACHE_HOME="$xdg_dir/cache" \
    export_platform "$preset" "$output" "$log_file" "$xdg_dir" &
    EXPORT_PIDS["$preset"]=$!
done

# Ожидание завершения всех процессов
section "Results"
ALL_OK=true
for preset in "Windows Desktop" "Linux" "Android" "Web"; do
    [ -z "${EXPORT_PIDS[$preset]}" ] && continue
    pid=${EXPORT_PIDS[$preset]}
    wait "$pid"
    rc=$?
    if [ $rc -eq 0 ]; then
        EXPORT_STATUS["$preset"]="OK"
        echo "$(platform_tag "$preset") ${C_GREEN}${C_BOLD}OK${C_RESET}"
    else
        EXPORT_STATUS["$preset"]="FAILED"
        ALL_OK=false
        echo "$(platform_tag "$preset") ${C_RED}${C_BOLD}FAILED${C_RESET} ${C_DIM}(log: ${EXPORT_LOGS[$preset]})${C_RESET}"
    fi
done

# Архивация web-сборки только при успешном экспорте Web
section "Web archive"
if [ "${EXPORT_STATUS["Web"]}" = "OK" ] && [ -f "$FULL_BASE_DIR/web/index.html" ]; then
    info "Archiving web build..."
    (cd "$FULL_BASE_DIR/web" && zip -r "../web_$NEW_VERSION.zip" .) \
        && ok "Archive created: ${C_BOLD}$FULL_BASE_DIR/web_$NEW_VERSION.zip${C_RESET}" \
        || err "Failed to create zip archive"
else
    warn "Web export did not complete successfully; skipping archive."
fi

# Очистка временных XDG-директорий
for preset in "${!EXPORT_XDG[@]}"; do
    rm -rf "${EXPORT_XDG[$preset]}"
done

section "Summary"
if $ALL_OK; then
    ok "${C_GREEN}All exports succeeded.${C_RESET}"
else
    err "${C_RED}Some exports failed. Check logs above.${C_RESET}"
fi

info "Location: ${C_BOLD}$FULL_BASE_DIR${C_RESET}"

if ! $ALL_OK; then
    exit 1
fi
