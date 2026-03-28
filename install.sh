#!/bin/bash
# ==============================================================================
# OpenClaw One-Click Installation & Configuration Script (Pure Bash Rewrite v2)
# ==============================================================================

# Strict mode: exit on error, error on undefined variables, fail on pipe errors
set -Eeuo pipefail

# ==============================================================================
# Global Variables & Color Definitions
# ==============================================================================
export TERM=xterm-256color
export COLORTERM=truecolor

BOLD='\033[1m'
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

LOG_DIR="/var/log/openclaw"
mkdir -p "$LOG_DIR"
LOG_FILE="${LOG_DIR}/install-$(date +%Y%m%d-%H%M%S).log"
OPENCLAW_USER="openclaw"
OPENCLAW_HOME="/home/${OPENCLAW_USER}"
CONFIG_DIR="${OPENCLAW_HOME}/.openclaw"
GATEWAY_PORT="18789"
SCRIPT_START_TIME=$(date +%s)

# ==============================================================================
# [Feature 1] Dual-output Logging System (tee)
# ==============================================================================
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

# ==============================================================================
# [Feature 2] Banner / Title
# ==============================================================================
show_banner() {
    echo ""
    echo -e "  ${CYAN}╔══════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "  ${CYAN}║${NC}                                                                      ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}   ${YELLOW}${BOLD}OpenClaw One-Click Installation Script${NC}                              ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}                                                                      ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}   Auto-installs Node.js 22 + pnpm + Docker + OpenClaw               ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}   Supports GitHub Copilot / Claude / GPT / Gemini                   ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}   Supports Telegram / Discord / WhatsApp and more                   ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}                                                                      ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}   Pure Bash Rewrite - No Ansible Required - Lightweight & Fast       ${CYAN}║${NC}"
    echo -e "  ${CYAN}║${NC}                                                                      ${CYAN}║${NC}"
    echo -e "  ${CYAN}╚══════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

# ==============================================================================
# [Feature 4] Step Timing System
# ==============================================================================
STEP_START_TIME=0
step_start() {
    STEP_START_TIME=$(date +%s)
}

step_elapsed() {
    local now=$(date +%s)
    local elapsed=$(( now - STEP_START_TIME ))
    echo "${elapsed}s"
}

total_elapsed() {
    local now=$(date +%s)
    local elapsed=$(( now - SCRIPT_START_TIME ))
    local mins=$(( elapsed / 60 ))
    local secs=$(( elapsed % 60 ))
    if [ $mins -gt 0 ]; then
        echo "${mins}m${secs}s"
    else
        echo "${secs}s"
    fi
}

# ==============================================================================
# [Feature 5] Spinner Animation
# ==============================================================================
SPINNER_PID=""
start_spinner() {
    local msg="${1:-Please wait...}"
    local chars="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
    (
        while true; do
            for ((i=0; i<${#chars}; i++)); do
                printf "\r  ${CYAN}${chars:$i:1}${NC} ${msg}" >&2
                sleep 0.1
            done
        done
    ) &
    SPINNER_PID=$!
    disown "$SPINNER_PID" 2>/dev/null || true
}

stop_spinner() {
    if [ -n "$SPINNER_PID" ] && kill -0 "$SPINNER_PID" 2>/dev/null; then
        kill "$SPINNER_PID" 2>/dev/null
        wait "$SPINNER_PID" 2>/dev/null || true
    fi
    SPINNER_PID=""
    printf "\r\033[K" >&2  # Clear spinner line
}

# ==============================================================================
# Helper Functions
# ==============================================================================

# Error trap with context output
cleanup_on_error() {
    local lineno=$1
    local msg=$2
    stop_spinner
    echo ""
    echo -e "${RED}╔════════════════════════════════════════════════════════╗${NC}"
    echo -e "${RED}║ ❌ Installation Failed (Error)                         ║${NC}"
    echo -e "${RED}╚════════════════════════════════════════════════════════╝${NC}"
    echo -e "${RED}Failed at: Line $lineno${NC}"
    echo -e "${RED}Failed command: $msg${NC}"
    echo -e "${YELLOW}Total elapsed: $(total_elapsed)${NC}"
    echo -e "${YELLOW}Detailed log saved to: $LOG_FILE${NC}"
    echo -e "${YELLOW}Please check the log or retry.${NC}"
    exit 1
}
trap 'cleanup_on_error ${LINENO} "$BASH_COMMAND"' ERR

# Logging functions (auto-logged to file via tee)
log_info() {
    echo -e "  ${GREEN}[✓]${NC} $1"
}

log_warn() {
    echo -e "  ${YELLOW}[!]${NC} $1"
}

log_error() {
    echo -e "  ${RED}[✗]${NC} $1"
}

# Step header function (with timing)
step_header() {
    local step_num=$1
    local step_title=$2
    echo ""
    echo -e "${CYAN}${BOLD}==> [${step_num}/8] ${step_title}${NC}"
    step_start
}

# Step completion function (show elapsed time)
step_done() {
    local msg="${1:-Done}"
    echo -e "  ${GREEN}[✓]${NC} ${msg} ${CYAN}($(step_elapsed))${NC}"
}

# Execute command as openclaw user (non-interactive)
run_as_oc() {
    local OC_UID
    OC_UID=$(id -u "$OPENCLAW_USER")
    sudo -u "$OPENCLAW_USER" \
        env "HOME=${OPENCLAW_HOME}" \
            "PNPM_HOME=${OPENCLAW_HOME}/.local/share/pnpm" \
            "PATH=${OPENCLAW_HOME}/.local/bin:${OPENCLAW_HOME}/.local/share/pnpm:/usr/local/bin:/usr/bin:/bin" \
            "XDG_RUNTIME_DIR=/run/user/${OC_UID}" \
            "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${OC_UID}/bus" \
        bash -c "cd ~ && $1"
}

# Execute interactive wizard as openclaw user (requires TTY)
run_wizard_as_oc() {
    local OC_UID
    OC_UID=$(id -u "$OPENCLAW_USER")
    sudo -u "$OPENCLAW_USER" \
        env "HOME=${OPENCLAW_HOME}" \
            "PNPM_HOME=${OPENCLAW_HOME}/.local/share/pnpm" \
            "PATH=${OPENCLAW_HOME}/.local/bin:${OPENCLAW_HOME}/.local/share/pnpm:/usr/local/bin:/usr/bin:/bin" \
            "XDG_RUNTIME_DIR=/run/user/${OC_UID}" \
            "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${OC_UID}/bus" \
            "TERM=${TERM}" \
            "COLORTERM=${COLORTERM}" \
        bash -c "cd ~ && $1"
}

# Interactive prompt with default value
prompt_with_default() {
    local prompt_text=$1
    local default_val=$2
    local var_name=$3

    echo -e -n "  ${CYAN}? ${prompt_text} [${default_val}]: ${NC}"
    read -r input
    if [ -z "$input" ]; then
        eval "$var_name=\"$default_val\""
    else
        eval "$var_name=\"$input\""
    fi
}

# ==============================================================================
# [Feature 10] Re-run Detection: Management Mode
# ==============================================================================
check_existing_installation() {
    # Check if user and openclaw command both exist
    if ! id "$OPENCLAW_USER" &>/dev/null; then
        return 0  # Not installed, proceed with fresh install
    fi

    local installed_version=""
    installed_version=$(run_as_oc 'openclaw --version 2>/dev/null' 2>/dev/null | tr -d '[:space:]' || true)

    if [ -z "$installed_version" ]; then
        return 0  # Command unavailable, treat as not installed
    fi

    # ── Already installed, enter management mode ──
    echo -e "${GREEN}${BOLD}  ✅ OpenClaw is already installed (v${installed_version})${NC}"
    echo ""

    # Check for latest version
    local latest_version=""
    local HAS_UPDATE=0
    latest_version=$(curl -s --connect-timeout 5 --max-time 10 https://registry.npmjs.org/openclaw/latest 2>/dev/null | sed -n 's/.*"version":"\([^"]*\)".*/\1/p' || true)

    if [ -n "$latest_version" ] && [ "$installed_version" != "$latest_version" ]; then
        echo -e "  ${GREEN}╔══════════════════════════════════════════╗${NC}"
        echo -e "  ${GREEN}║  🎉 New version available!               ║${NC}"
        echo -e "  ${GREEN}║                                          ║${NC}"
        printf "  ${GREEN}║  Current version: %-22s ║${NC}\n" "${installed_version}"
        printf "  ${GREEN}║  Latest version:  %-22s ║${NC}\n" "${latest_version}"
        echo -e "  ${GREEN}║                                          ║${NC}"
        echo -e "  ${GREEN}╚══════════════════════════════════════════╝${NC}"
        HAS_UPDATE=1
    else
        if [ -n "$latest_version" ]; then
            log_info "Already on the latest version ✓"
        else
            log_warn "Unable to check for latest version (network issue?)"
        fi
    fi

    # Show Web access URL
    show_web_url

    echo ""
    echo -e "  ${YELLOW}${BOLD}Please select an action:${NC}"
    echo ""
    if [ "$HAS_UPDATE" -eq 1 ]; then
        echo -e "    ${CYAN}1)${NC} Upgrade to latest version (recommended)"
        echo -e "    ${CYAN}2)${NC} Change/add AI model provider"
        echo -e "    ${CYAN}3)${NC} Set active model"
        echo -e "    ${CYAN}4)${NC} Configure message channel (Telegram/Discord, etc.)"
        echo -e "    ${CYAN}5)${NC} Telegram pairing assistant"
        echo -e "    ${CYAN}6)${NC} Health check / diagnostics"
        echo -e "    ${CYAN}7)${NC} Skip upgrade, perform full reinstall"
        echo -e "    ${CYAN}8)${NC} ${RED}Completely uninstall OpenClaw${NC}"
        echo -e "    ${CYAN}9)${NC} Exit"
        echo ""
        prompt_with_default "Please select" "1" MGMT_CHOICE
    else
        echo -e "    ${CYAN}1)${NC} Change/add AI model provider"
        echo -e "    ${CYAN}2)${NC} Set active model"
        echo -e "    ${CYAN}3)${NC} Configure message channel (Telegram/Discord, etc.)"
        echo -e "    ${CYAN}4)${NC} Telegram pairing assistant"
        echo -e "    ${CYAN}5)${NC} Health check / diagnostics"
        echo -e "    ${CYAN}6)${NC} Full reinstall"
        echo -e "    ${CYAN}7)${NC} ${RED}Completely uninstall OpenClaw${NC}"
        echo -e "    ${CYAN}8)${NC} Exit"
        echo ""
        prompt_with_default "Please select" "8" MGMT_CHOICE
    fi

    if [ "$HAS_UPDATE" -eq 1 ]; then
        case "$MGMT_CHOICE" in
            1) mgmt_upgrade "$installed_version" ;;
            2) mgmt_configure_model ;;
            3) mgmt_set_active_model ;;
            4) mgmt_configure_channel ;;
            5) mgmt_telegram_pairing ;;
            6) mgmt_health_check ;;
            7) return 0 ;;  # Continue with fresh install
            8) mgmt_uninstall ;;
            *) echo -e "\n  Exited."; exit 0 ;;
        esac
    else
        case "$MGMT_CHOICE" in
            1) mgmt_configure_model ;;
            2) mgmt_set_active_model ;;
            3) mgmt_configure_channel ;;
            4) mgmt_telegram_pairing ;;
            5) mgmt_health_check ;;
            6) return 0 ;;  # Continue with fresh install
            7) mgmt_uninstall ;;
            *) echo -e "\n  Exited."; exit 0 ;;
        esac
    fi
    exit 0
}

# Management mode sub-functions
show_web_url() {
    local _host_ip _public_ip _token _bind
    _host_ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    _public_ip=$(curl -fsSL --connect-timeout 3 https://ifconfig.me 2>/dev/null || true)
    # Read token directly from config file, as openclaw config get returns __OPENCLAW_REDACTED__
    _token=""
    local _config_file="${OPENCLAW_HOME}/.openclaw/openclaw.json"
    if [ -f "$_config_file" ]; then
        _token=$(python3 -c "import json; d=json.load(open('${_config_file}')); print(d.get('gateway',{}).get('auth',{}).get('token',''))" 2>/dev/null || true)
    fi
    _bind=$(run_as_oc 'openclaw config get gateway.bind 2>/dev/null' 2>/dev/null | tr -d '[:space:]' || true)
    local _port
    _port=$(run_as_oc 'openclaw config get gateway.port 2>/dev/null' 2>/dev/null | tr -d '[:space:]' || true)
    _port="${_port:-${GATEWAY_PORT}}"
    # Clean up potentially dirty data
    _token=$(echo "$_token" | tr -d '[:space:]')
    [[ "$_token" == "__OPENCLAW_REDACTED__" ]] && _token=""
    _bind=$(echo "$_bind" | grep -oE 'loopback|lan|tailnet|auto' || echo "lan")

    echo ""
    echo -e "  ${BOLD}📡 Web Console Access:${NC}"
    echo -e "  ${GREEN}${BOLD}  🔒 Recommended: SSH Tunnel (Full Features)${NC}"
    if [[ -n "${_public_ip}" ]]; then
        echo -e "  ${CYAN}  Local terminal: ssh -N -L ${_port}:127.0.0.1:${_port} root@${_public_ip}${NC}"
    else
        echo -e "  ${CYAN}  Local terminal: ssh -N -L ${_port}:127.0.0.1:${_port} root@<server-ip>${NC}"
    fi
    if [[ -n "${_token}" ]]; then
        echo -e "  ${CYAN}  Browser:        http://localhost:${_port}/?token=${_token}${NC}"
    else
        echo -e "  ${CYAN}  Browser:        http://localhost:${_port}${NC}"
    fi
    echo ""
    echo -e "  ${YELLOW}  📎 Direct Access (HTTP, Web chat restricted):${NC}"
    if [[ -n "${_token}" ]]; then
        if [[ -n "${_public_ip}" ]]; then
            echo -e "  ${CYAN}  Public: http://${_public_ip}:${_port}/?token=${_token}${NC}"
        fi
        if [[ -n "${_host_ip}" ]] && [[ "${_host_ip}" != "${_public_ip}" ]]; then
            echo -e "  ${CYAN}  LAN:    http://${_host_ip}:${_port}/?token=${_token}${NC}"
        fi
    else
        if [[ -n "${_public_ip}" ]]; then
            echo -e "  ${CYAN}  http://${_public_ip}:${_port}${NC}"
        else
            echo -e "  ${CYAN}  http://${_host_ip:-127.0.0.1}:${_port}${NC}"
        fi
    fi
}

mgmt_upgrade() {
    local old_ver="$1"
    echo ""
    log_info "Upgrading OpenClaw..."
    start_spinner "Upgrading..."
    run_as_oc 'openclaw daemon stop' 2>/dev/null || true
    sleep 2
    # Note: pnpm update -g won't upgrade across versions; must use pnpm add -g openclaw@latest
    if run_as_oc 'pnpm add -g openclaw@latest'; then
        stop_spinner
        local new_ver
        new_ver=$(run_as_oc 'openclaw --version 2>/dev/null' 2>/dev/null | tr -d '[:space:]' || true)
        if [ "$old_ver" = "$new_ver" ]; then
            log_warn "Version unchanged (${old_ver}), may already be latest"
        else
            log_info "Upgrade complete: ${old_ver} → ${new_ver}"
        fi
    else
        stop_spinner
        log_warn "Upgrade failed, continuing with current version"
    fi
    run_as_oc 'openclaw daemon start' 2>/dev/null || true
    sleep 3
    if ss -ltn 2>/dev/null | grep -q ":${GATEWAY_PORT}"; then
        log_info "Gateway restarted"
    fi
    exit 0
}

mgmt_configure_model() {
    echo ""
    echo -e "  ${CYAN}Starting AI model configuration wizard...${NC}"
    run_wizard_as_oc 'openclaw configure --section model' || log_warn "Configuration wizard exited"
    echo ""
    log_info "Model configuration complete, restarting daemon..."
    run_as_oc 'openclaw daemon restart' 2>/dev/null || true
    sleep 3
    if ss -ltn 2>/dev/null | grep -q ":${GATEWAY_PORT}"; then
        log_info "Gateway restarted"
    fi
    exit 0
}

mgmt_set_active_model() {
    echo ""
    echo -e "  ${CYAN}${BOLD}Set Active Model${NC}"
    echo ""

    # Read current primary model
    local CURRENT_PRIMARY
    CURRENT_PRIMARY=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null | tr -d '[:space:]"' || true)

    # Read configured model list (keys in agents.defaults.models)
    local CONFIGURED_MODELS_JSON
    CONFIGURED_MODELS_JSON=$(run_as_oc 'openclaw models list --json 2>/dev/null' 2>/dev/null || echo '{"count":0,"models":[]}')
    local CONFIGURED_COUNT
    CONFIGURED_COUNT=$(echo "$CONFIGURED_MODELS_JSON" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('count',0))" 2>/dev/null || echo "0")

    # Read all configured model key lists
    local -a MODEL_KEYS=()
    local -a MODEL_NAMES=()
    local -a MODEL_TAGS=()
    if [ "$CONFIGURED_COUNT" -gt 0 ]; then
        while IFS='|' read -r key name tags; do
            MODEL_KEYS+=("$key")
            MODEL_NAMES+=("$name")
            MODEL_TAGS+=("$tags")
        done < <(echo "$CONFIGURED_MODELS_JSON" | python3 -c "
import json,sys
d=json.load(sys.stdin)
for m in d.get('models',[]):
    tags = ','.join(m.get('tags',[])) if m.get('tags') else ''
    print(f\"{m['key']}|{m.get('name','')}|{tags}\")
" 2>/dev/null)
    fi

    echo -e "  Current active model: ${GREEN}${BOLD}${CURRENT_PRIMARY:-Not set}${NC}"
    echo ""

    if [ "${#MODEL_KEYS[@]}" -eq 0 ]; then
        echo -e "  ${YELLOW}No models configured yet (models allowlist is empty).${NC}"
        echo -e "  ${YELLOW}Please configure a model first via 'Change/Add AI Model Provider'.${NC}"
        echo ""
        prompt_with_default "Configure a model now? (y/n)" "y" DO_CONFIGURE
        if [[ "${DO_CONFIGURE,,}" == "y" ]]; then
            mgmt_configure_model
        fi
        exit 0
    fi

    # Display model list
    echo -e "  ${CYAN}Configured models:${NC}"
    echo ""
    local i
    for i in "${!MODEL_KEYS[@]}"; do
        local key="${MODEL_KEYS[$i]}"
        local name="${MODEL_NAMES[$i]}"
        local num=$((i + 1))
        local marker=""
        if [[ "$key" == "$CURRENT_PRIMARY" ]]; then
            marker=" ${GREEN}← currently active${NC}"
        fi
        if [ -n "$name" ] && [ "$name" != "$key" ]; then
            echo -e "    ${CYAN}${num})${NC} ${BOLD}${key}${NC}  ${YELLOW}(${name})${NC}${marker}"
        else
            echo -e "    ${CYAN}${num})${NC} ${BOLD}${key}${NC}${marker}"
        fi
    done

    # Get all available models under current provider (for "add more" use)
    local CURRENT_PROVIDER=""
    if [ -n "$CURRENT_PRIMARY" ]; then
        CURRENT_PROVIDER=$(echo "$CURRENT_PRIMARY" | cut -d'/' -f1)
    fi

    local total=$((${#MODEL_KEYS[@]} + 1))
    echo ""
    echo -e "    ${CYAN}${total})${NC} Manually enter model ID"
    local total2=$((total + 1))
    echo -e "    ${CYAN}${total2})${NC} Enter full model configuration wizard"
    local total3=$((total2 + 1))
    echo -e "    ${CYAN}${total3})${NC} Go back"
    echo ""
    prompt_with_default "Select model to switch to" "${total3}" MODEL_CHOICE

    if ! [[ "$MODEL_CHOICE" =~ ^[0-9]+$ ]]; then
        echo -e "\n  ${YELLOW}Invalid selection.${NC}"
        exit 0
    fi

    if [ "$MODEL_CHOICE" -ge 1 ] && [ "$MODEL_CHOICE" -le "${#MODEL_KEYS[@]}" ]; then
        # Selected a model from the list
        local SELECTED="${MODEL_KEYS[$((MODEL_CHOICE - 1))]}"
        if [[ "$SELECTED" == "$CURRENT_PRIMARY" ]]; then
            echo ""
            log_info "This model is already active, no switch needed."
            exit 0
        fi
        echo ""
        log_info "Switching active model: ${CURRENT_PRIMARY:-Not set} → ${SELECTED}"
        run_as_oc "openclaw models set '${SELECTED}'" > /dev/null 2>&1 || {
            log_warn "openclaw models set command failed, trying direct config write..."
            run_as_oc "openclaw config set agents.defaults.model.primary '${SELECTED}'" > /dev/null 2>&1
        }
        log_info "Restarting daemon..."
        run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
        sleep 3
        local VERIFY
        VERIFY=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null | tr -d '[:space:]"' || true)
        echo ""
        echo -e "  ${GREEN}${BOLD}✅ Active model switched to: ${VERIFY:-$SELECTED}${NC}"
    elif [ "$MODEL_CHOICE" -eq "$total" ]; then
        # Manual entry
        echo ""
        echo -e "  ${CYAN}Available model format: provider/model-name${NC}"
        echo -e "  ${CYAN}Example: github-copilot/claude-sonnet-4.6, anthropic/claude-opus-4-6${NC}"
        echo ""
        prompt_with_default "Enter model ID" "${CURRENT_PRIMARY:-}" MANUAL_MODEL
        MANUAL_MODEL=$(echo "$MANUAL_MODEL" | tr -d '[:space:]')
        if [ -z "$MANUAL_MODEL" ]; then
            echo -e "\n  ${YELLOW}Cancelled.${NC}"
            exit 0
        fi
        echo ""
        log_info "Setting active model: ${MANUAL_MODEL}"
        run_as_oc "openclaw models set '${MANUAL_MODEL}'" > /dev/null 2>&1 || {
            log_warn "openclaw models set command failed, trying direct config write..."
            run_as_oc "openclaw config set agents.defaults.model.primary '${MANUAL_MODEL}'" > /dev/null 2>&1
        }
        log_info "Restarting daemon..."
        run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
        sleep 3
        echo ""
        echo -e "  ${GREEN}${BOLD}✅ Active model set to: ${MANUAL_MODEL}${NC}"
    elif [ "$MODEL_CHOICE" -eq "$total2" ]; then
        # Enter full wizard
        echo ""
        log_info "Starting full model configuration wizard..."
        echo -e "  ${YELLOW}Tip: In the 'Models in /model picker (multi-select)' screen:${NC}"
        echo -e "  ${YELLOW}  • Use ↑↓ arrow keys to move cursor${NC}"
        echo -e "  ${YELLOW}  • Use Space to select/deselect a model${NC}"
        echo -e "  ${YELLOW}  • Type to filter/search models${NC}"
        echo -e "  ${YELLOW}  • Press Enter to confirm all selections${NC}"
        echo ""
        run_wizard_as_oc 'openclaw configure --section model' || log_warn "Configuration wizard exited"
        echo ""
        log_info "Restarting daemon..."
        run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
        sleep 3
        local NEW_PRIMARY
        NEW_PRIMARY=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null | tr -d '[:space:]"' || true)
        if [ -n "$NEW_PRIMARY" ]; then
            echo -e "  ${GREEN}${BOLD}✅ Active model: ${NEW_PRIMARY}${NC}"
        fi
    else
        echo -e "\n  Returned."
        exit 0
    fi
    exit 0
}

mgmt_health_check() {
    echo ""
    echo -e "  ${CYAN}Running health check and diagnostics...${NC}"
    echo ""
    run_wizard_as_oc 'openclaw doctor' || true
    echo ""
    echo "  -----------------------------------------"
    run_as_oc 'openclaw daemon status' 2>/dev/null || true
    echo "  -----------------------------------------"
    echo ""
    log_info "For deep diagnostics: sudo su - ${OPENCLAW_USER} -c 'openclaw doctor'"
    log_info "View live logs:       sudo su - ${OPENCLAW_USER} -c 'openclaw logs --follow'"
    exit 0
}

mgmt_uninstall() {
    echo ""
    echo -e "${RED}${BOLD}  ⚠ Completely Uninstall OpenClaw${NC}"
    echo ""
    echo -e "  ${YELLOW}This will stop the service, delete the dedicated user and all configuration data.${NC}"
    echo -e "  ${YELLOW}Node.js / Docker will NOT be removed (may be used by other programs).${NC}"
    echo ""
    prompt_with_default "Are you sure you want to completely uninstall OpenClaw? Type YES to confirm" "" UNINSTALL_CONFIRM
    if [[ "$UNINSTALL_CONFIRM" != "YES" ]]; then
        echo -e "\n  ${GREEN}Uninstall cancelled.${NC}"
        exit 0
    fi

    echo ""

    # 1) Stop and uninstall daemon
    log_info "[1/4] Stopping and uninstalling daemon..."
    if id "$OPENCLAW_USER" &>/dev/null; then
        local OC_UID
        OC_UID=$(id -u "$OPENCLAW_USER")
        sudo -u "$OPENCLAW_USER" \
            env "HOME=${OPENCLAW_HOME}" \
                "PNPM_HOME=${OPENCLAW_HOME}/.local/share/pnpm" \
                "PATH=${OPENCLAW_HOME}/.local/bin:${OPENCLAW_HOME}/.local/share/pnpm:/usr/local/bin:/usr/bin:/bin" \
                "XDG_RUNTIME_DIR=/run/user/${OC_UID}" \
                "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${OC_UID}/bus" \
            bash -c 'cd ~ && openclaw daemon stop 2>/dev/null; openclaw daemon uninstall 2>/dev/null' \
            2>/dev/null || true
    fi
    # Fallback: system-level service
    if [ -f "/etc/systemd/system/openclaw.service" ]; then
        systemctl stop openclaw.service 2>/dev/null || true
        systemctl disable openclaw.service 2>/dev/null || true
        rm -f /etc/systemd/system/openclaw.service
        systemctl daemon-reload
    fi
    # Fallback: user-level service
    rm -f "${OPENCLAW_HOME}/.config/systemd/user/openclaw-gateway.service" 2>/dev/null || true
    log_info "Daemon uninstalled."

    # 2) Kill residual processes
    log_info "[2/4] Cleaning up residual processes..."
    if id "$OPENCLAW_USER" &>/dev/null; then
        pkill -9 -u "$OPENCLAW_USER" 2>/dev/null || true
        sleep 1
    fi
    log_info "Processes cleaned up."

    # 3) Delete user and data
    log_info "[3/4] Deleting user '${OPENCLAW_USER}' and all data..."
    if id "$OPENCLAW_USER" &>/dev/null; then
        loginctl disable-linger "$OPENCLAW_USER" 2>/dev/null || true
        userdel -rf "$OPENCLAW_USER" 2>/dev/null || true
    fi
    # Ensure residual directories are cleaned up
    [ -d "$OPENCLAW_HOME" ] && rm -rf "$OPENCLAW_HOME"
    log_info "User and data deleted."

    # 4) Clean up logs
    log_info "[4/4] Cleaning up installation logs..."
    rm -rf /var/log/openclaw 2>/dev/null || true
    log_info "Logs cleaned up."

    echo ""
    echo -e "${GREEN}╔════════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║ ✅ OpenClaw has been completely uninstalled!            ║${NC}"
    echo -e "${GREEN}╚════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  ${YELLOW}Note: Node.js and Docker were not uninstalled. To remove manually:${NC}"
    echo -e "    ${CYAN}apt remove --purge nodejs${NC}"
    echo -e "    ${CYAN}apt remove --purge docker-ce docker-ce-cli containerd.io${NC}"
    echo ""
    exit 0
}

# ── Management mode: reconfigure message channel ──
mgmt_configure_channel() {
    echo ""
    echo -e "  ${CYAN}${BOLD}Reconfigure Message Channel${NC}"
    echo ""
    echo -e "    ${CYAN}1)${NC} Telegram  ${GREEN}(most popular, recommended)${NC}"
    echo -e "    ${CYAN}2)${NC} Discord"
    echo -e "    ${CYAN}3)${NC} WhatsApp"
    echo -e "    ${CYAN}4)${NC} Slack"
    echo -e "    ${CYAN}5)${NC} Feishu"
    echo -e "    ${CYAN}6)${NC} Official full channel configuration wizard"
    echo -e "    ${CYAN}7)${NC} Go back"
    echo ""
    prompt_with_default "Please select" "1" CH_CHOICE

    case "$CH_CHOICE" in
        1)
            echo ""
            echo -e "  ${YELLOW}Don't have a Bot Token yet?${NC}"
            echo -e "  Open Telegram → Search ${CYAN}@BotFather${NC} → Send ${CYAN}/newbot${NC} → Copy Token"
            echo ""
            prompt_with_default "Enter Telegram Bot Token" "" TG_TOKEN_INPUT
            TG_TOKEN_INPUT=$(echo "$TG_TOKEN_INPUT" | tr -d '[:space:]')
            if [[ -n "$TG_TOKEN_INPUT" ]]; then
                log_info "Verifying Bot Token..."
                TG_VERIFY=$(curl -s --connect-timeout 5 --max-time 10 "https://api.telegram.org/bot${TG_TOKEN_INPUT}/getMe" 2>/dev/null || echo '{"ok":false}')
                if echo "$TG_VERIFY" | grep -q '"ok":true'; then
                    TG_BOT_NAME=$(echo "$TG_VERIFY" | grep -o '"username":"[^"]*"' | head -1 | cut -d'"' -f4)
                    log_info "Token verified successfully — @${TG_BOT_NAME}"
                else
                    log_warn "Token verification failed (network issue or invalid token), saving anyway."
                fi
                run_as_oc "openclaw config set channels.telegram.botToken '${TG_TOKEN_INPUT}'" > /dev/null 2>&1
                log_info "Telegram Bot Token saved."

                # Ask whether to restart
                prompt_with_default "Restart service now to apply config? (y/n)" "y" DO_RESTART
                if [[ "${DO_RESTART,,}" == "y" ]]; then
                    run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
                    sleep 3
                    if ss -ltn 2>/dev/null | grep -q ":${GATEWAY_PORT}"; then
                        log_info "Service restarted."
                    else
                        log_warn "Service is restarting, please wait..."
                    fi
                fi

                echo ""
                echo -e "  ${YELLOW}Would you like to complete Telegram pairing now?${NC}"
                prompt_with_default "Enter pairing assistant now? (y/n)" "y" DO_PAIR
                if [[ "${DO_PAIR,,}" == "y" ]]; then
                    mgmt_telegram_pairing
                fi
            else
                log_warn "No token entered, cancelled."
            fi
            ;;
        2)
            echo ""
            prompt_with_default "Enter Discord Bot Token" "" DISCORD_TOKEN_INPUT
            DISCORD_TOKEN_INPUT=$(echo "$DISCORD_TOKEN_INPUT" | tr -d '[:space:]')
            if [[ -n "$DISCORD_TOKEN_INPUT" ]]; then
                run_as_oc "openclaw config set channels.discord.botToken '${DISCORD_TOKEN_INPUT}'" > /dev/null 2>&1
                log_info "Discord Bot Token saved. Bot will come online after service restart."
                run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
            else
                log_warn "No input, cancelled."
            fi
            ;;
        3)
            echo ""
            echo -e "  WhatsApp uses Web QR code pairing, please visit Web Console → Channels → WhatsApp."
            ;;
        4)
            echo ""
            prompt_with_default "Enter Slack Bot Token (xoxb-...)" "" SLACK_TOKEN_INPUT
            SLACK_TOKEN_INPUT=$(echo "$SLACK_TOKEN_INPUT" | tr -d '[:space:]')
            if [[ -n "$SLACK_TOKEN_INPUT" ]]; then
                run_as_oc "openclaw config set channels.slack.botToken '${SLACK_TOKEN_INPUT}'" > /dev/null 2>&1
                log_info "Slack Bot Token saved. Effective after service restart."
                run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
            else
                log_warn "No input, cancelled."
            fi
            ;;
        5)
            echo ""
            prompt_with_default "Enter Feishu App ID" "" FEISHU_APPID
            prompt_with_default "Enter Feishu App Secret" "" FEISHU_SECRET
            FEISHU_APPID=$(echo "$FEISHU_APPID" | tr -d '[:space:]')
            FEISHU_SECRET=$(echo "$FEISHU_SECRET" | tr -d '[:space:]')
            if [[ -n "$FEISHU_APPID" && -n "$FEISHU_SECRET" ]]; then
                run_as_oc "openclaw config set channels.feishu.appId '${FEISHU_APPID}'" > /dev/null 2>&1
                run_as_oc "openclaw config set channels.feishu.appSecret '${FEISHU_SECRET}'" > /dev/null 2>&1
                log_info "Feishu config saved. Effective after service restart."
                run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
            else
                log_warn "Incomplete information, cancelled."
            fi
            ;;
        6)
            echo ""
            set +e
            run_wizard_as_oc 'openclaw configure --section channels'
            set -e
            echo ""
            run_as_oc 'openclaw daemon restart' > /dev/null 2>&1 || true
            log_info "Service restarted."
            ;;
        *)
            echo -e "\n  Returned."
            ;;
    esac
    exit 0
}

# ── Management mode: Telegram pairing assistant ──
mgmt_telegram_pairing() {
    echo ""
    echo -e "  ${CYAN}${BOLD}Telegram Pairing Assistant${NC}"
    echo ""

    # 1. Check if Token is configured
    local TG_TOKEN
    TG_TOKEN=$(run_as_oc "openclaw config get channels.telegram.botToken 2>/dev/null" 2>/dev/null | tr -d '[:space:]"' || true)
    if [[ -z "$TG_TOKEN" || "$TG_TOKEN" == "null" || "$TG_TOKEN" == "undefined" || "$TG_TOKEN" == "__OPENCLAW_REDACTED__" ]]; then
        # Try reading directly from config file
        local _cf="${OPENCLAW_HOME}/.openclaw/openclaw.json"
        if [ -f "$_cf" ]; then
            TG_TOKEN=$(python3 -c "import json; d=json.load(open('${_cf}')); print(d.get('channels',{}).get('telegram',{}).get('botToken',''))" 2>/dev/null || true)
        fi
    fi

    if [[ -z "$TG_TOKEN" || "$TG_TOKEN" == "null" ]]; then
        log_warn "No Telegram Bot Token detected. Please configure the channel first."
        return 0
    fi

    # 2. Network diagnostics
    log_info "Diagnosing Telegram API connectivity..."
    local TG_VERIFY
    TG_VERIFY=$(curl -s --connect-timeout 5 --max-time 10 "https://api.telegram.org/bot${TG_TOKEN}/getMe" 2>/dev/null || echo '{"ok":false}')
    if echo "$TG_VERIFY" | grep -q '"ok":true'; then
        local BOT_NAME
        BOT_NAME=$(echo "$TG_VERIFY" | grep -o '"username":"[^"]*"' | head -1 | cut -d'"' -f4)
        echo -e "  ${GREEN}✅ Telegram API connection OK — @${BOT_NAME}${NC}"
    else
        echo -e "  ${RED}❌ Unable to connect to Telegram API${NC}"
        echo ""
        echo -e "  ${YELLOW}Possible causes:${NC}"
        echo -e "    1. Server network cannot reach api.telegram.org"
        echo -e "    2. Bot Token is incorrect"
        echo ""
        echo -e "  ${YELLOW}Troubleshooting command:${NC}"
        echo -e "    ${CYAN}curl -v https://api.telegram.org/bot<TOKEN>/getMe${NC}"
        echo ""
        prompt_with_default "Continue attempting to pair anyway? (y/n)" "n" FORCE_CONTINUE
        if [[ "${FORCE_CONTINUE,,}" != "y" ]]; then
            return 0
        fi
    fi

    # 3. Ensure service is running
    if ! ss -ltn 2>/dev/null | grep -q ":${GATEWAY_PORT}"; then
        log_info "Service not running, starting..."
        run_as_oc 'openclaw daemon start' > /dev/null 2>&1 || true
        local _ready=0
        for _w in $(seq 1 15); do
            sleep 2
            if ss -ltn 2>/dev/null | grep -q ":${GATEWAY_PORT}"; then
                _ready=1; break
            fi
            printf "." >&2
        done
        echo "" >&2
        if [ "$_ready" -eq 1 ]; then
            log_info "Service started."
        else
            log_warn "Service startup timed out, pairing may be affected."
        fi
    else
        log_info "Service is running ✓"
    fi

    # 4. Guide user through steps
    echo ""
    echo -e "  ${GREEN}╔══════════════════════════════════════════════════╗${NC}"
    echo -e "  ${GREEN}║  Please send /start to the Bot in Telegram       ║${NC}"
    echo -e "  ${GREEN}║  Then come back here and press Enter,            ║${NC}"
    echo -e "  ${GREEN}║  the script will auto-detect the pairing request ║${NC}"
    echo -e "  ${GREEN}╚══════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  ${YELLOW}After sending /start, press Enter to continue (or type q to quit)...${NC}"
    read -r _wait_input </dev/tty
    if [[ "$_wait_input" == "q" || "$_wait_input" == "Q" ]]; then
        echo -e "\n  Pairing exited."
        return 0
    fi

    # 5. Auto-detect and approve pairing (3 retry rounds)
    local AUTO_PAIRED=0
    for attempt in 1 2 3; do
        log_info "Detecting pairing request... (round ${attempt}/3)"
        local PAIRING_RESULT
        PAIRING_RESULT=$(run_as_oc 'openclaw pairing list telegram --json 2>/dev/null' 2>/dev/null || true)

        local PENDING_CODES=""
        if [[ -n "$PAIRING_RESULT" ]]; then
            if command -v jq &>/dev/null; then
                PENDING_CODES=$(echo "$PAIRING_RESULT" | jq -r '.requests[]?.code // empty' 2>/dev/null || true)
            fi
            if [[ -z "$PENDING_CODES" ]]; then
                PENDING_CODES=$(echo "$PAIRING_RESULT" | grep -o '"code"[[:space:]]*:[[:space:]]*"[^"]*"' | cut -d'"' -f4 || true)
            fi
        fi

        if [[ -n "$PENDING_CODES" ]]; then
            while IFS= read -r CODE; do
                [[ -z "$CODE" ]] && continue
                log_info "Found pairing request: ${CODE}"
                local APPROVE_RESULT
                APPROVE_RESULT=$(run_as_oc "openclaw pairing approve telegram '${CODE}' 2>&1" 2>/dev/null || true)
                if echo "$APPROVE_RESULT" | grep -qi "approved\|success\|ok"; then
                    echo ""
                    echo -e "  ${GREEN}${BOLD}🎉 Telegram pairing successful! (Code: ${CODE})${NC}"
                    AUTO_PAIRED=1
                    break 2
                else
                    log_warn "Approval response: $APPROVE_RESULT"
                fi
            done <<< "$PENDING_CODES"
        fi

        if [ $attempt -lt 3 ]; then
            log_info "Not detected, retrying in 8 seconds..."
            sleep 8
        fi
    done

    # 6. Auto-detection failed → manual input fallback
    if [ "$AUTO_PAIRED" -eq 0 ]; then
        echo ""
        echo -e "  ${YELLOW}Pairing request not auto-detected.${NC}"
        echo ""
        echo -e "  ${YELLOW}Possible causes:${NC}"
        echo -e "    • Bot did not receive /start (server-to-TG network issue)"
        echo -e "    • Telegram plugin not properly initialized"
        echo ""
        echo -e "  ${CYAN}If the Bot replied with a pairing code, enter it manually (Enter to skip):${NC}"
        printf "  Pairing code: " >&2
        read -r MANUAL_CODE </dev/tty
        MANUAL_CODE=$(echo "$MANUAL_CODE" | tr -d '[:space:]')
        if [[ -n "$MANUAL_CODE" ]]; then
            local APPROVE_RESULT
            APPROVE_RESULT=$(run_as_oc "openclaw pairing approve telegram '${MANUAL_CODE}' 2>&1" 2>/dev/null || true)
            if echo "$APPROVE_RESULT" | grep -qi "approved\|success\|ok"; then
                echo -e "  ${GREEN}${BOLD}🎉 Telegram pairing successful!${NC}"
            else
                log_warn "Pairing failed: $APPROVE_RESULT"
                echo ""
                echo -e "  ${CYAN}Manual pairing commands:${NC}"
                echo -e "    ${CYAN}sudo su - ${OPENCLAW_USER}${NC}"
                echo -e "    ${CYAN}openclaw pairing list telegram${NC}"
                echo -e "    ${CYAN}openclaw pairing approve telegram <pairing-code>${NC}"
            fi
        else
            echo ""
            echo -e "  ${CYAN}Manual pairing commands:${NC}"
            echo -e "    ${CYAN}sudo su - ${OPENCLAW_USER}${NC}"
            echo -e "    ${CYAN}openclaw pairing list telegram${NC}"
            echo -e "    ${CYAN}openclaw pairing approve telegram <pairing-code>${NC}"
        fi
    fi

    return 0
}

# ==============================================================================
# Main Process
# ==============================================================================
clear
show_banner
echo ""

# ── [Feature 10] Check if already installed ──
check_existing_installation

# ==============================================================================
# [Step 0] Environment Detection + System Compatibility Check
# ==============================================================================
step_header 0 "Environment Detection & System Compatibility Check"

if [ "$EUID" -ne 0 ]; then
    log_error "This script requires root privileges. Please run with: sudo bash install.sh"
    exit 1
fi

if [ -f /etc/os-release ]; then
    . /etc/os-release
    if [[ "$ID" != "ubuntu" && "$ID" != "debian" ]]; then
        log_error "Unsupported operating system: $ID. This script only supports Ubuntu / Debian."
        exit 1
    fi
    log_info "Operating system: $PRETTY_NAME ($(uname -m))"
else
    log_error "Unable to detect operating system type."
    exit 1
fi

ARCH=$(uname -m)
if [[ "$ARCH" != "x86_64" && "$ARCH" != "aarch64" ]]; then
    log_warn "Non-standard CPU architecture: $ARCH, may encounter compatibility issues."
fi

# [Feature 6] System compatibility matrix: memory detection + auto add swap
MEM_TOTAL_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
MEM_TOTAL_MB=$((MEM_TOTAL_KB / 1024))
# Approximate correction for non-standard memory values (e.g. 981MB → ~1G, 1960MB → ~2G)
if   [ "$MEM_TOTAL_MB" -ge 900  ] && [ "$MEM_TOTAL_MB" -lt 1100 ]; then MEM_APPROX="1G (~${MEM_TOTAL_MB}MB)"
elif [ "$MEM_TOTAL_MB" -ge 1800 ] && [ "$MEM_TOTAL_MB" -lt 2200 ]; then MEM_APPROX="2G (~${MEM_TOTAL_MB}MB)"
elif [ "$MEM_TOTAL_MB" -ge 3600 ] && [ "$MEM_TOTAL_MB" -lt 4400 ]; then MEM_APPROX="4G (~${MEM_TOTAL_MB}MB)"
elif [ "$MEM_TOTAL_MB" -ge 7200 ] && [ "$MEM_TOTAL_MB" -lt 8800 ]; then MEM_APPROX="8G (~${MEM_TOTAL_MB}MB)"
else MEM_APPROX="${MEM_TOTAL_MB}MB"
fi
log_info "Physical memory: ${MEM_APPROX}"

DISK_AVAIL=$(df -h / | awk 'NR==2{print $4}')
log_info "Available disk: ${DISK_AVAIL}"

if [ "$MEM_TOTAL_MB" -lt 2048 ]; then
    log_warn "Memory less than 2G (actual: ${MEM_TOTAL_MB}MB), auto-adding 2G swap to improve install success rate."
    SWAP_EXISTS=$(swapon --show | grep -v Filename | wc -l)
    if [ "$SWAP_EXISTS" -eq 0 ]; then
        start_spinner "Creating 2G swap..."
        fallocate -l 2G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=2048 status=none
        chmod 600 /swapfile
        mkswap /swapfile > /dev/null
        swapon /swapfile
        if ! grep -q "/swapfile" /etc/fstab; then
            echo "/swapfile none swap sw 0 0" >> /etc/fstab
        fi
        stop_spinner
        log_info "Successfully added 2G swap."
    else
        log_info "Swap already exists, skipping."
    fi
else
    log_info "Memory sufficient, no swap needed."
fi

# [Feature 8] Network connectivity check
log_info "Checking network connectivity..."
NET_OK=true
for target in "registry.npmjs.org" "github.com"; do
    if curl -fsSL --connect-timeout 5 --max-time 10 "https://${target}" > /dev/null 2>&1; then
        log_info "  → ${target} ✓"
    else
        log_warn "  → ${target} ✗ (may affect installation)"
        NET_OK=false
    fi
done

# Special check for Telegram API
if curl -fsSL --connect-timeout 5 --max-time 10 "https://api.telegram.org" > /dev/null 2>&1; then
    log_info "  → api.telegram.org ✓"
else
    log_warn "  → api.telegram.org ✗ (cannot reach Telegram, ensure network is available before configuring Bot)"
fi

if [ "$NET_OK" = false ]; then
    log_warn "Some network targets are unreachable, installation may be affected."
fi

step_done "Environment detection complete"

# ==============================================================================
# [Step 1] Interactive Configuration Collection
# ==============================================================================
step_header 1 "Collect Basic Configuration"

prompt_with_default "Enter OpenClaw service port" "18789" OC_PORT
if ! [[ "$OC_PORT" =~ ^[0-9]+$ ]] || [ "$OC_PORT" -lt 1 ] || [ "$OC_PORT" -gt 65535 ]; then
    log_error "Invalid port number: $OC_PORT"
    exit 1
fi
GATEWAY_PORT="$OC_PORT"

echo ""
echo -e "  ${CYAN}Select gateway network bind mode:${NC}"
echo -e "    ${CYAN}1)${NC} loopback  — Local access only (127.0.0.1), most secure"
echo -e "    ${CYAN}2)${NC} lan       — LAN access (0.0.0.0), suitable for VPS"
echo -e "    ${CYAN}3)${NC} tailnet   — Access via Tailscale network"
echo -e "    ${CYAN}4)${NC} auto      — Auto-detect best mode"
prompt_with_default "Enter selection (1-4)" "2" OC_BIND_CHOICE
case "$OC_BIND_CHOICE" in
    1) OC_BIND="loopback" ;;
    2) OC_BIND="lan" ;;
    3) OC_BIND="tailnet" ;;
    4) OC_BIND="auto" ;;
    *) OC_BIND="lan"; log_warn "Invalid selection, defaulting to lan mode." ;;
esac

echo ""
echo -e "  ${CYAN}Note: Docker provides a secure isolated sandbox environment for AI-generated code execution.${NC}"
prompt_with_default "Install and enable Docker sandbox component? (y/n)" "y" OC_ENABLE_DOCKER

echo ""
echo -e "  ${CYAN}Note: UFW firewall can manage port access rules.${NC}"
echo -e "  ${CYAN}       Most cloud providers (AWS/Oracle/etc.) already have security group firewalls,${NC}"
echo -e "  ${CYAN}       so local UFW is not required in those cases.${NC}"
prompt_with_default "Install and configure UFW firewall? (y/n)" "n" OC_ENABLE_UFW

step_done "Configuration collected"

# ==============================================================================
# [Feature 7] Pre-installation Summary Confirmation
# ==============================================================================
echo ""
echo -e "${GREEN}┌──────────────────────────────────────────────────────────┐${NC}"
echo -e "${GREEN}│${NC}  📋 ${BOLD}Pre-Installation Summary${NC}"
echo -e "${GREEN}├──────────────────────────────────────────────────────────┤${NC}"
echo -e "${GREEN}│${NC}  Operating System .... ${CYAN}${PRETTY_NAME:-Unknown}${NC}"
echo -e "${GREEN}│${NC}  CPU Architecture .... ${CYAN}${ARCH}${NC}"
echo -e "${GREEN}│${NC}  Physical Memory ..... ${CYAN}${MEM_APPROX}${NC}"
echo -e "${GREEN}│${NC}  Available Disk ...... ${CYAN}${DISK_AVAIL}${NC}"
echo -e "${GREEN}├──────────────────────────────────────────────────────────┤${NC}"
echo -e "${GREEN}│${NC}  Gateway Port ........ ${CYAN}${OC_PORT}${NC}"
echo -e "${GREEN}│${NC}  Bind Mode ........... ${CYAN}${OC_BIND}${NC}"
echo -e "${GREEN}│${NC}  Docker Sandbox ...... ${CYAN}${OC_ENABLE_DOCKER}${NC}"
echo -e "${GREEN}│${NC}  UFW Firewall ........ ${CYAN}${OC_ENABLE_UFW}${NC}"
echo -e "${GREEN}│${NC}  Run As User ......... ${CYAN}${OPENCLAW_USER}${NC}"
echo -e "${GREEN}└──────────────────────────────────────────────────────────┘${NC}"
echo ""
prompt_with_default "Confirm the above and start installation? (y/n)" "y" CONFIRM_INSTALL
if [[ "${CONFIRM_INSTALL,,}" != "y" ]]; then
    echo -e "\n  ${YELLOW}Installation cancelled.${NC}"
    exit 0
fi

# ==============================================================================
# [Step 2] Install System Dependencies
# ==============================================================================
step_header 2 "Install System Dependencies"

start_spinner "Updating apt cache and installing base tools..."
apt-get update -qq > /dev/null 2>&1 || log_warn "apt-get update returned non-zero (some sources may be unavailable), continuing..."
apt-get install -y -qq curl git acl jq openssl > /dev/null 2>&1
stop_spinner
log_info "Base tools installed (curl, git, acl, jq, openssl)"

# Install Node.js (v22, openclaw requires >=22)
if ! command -v node &> /dev/null || [[ $(node -v | cut -d. -f1 | sed 's/v//') -lt 22 ]]; then
    start_spinner "Installing Node.js v22..."
    curl -fsSL https://deb.nodesource.com/setup_22.x | bash - > /dev/null 2>&1
    apt-get install -y -qq nodejs > /dev/null 2>&1
    stop_spinner
    log_info "Node.js installed: $(node -v)"
else
    log_info "Node.js already installed: $(node -v)"
fi

# Install pnpm
if ! command -v pnpm &> /dev/null; then
    start_spinner "Installing pnpm..."
    npm install -g pnpm > /dev/null 2>&1
    stop_spinner
    log_info "pnpm installed: $(pnpm -v)"
else
    log_info "pnpm already installed: $(pnpm -v)"
fi

# Install Docker
if [[ "${OC_ENABLE_DOCKER,,}" == "y" ]]; then
    if ! command -v docker &> /dev/null; then
        start_spinner "Installing Docker (may take a few minutes)..."
        curl -fsSL https://get.docker.com | bash > /dev/null 2>&1
        systemctl enable --now docker > /dev/null 2>&1
        stop_spinner
        log_info "Docker installed: $(docker --version)"
    else
        log_info "Docker already installed: $(docker --version)"
    fi
fi

step_done "System dependencies installed"

# ==============================================================================
# [Step 3] Create Dedicated User
# ==============================================================================
step_header 3 "Configure Runtime Environment & Dedicated User"

if id "$OPENCLAW_USER" &>/dev/null; then
    log_info "User '${OPENCLAW_USER}' already exists."
    if [ ! -d "$OPENCLAW_HOME" ]; then
        mkdir -p "$OPENCLAW_HOME"
        chown "${OPENCLAW_USER}:${OPENCLAW_USER}" "$OPENCLAW_HOME"
        log_info "Rebuilt user home directory $OPENCLAW_HOME."
    fi
else
    log_info "Creating dedicated user '${OPENCLAW_USER}'..."
    useradd -m -s /bin/bash "$OPENCLAW_USER"
fi
if [[ "${OC_ENABLE_DOCKER,,}" == "y" ]]; then
    usermod -aG docker "$OPENCLAW_USER" 2>/dev/null || true
fi

log_info "Enabling systemd lingering (for user-level daemon)..."
loginctl enable-linger "$OPENCLAW_USER"

step_done "Runtime environment configured"

# ==============================================================================
# [Step 4] Install OpenClaw Core
# ==============================================================================
step_header 4 "Install OpenClaw"

log_info "Configuring pnpm global directory..."
run_as_oc 'mkdir -p ~/.local/share/pnpm ~/.local/bin && pnpm config set global-dir ~/.local/share/pnpm && pnpm config set global-bin-dir ~/.local/bin'

# Ensure environment variables are in .bashrc
if ! grep -q "PNPM_HOME" "${OPENCLAW_HOME}/.bashrc"; then
    cat >> "${OPENCLAW_HOME}/.bashrc" <<'BASHRC'
export PNPM_HOME="$HOME/.local/share/pnpm"
export PATH="$HOME/.local/bin:$PNPM_HOME:$PATH"
BASHRC
    chown "${OPENCLAW_USER}:${OPENCLAW_USER}" "${OPENCLAW_HOME}/.bashrc"
fi

log_info "Downloading and installing OpenClaw (this may take a few minutes)..."
# Use overwrite single-line display for pnpm Progress info to avoid screen flooding
run_as_oc 'pnpm install -g openclaw@latest 2>&1 || npm install -g openclaw@latest --prefix "$HOME/.local" 2>&1' | while IFS= read -r line; do
    if [[ "$line" == *"Progress:"* ]]; then
        # Extract Progress line, overwrite same line
        printf "\r  ${CYAN}⠧${NC} %s" "$line" >&2
    fi
done
printf "\r\033[K" >&2  # Clear progress line

# Verify installation
OPENCLAW_VER=$(run_as_oc 'openclaw --version' 2>&1) || true
if [ -n "$OPENCLAW_VER" ]; then
    log_info "OpenClaw installed successfully: v${OPENCLAW_VER}"
else
    log_error "OpenClaw installation verification failed, please check the log."
    exit 1
fi

step_done "OpenClaw installed"

# ==============================================================================
# [Step 5] Initialize Base Configuration + Generate Token
# ==============================================================================
step_header 5 "Initialize Base Configuration"

log_info "Initializing base configuration via openclaw onboard..."
run_as_oc 'openclaw onboard --non-interactive --accept-risk 2>&1' | grep -v -i "error:\|gateway closed\|abnormal closure\|no close reason\|SECURITY ERROR\|plaintext ws://" || true

log_info "Setting gateway port: ${OC_PORT}"
run_as_oc "openclaw config set gateway.port ${OC_PORT}" > /dev/null 2>&1

log_info "Setting gateway bind mode: ${OC_BIND}"
run_as_oc "openclaw config set gateway.bind ${OC_BIND}" > /dev/null 2>&1

# [Feature 9] Generate new random Token on every run
GATEWAY_TOKEN=$(openssl rand -hex 24)
log_info "Generating new auth token (randomly generated each install)..."
run_as_oc "openclaw config set gateway.auth.token '${GATEWAY_TOKEN}'" > /dev/null 2>&1
run_as_oc "openclaw config set gateway.auth.mode token" > /dev/null 2>&1
run_as_oc "openclaw config set gateway.mode local" > /dev/null 2>&1

log_info "Enabling Web Console direct access over HTTP..."
run_as_oc "openclaw config set gateway.controlUi.allowInsecureAuth true" > /dev/null 2>&1
run_as_oc "openclaw config set gateway.controlUi.dangerouslyDisableDeviceAuth true" > /dev/null 2>&1
# v2026.2.23+: non-loopback bind requires setting allowedOrigins or enabling HostHeader fallback, otherwise gateway refuses to start
run_as_oc "openclaw config set gateway.controlUi.dangerouslyAllowHostHeaderOriginFallback true" > /dev/null 2>&1

log_info "Base configuration initialized."

# Display summary of auto-configured settings
echo ""
echo -e "${GREEN}┌──────────────────────────────────────────────────────────────┐${NC}"
echo -e "${GREEN}│${NC}  📋 ${YELLOW}The following were auto-configured by the script${NC}"
echo -e "${GREEN}├──────────────────────────────────────────────────────────────┤${NC}"
echo -e "${GREEN}│${NC}  gateway.port ........... ${CYAN}${OC_PORT}${NC}"
echo -e "${GREEN}│${NC}  gateway.bind ........... ${CYAN}${OC_BIND}${NC}"
echo -e "${GREEN}│${NC}  gateway.mode ........... ${CYAN}local${NC}"
echo -e "${GREEN}│${NC}  gateway.auth.mode ...... ${CYAN}token${NC}"
echo -e "${GREEN}│${NC}  gateway.auth.token ..... ${CYAN}${GATEWAY_TOKEN:0:12}...${NC}  ← randomly generated"
echo -e "${GREEN}│${NC}  session.dmScope ........ ${CYAN}per-channel-peer${NC}"
echo -e "${GREEN}│${NC}  workspace .............. ${CYAN}~/.openclaw/workspace${NC}"

# Check if a model was auto-set by onboard
OC_MODEL=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null) || OC_MODEL=""
if [ -n "$OC_MODEL" ]; then
    echo -e "${GREEN}├──────────────────────────────────────────────────────────────┤${NC}"
    echo -e "${GREEN}│${NC}  ${YELLOW}⚠ AI model was auto-detected${NC}"
    echo -e "${GREEN}│${NC}  model.primary .......... ${CYAN}${OC_MODEL}${NC}"
    echo -e "${GREEN}│${NC}  Reason: onboard detected existing AI credentials and set them automatically"
    echo -e "${GREEN}│${NC}  ${YELLOW}To change, re-select in the Model configuration wizard below${NC}"
fi

echo -e "${GREEN}└──────────────────────────────────────────────────────────────┘${NC}"

step_done "Base configuration complete"

# ==============================================================================
# [Step 6] Configure AI Model (Interactive Wizard)
# ==============================================================================
step_header 6 "Configure AI Model (Official Interactive Wizard)"

# Record model before wizard to detect changes
OC_MODEL_BEFORE=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null | tr -d '[:space:]"' || true)

log_info "Launching official Model configuration wizard..."
echo -e "  ${YELLOW}Please complete the AI model provider configuration in the following prompts.${NC}"
if [ -n "$OC_MODEL" ]; then
    echo -e "  ${YELLOW}Currently auto-detected model: ${CYAN}${OC_MODEL}${NC}"
    echo -e "  ${YELLOW}If no change is needed, you may skip through the wizard.${NC}"
fi
echo ""
echo -e "  ${CYAN}📌 Multi-select model list tips (Models in /model picker):${NC}"
echo -e "     ${CYAN}↑↓${NC}  Arrow keys to move cursor       ${CYAN}Space${NC}  Select/deselect model"
echo -e "     ${CYAN}Type${NC} to filter/search               ${CYAN}Enter${NC}  Confirm all selections"
echo -e "     ${YELLOW}Tip: After selecting multiple models, you can quickly switch active model via management menu${NC}"
echo ""

set +e
run_wizard_as_oc 'openclaw configure --section model'
MODEL_EXIT=$?
set -e

if [ $MODEL_EXIT -eq 0 ]; then
    # Read model config after wizard
    OC_MODEL_AFTER=$(run_as_oc 'openclaw config get agents.defaults.model.primary 2>/dev/null' 2>/dev/null | tr -d '[:space:]"' || true)

    # If wizard set a new model but primary still points to the old auto-detected model,
    # try taking the first model from the configured models list as primary
    OC_MODELS_JSON=$(run_as_oc 'openclaw config get agents.defaults.models 2>/dev/null' 2>/dev/null || true)
    if [ -n "$OC_MODELS_JSON" ] && [ "$OC_MODELS_JSON" != "{}" ] && [ "$OC_MODELS_JSON" != "undefined" ]; then
        # Check if current primary is in the configured models list
        if [ -n "$OC_MODEL_AFTER" ] && ! echo "$OC_MODELS_JSON" | jq -e "has(\"${OC_MODEL_AFTER}\")" &>/dev/null 2>&1; then
            # primary not in list, use first entry as new primary
            FIRST_MODEL=$(echo "$OC_MODELS_JSON" | jq -r 'keys_unsorted[0] // empty' 2>/dev/null || true)
            if [ -n "$FIRST_MODEL" ] && [ "$FIRST_MODEL" != "null" ]; then
                log_warn "Default model '${OC_MODEL_AFTER}' not in configured model list, auto-switching to: ${FIRST_MODEL}"
                run_as_oc "openclaw config set agents.defaults.model.primary '${FIRST_MODEL}'" 2>/dev/null || true
                OC_MODEL_AFTER="$FIRST_MODEL"
            fi
        fi
    fi

    if [ -n "$OC_MODEL_AFTER" ]; then
        log_info "Current active model: ${OC_MODEL_AFTER}"
    fi
    step_done "AI model configuration complete"
else
    log_warn "AI model configuration may be incomplete (exit code: $MODEL_EXIT). Later: sudo su - ${OPENCLAW_USER} -c 'openclaw configure --section model'"
fi

# ==============================================================================
# [Step 7] Configure Message Channel (Select channel → Enter token → Auto-save)
# ==============================================================================
step_header 7 "Configure Message Channel"

# Pre-enable common channel plugins (silent, transparent to user)
ALL_CHANNEL_IDS=(telegram whatsapp discord slack signal line msteams feishu irc)

_ENTRIES_JSON="{"
for _i in "${!ALL_CHANNEL_IDS[@]}"; do
    [[ $_i -gt 0 ]] && _ENTRIES_JSON+=","
    _ENTRIES_JSON+="\"${ALL_CHANNEL_IDS[$_i]}\":{\"enabled\":true}"
done
_ENTRIES_JSON+="}"

run_as_oc "openclaw config set plugins.entries '${_ENTRIES_JSON}' --strict-json" > /dev/null 2>&1 || {
    for _cid in "${ALL_CHANNEL_IDS[@]}"; do
        run_as_oc "openclaw config set plugins.entries.${_cid}.enabled true" > /dev/null 2>&1 || true
    done
}

echo ""
echo -e "  ${CYAN}${BOLD}Select your message channel:${NC}"
echo ""
echo -e "    ${CYAN}1)${NC} Telegram  ${GREEN}(most popular, recommended)${NC}"
echo -e "    ${CYAN}2)${NC} Discord"
echo -e "    ${CYAN}3)${NC} WhatsApp"
echo -e "    ${CYAN}4)${NC} Slack"
echo -e "    ${CYAN}5)${NC} Feishu"
echo -e "    ${CYAN}6)${NC} Official full channel configuration wizard (advanced users)"
echo -e "    ${CYAN}7)${NC} Skip, configure later"
echo ""
prompt_with_default "Please select" "1" CHANNEL_CHOICE

case "$CHANNEL_CHOICE" in
    1)  # ── Telegram quick setup + instant pairing ──
        echo ""
        echo -e "  ${CYAN}${BOLD}Telegram Bot Configuration${NC}"
        echo ""
        echo -e "  ${YELLOW}Don't have a Bot Token yet?${NC}"
        echo -e "  Open Telegram → Search ${CYAN}@BotFather${NC} → Send ${CYAN}/newbot${NC} → Copy Token"
        echo ""
        prompt_with_default "Enter Telegram Bot Token" "" TG_TOKEN_INPUT
        TG_TOKEN_INPUT=$(echo "$TG_TOKEN_INPUT" | tr -d '[:space:]')

        if [[ -n "$TG_TOKEN_INPUT" ]]; then
            log_info "Verifying Bot Token..."
            TG_VERIFY=$(curl -s --connect-timeout 5 --max-time 10 "https://api.telegram.org/bot${TG_TOKEN_INPUT}/getMe" 2>/dev/null || echo '{"ok":false}')

            if echo "$TG_VERIFY" | grep -q '"ok":true'; then
                TG_BOT_NAME=$(echo "$TG_VERIFY" | grep -o '"username":"[^"]*"' | head -1 | cut -d'"' -f4)
                log_info "Token verified successfully — @${TG_BOT_NAME}"
                run_as_oc "openclaw config set channels.telegram.botToken '${TG_TOKEN_INPUT}'" > /dev/null 2>&1

                # ── Instant pairing flow: temporarily start daemon ──
                echo ""
                log_info "Temporarily starting service to complete Telegram pairing..."
                run_as_oc 'openclaw daemon install' 2>/dev/null || true
                run_as_oc 'openclaw daemon start' 2>/dev/null || true

                # Wait for gateway port to be ready
                _GW_UP=0
                for _t in $(seq 1 20); do
                    sleep 2
                    if ss -ltn 2>/dev/null | grep -q ":${OC_PORT}"; then
                        _GW_UP=1; break
                    fi
                    printf "." >&2
                done
                echo "" >&2

                if [ "$_GW_UP" -eq 1 ]; then
                    log_info "Service ready, waiting for Telegram plugin to initialize..."
                    sleep 5  # Give TG plugin a few extra seconds to connect to Telegram API

                    echo ""
                    echo -e "  ${GREEN}╔══════════════════════════════════════════════════╗${NC}"
                    echo -e "  ${GREEN}║  Now in Telegram:                                ║${NC}"
                    printf "  ${GREEN}║  1. Search @%-36s║${NC}\n" "${TG_BOT_NAME}"
                    echo -e "  ${GREEN}║  2. Click START or send /start                   ║${NC}"
                    echo -e "  ${GREEN}║  3. Bot will reply with a pairing code           ║${NC}"
                    echo -e "  ${GREEN}║  4. Come back here and press Enter to auto-pair  ║${NC}"
                    echo -e "  ${GREEN}╚══════════════════════════════════════════════════╝${NC}"
                    echo ""
                    echo -e "  ${YELLOW}After sending /start, press Enter to continue (type s to skip pairing)...${NC}"
                    read -r _pair_input </dev/tty || true
                    _pair_input=$(echo "$_pair_input" | tr -d '[:space:]')

                    if [[ "$_pair_input" != "s" && "$_pair_input" != "S" ]]; then
                        # Auto-detect pairing request (3 rounds)
                        _AUTO_PAIRED=0
                        for _attempt in 1 2 3; do
                            log_info "Detecting pairing request... (round ${_attempt}/3)"
                            _PAIR_JSON=$(run_as_oc 'openclaw pairing list telegram --json 2>/dev/null' 2>/dev/null || true)

                            _CODES=""
                            if [[ -n "$_PAIR_JSON" ]]; then
                                if command -v jq &>/dev/null; then
                                    _CODES=$(echo "$_PAIR_JSON" | jq -r '.requests[]?.code // empty' 2>/dev/null || true)
                                fi
                                if [[ -z "$_CODES" ]]; then
                                    _CODES=$(echo "$_PAIR_JSON" | grep -o '"code"[[:space:]]*:[[:space:]]*"[^"]*"' | cut -d'"' -f4 || true)
                                fi
                            fi

                            if [[ -n "$_CODES" ]]; then
                                while IFS= read -r _code; do
                                    [[ -z "$_code" ]] && continue
                                    log_info "Found pairing request: ${_code}"
                                    _APPROVE=$(run_as_oc "openclaw pairing approve telegram '${_code}' 2>&1" 2>/dev/null || true)
                                    if echo "$_APPROVE" | grep -qi "approved\|success\|ok"; then
                                        echo ""
                                        echo -e "  ${GREEN}${BOLD}🎉 Telegram pairing successful!${NC}"
                                        _AUTO_PAIRED=1
                                        break 2
                                    else
                                        log_warn "Approval response: $_APPROVE"
                                    fi
                                done <<< "$_CODES"
                            fi

                            if [ $_attempt -lt 3 ]; then
                                log_info "Not detected, retrying in 8 seconds..."
                                sleep 8
                            fi
                        done

                        # Auto-detection failed → manual input fallback
                        if [ "$_AUTO_PAIRED" -eq 0 ]; then
                            echo ""
                            echo -e "  ${YELLOW}Pairing request not auto-detected.${NC}"
                            echo -e "  ${YELLOW}Possible cause: Bot hasn't received /start yet, or network latency${NC}"
                            echo ""
                            echo -e "  ${CYAN}If Bot already replied with a pairing code, enter it manually (Enter to skip):${NC}"
                            printf "  Pairing code: " >&2
                            read -r _manual_code </dev/tty || true
                            _manual_code=$(echo "$_manual_code" | tr -d '[:space:]')
                            if [[ -n "$_manual_code" ]]; then
                                _APPROVE=$(run_as_oc "openclaw pairing approve telegram '${_manual_code}' 2>&1" 2>/dev/null || true)
                                if echo "$_APPROVE" | grep -qi "approved\|success\|ok"; then
                                    echo -e "  ${GREEN}${BOLD}🎉 Telegram pairing successful!${NC}"
                                else
                                    log_warn "Pairing failed: $_APPROVE"
                                    log_info "You can retry later via management mode 'Telegram Pairing Assistant'."
                                fi
                            else
                                log_info "Skipped pairing. Run bash install.sh later → select 'Telegram Pairing Assistant'"
                            fi
                        fi
                    else
                        log_info "Pairing skipped. Run bash install.sh later → select 'Telegram Pairing Assistant'"
                    fi
                else
                    log_warn "Service startup timed out. Pairing will be completed via management mode after installation."
                fi

                # Stop temporary daemon (Step 8 will officially daemon install + start)
                log_info "Pairing flow complete, stopping temporary service (Step 8 will start it officially)..."
                run_as_oc 'openclaw daemon stop' 2>/dev/null || true
                sleep 2

            else
                log_warn "Token verification failed, please check if it's correct. Saved anyway, can reconfigure later."
                run_as_oc "openclaw config set channels.telegram.botToken '${TG_TOKEN_INPUT}'" > /dev/null 2>&1
            fi
        else
            log_warn "No token entered, skipping Telegram configuration."
            log_info "Run bash install.sh later to enter management mode and reconfigure."
        fi
        ;;

    2)  # ── Discord quick setup ──
        echo ""
        echo -e "  ${CYAN}${BOLD}Discord Bot Configuration${NC}"
        echo ""
        echo -e "  ${YELLOW}Get Bot Token:${NC}"
        echo -e "  https://discord.com/developers/applications"
        echo -e "  Create Application → Bot → Reset Token → Copy"
        echo ""
        prompt_with_default "Enter Discord Bot Token" "" DISCORD_TOKEN_INPUT
        DISCORD_TOKEN_INPUT=$(echo "$DISCORD_TOKEN_INPUT" | tr -d '[:space:]')
        if [[ -n "$DISCORD_TOKEN_INPUT" ]]; then
            run_as_oc "openclaw config set channels.discord.botToken '${DISCORD_TOKEN_INPUT}'" > /dev/null 2>&1
            log_info "Discord Bot Token saved. Bot will come online automatically after service starts."
        else
            log_warn "No token entered, skipped."
        fi
        ;;

    3)  # ── WhatsApp ──
        echo ""
        echo -e "  ${CYAN}${BOLD}WhatsApp Configuration${NC}"
        echo ""
        echo -e "  WhatsApp uses Web QR code pairing, requires the service to be running first."
        echo -e "  After installation, visit Web Console → Channels → WhatsApp to scan QR code."
        log_info "Noted, complete WhatsApp configuration via Web Console after installation."
        ;;

    4)  # ── Slack ──
        echo ""
        echo -e "  ${CYAN}${BOLD}Slack Bot Configuration${NC}"
        echo ""
        echo -e "  ${YELLOW}Get Bot Token:${NC} https://api.slack.com/apps → Create App"
        echo ""
        prompt_with_default "Enter Slack Bot Token (xoxb-...)" "" SLACK_TOKEN_INPUT
        SLACK_TOKEN_INPUT=$(echo "$SLACK_TOKEN_INPUT" | tr -d '[:space:]')
        if [[ -n "$SLACK_TOKEN_INPUT" ]]; then
            run_as_oc "openclaw config set channels.slack.botToken '${SLACK_TOKEN_INPUT}'" > /dev/null 2>&1
            log_info "Slack Bot Token saved."
        else
            log_warn "No token entered, skipped."
        fi
        ;;

    5)  # ── Feishu ──
        echo ""
        echo -e "  ${CYAN}${BOLD}Feishu Bot Configuration${NC}"
        echo ""
        echo -e "  ${YELLOW}Get credentials:${NC} https://open.feishu.cn → Create App"
        echo ""
        prompt_with_default "Enter Feishu App ID" "" FEISHU_APPID
        prompt_with_default "Enter Feishu App Secret" "" FEISHU_SECRET
        FEISHU_APPID=$(echo "$FEISHU_APPID" | tr -d '[:space:]')
        FEISHU_SECRET=$(echo "$FEISHU_SECRET" | tr -d '[:space:]')
        if [[ -n "$FEISHU_APPID" && -n "$FEISHU_SECRET" ]]; then
            run_as_oc "openclaw config set channels.feishu.appId '${FEISHU_APPID}'" > /dev/null 2>&1
            run_as_oc "openclaw config set channels.feishu.appSecret '${FEISHU_SECRET}'" > /dev/null 2>&1
            log_info "Feishu configuration saved."
        else
            log_warn "Incomplete information, skipped."
        fi
        ;;

    6)  # ── Official full wizard (advanced) ──
        echo ""
        log_info "Launching official channel configuration wizard..."
        echo ""
        set +e
        run_wizard_as_oc 'openclaw configure --section channels'
        set -e
        ;;

    *)  # ── Skip ──
        echo ""
        log_info "Channel configuration skipped. Run bash install.sh later to enter management mode."
        ;;
esac

step_done "Message channel configuration complete"

# ==============================================================================
# [Step 8] Install and Start Daemon
# ==============================================================================
step_header 8 "Install and Start Daemon"

# Configure UFW firewall (only if user chose to install)
if [[ "${OC_ENABLE_UFW,,}" == "y" ]]; then
    if ! command -v ufw &> /dev/null; then
        start_spinner "Installing UFW..."
        apt-get install -y -qq ufw > /dev/null 2>&1
        stop_spinner
    fi
    log_info "Configuring UFW firewall (allowing all ports by default)..."
    ufw default allow incoming > /dev/null 2>&1 || true
    ufw default allow outgoing > /dev/null 2>&1 || true
    if ! ufw status | grep -q "Status: active"; then
        echo "y" | ufw enable > /dev/null 2>&1 || true
    fi
    log_info "UFW configured to allow all inbound/outbound traffic."
else
    log_info "UFW firewall configuration skipped (most cloud platforms already have security groups)."
fi

# Regardless of user UFW choice, check if UFW is active and allow gateway port
# Common in Oracle Cloud / Ubuntu and other environments with UFW enabled by default
if command -v ufw &>/dev/null && ufw status 2>/dev/null | grep -q "Status: active"; then
    if ! ufw status numbered 2>/dev/null | grep -q "${OC_PORT}"; then
        log_info "UFW firewall detected as active, auto-allowing gateway port ${OC_PORT}/tcp..."
        ufw allow "${OC_PORT}/tcp" comment "OpenClaw Gateway" > /dev/null 2>&1 || true
        log_info "UFW rule added: ${OC_PORT}/tcp ALLOW"
    fi
    # Also ensure SSH is not locked out
    ufw allow 22/tcp > /dev/null 2>&1 || true
fi

log_info "Installing Systemd service via official openclaw daemon command..."
run_as_oc 'openclaw daemon install'

start_spinner "Starting daemon..."
run_as_oc 'openclaw daemon start'

# Poll and wait for gateway port to be ready (up to 30 seconds)
GW_STARTED=0
for _w in $(seq 1 15); do
    sleep 2
    if ss -ltn 2>/dev/null | grep -q ":${OC_PORT}"; then
        GW_STARTED=1
        break
    fi
done
stop_spinner

if [ "$GW_STARTED" -eq 1 ]; then
    log_info "Gateway is ready on port ${OC_PORT}."
else
    log_warn "Port not ready after 30 seconds, continuing to check..."
fi

log_info "Checking daemon status..."
set +e
run_as_oc 'openclaw daemon status'
DAEMON_EXIT=$?
set -e

if [ $DAEMON_EXIT -eq 0 ]; then
    step_done "Daemon started successfully"
else
    log_warn "Daemon may have issues. Check later: sudo su - ${OPENCLAW_USER} -c 'openclaw daemon status'"
fi

# ==============================================================================
# Installation Complete
# ==============================================================================
echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║ ✅ INSTALLATION COMPLETE!                               ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "  Total elapsed: ${CYAN}$(total_elapsed)${NC}"
echo ""

# ── Service status detection ──
echo -e "  ${BOLD}🔍 Service Status Check:${NC}"
LISTEN_OK=0
# One more check (daemon status output may have taken a few more seconds)
if ss -ltn 2>/dev/null | grep -q ":${OC_PORT}"; then
    LISTEN_OK=1
elif [ "${GW_STARTED:-0}" -eq 0 ]; then
    # Polling failed above, give one last chance (extra 5 seconds)
    sleep 5
    ss -ltn 2>/dev/null | grep -q ":${OC_PORT}" && LISTEN_OK=1
fi

if [ "$LISTEN_OK" -eq 1 ]; then
    echo -e "  ${GREEN}✅ Gateway is listening on port ${OC_PORT}${NC}"
else
    echo -e "  ${RED}❌ Port ${OC_PORT} is not listening — daemon may not have started properly${NC}"
    echo -e "     ${YELLOW}Troubleshoot: sudo su - ${OPENCLAW_USER} -c 'openclaw daemon status'${NC}"
fi

LOCAL_OK=0
if [ "$LISTEN_OK" -eq 1 ]; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "http://127.0.0.1:${OC_PORT}/" 2>/dev/null || echo "000")
    if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "401" ] || [ "$HTTP_CODE" = "302" ]; then
        LOCAL_OK=1
        echo -e "  ${GREEN}✅ Local HTTP response OK (HTTP ${HTTP_CODE})${NC}"
    else
        echo -e "  ${YELLOW}⚠️  Local HTTP response abnormal (HTTP ${HTTP_CODE})${NC}"
    fi
fi

# Show Web access URLs (with Token)
HOST_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
PUBLIC_IP=$(curl -fsSL --connect-timeout 3 https://ifconfig.me 2>/dev/null || true)

echo ""
echo -e "  ${BOLD}📡 Web Console Access URLs:${NC}"

# ── Recommended: SSH Tunnel (resolves browser HTTPS/Secure Context limitation) ──
echo ""
echo -e "  ${GREEN}${BOLD}🔒 Recommended: SSH Tunnel (Secure + Full Features)${NC}"
echo -e "  ${YELLOW}  Browsers require HTTPS or localhost to use Web Chat properly.${NC}"
echo -e "  ${YELLOW}  Via SSH tunnel, access via localhost on your local machine — all features work.${NC}"
echo ""
echo -e "  ${CYAN}  Step 1 — Run on your local terminal:${NC}"
if [[ -n "${PUBLIC_IP}" ]]; then
    echo -e "  ${CYAN}  ssh -N -L ${OC_PORT}:127.0.0.1:${OC_PORT} root@${PUBLIC_IP}${NC}"
else
    echo -e "  ${CYAN}  ssh -N -L ${OC_PORT}:127.0.0.1:${OC_PORT} root@<your-server-ip>${NC}"
fi
echo ""
echo -e "  ${CYAN}  Step 2 — Open in local browser:${NC}"
if [[ -n "${GATEWAY_TOKEN}" ]]; then
    echo -e "  ${GREEN}${BOLD}  http://localhost:${OC_PORT}/?token=${GATEWAY_TOKEN}${NC}"
else
    echo -e "  ${GREEN}${BOLD}  http://localhost:${OC_PORT}${NC}"
fi

# ── Direct access URLs (HTTP, limited features) ──
echo ""
echo -e "  ${YELLOW}📎 Direct Access (HTTP, Web chat restricted, config page only):${NC}"
if [[ -n "${GATEWAY_TOKEN}" ]]; then
    if [[ -n "${PUBLIC_IP}" ]]; then
        echo -e "  ${CYAN}  Public: http://${PUBLIC_IP}:${OC_PORT}/?token=${GATEWAY_TOKEN}${NC}"
    fi
    if [[ -n "${HOST_IP}" ]] && [[ "${HOST_IP}" != "${PUBLIC_IP}" ]]; then
        echo -e "  ${CYAN}  LAN:    http://${HOST_IP}:${OC_PORT}/?token=${GATEWAY_TOKEN}${NC}"
    fi
    echo -e "  ${CYAN}  Local:  http://127.0.0.1:${OC_PORT}/?token=${GATEWAY_TOKEN}${NC}"
else
    if [[ -n "${PUBLIC_IP}" ]]; then
        echo -e "  ${CYAN}  http://${PUBLIC_IP}:${OC_PORT}${NC}"
    else
        echo -e "  ${CYAN}  http://${HOST_IP:-127.0.0.1}:${OC_PORT}${NC}"
    fi
fi

# ── Public network connectivity check ──
if [ "$LISTEN_OK" -eq 1 ] && [[ -n "${PUBLIC_IP}" ]] && [[ "${OC_BIND}" == "lan" ]]; then
    echo ""
    REMOTE_CODE=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "http://${PUBLIC_IP}:${OC_PORT}/" 2>/dev/null || echo "000")
    if [ "$REMOTE_CODE" = "200" ] || [ "$REMOTE_CODE" = "401" ] || [ "$REMOTE_CODE" = "302" ]; then
        echo -e "  ${GREEN}✅ Public port ${OC_PORT} is accessible${NC}"
    else
        echo -e "  ${YELLOW}⚠️  Public port ${OC_PORT} is not accessible (HTTP ${REMOTE_CODE})${NC}"
        echo ""
        echo -e "  ${YELLOW}${BOLD}Possible causes and solutions:${NC}"
        echo -e "  ${YELLOW}  1. Cloud platform security group/firewall has not opened port ${OC_PORT}${NC}"
        echo -e "  ${YELLOW}     • Oracle Cloud: Console → Networking → VCN → Security List → Add Ingress Rule${NC}"
        echo -e "  ${YELLOW}       Protocol: TCP, Source CIDR: 0.0.0.0/0, Destination Port: ${OC_PORT}${NC}"
        echo -e "  ${YELLOW}     • AWS: Security Group → Inbound Rules → Add TCP ${OC_PORT}${NC}"
        echo -e "  ${YELLOW}     • GCP: Firewall Rules → Allow TCP ${OC_PORT}${NC}"
        echo -e "  ${YELLOW}  2. Local firewall (iptables/ufw) has not opened port${NC}"
        echo -e "  ${YELLOW}     • ufw allow ${OC_PORT}/tcp${NC}"
        echo -e "  ${YELLOW}  3. Oracle Cloud instances have iptables DROP rules by default:${NC}"
        echo -e "  ${YELLOW}     • iptables -I INPUT -p tcp --dport ${OC_PORT} -j ACCEPT${NC}"
    fi
fi

echo ""
echo -e "  Network mode:     ${CYAN}${OC_BIND}${NC}"
echo -e "  Config directory: ${CYAN}${CONFIG_DIR}${NC}"

echo ""
echo -e "  ────────────────────────────────────────────────────────"
echo -e "  🔧 ${YELLOW}Common Operations (run as ${OPENCLAW_USER} user):${NC}"
echo -e "  ────────────────────────────────────────────────────────"
echo -e "    Switch user:          ${CYAN}sudo su - ${OPENCLAW_USER}${NC}"
echo ""
echo -e "    Check service status: ${CYAN}openclaw daemon status${NC}"
echo -e "    Restart service:      ${CYAN}openclaw daemon restart${NC}"
echo -e "    Stop service:         ${CYAN}openclaw daemon stop${NC}"
echo -e "    View logs:            ${CYAN}openclaw logs${NC}"
echo -e "    Health check:         ${CYAN}openclaw doctor${NC}"
echo ""
echo -e "  ────────────────────────────────────────────────────────"
echo -e "  📝 ${YELLOW}Further Configuration (if needed):${NC}"
echo -e "  ────────────────────────────────────────────────────────"
echo -e "    Modify model config:   ${CYAN}openclaw configure --section model${NC}"
echo -e "    Modify channel config: ${CYAN}openclaw configure --section channels${NC}"
echo -e "    Full config wizard:    ${CYAN}openclaw configure${NC}"
echo -e "    View current config:   ${CYAN}openclaw config get${NC}"
echo ""
echo -e "  ${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "  ${GREEN}║${NC}  💡 ${YELLOW}${BOLD}Run this script again to enter management mode${NC}               ${GREEN}║${NC}"
echo -e "  ${GREEN}║${NC}     ${CYAN}bash install.sh${NC}                                          ${GREEN}║${NC}"
echo -e "  ${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""

exit 0
