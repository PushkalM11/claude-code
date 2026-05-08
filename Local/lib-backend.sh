#!/bin/bash
# Shared NRP-only backend helpers for desktop Claude Code setup.

_script_path="${BASH_SOURCE[0]:-$0}"
if [ -n "${ZSH_VERSION:-}" ]; then
    _script_path="${(%):-%N}"
fi
SCRIPT_DIR="$(cd "$(dirname "$_script_path")" && pwd)"
unset _script_path

export CLAUDE_DESKTOP_STATE="${CLAUDE_DESKTOP_STATE:-$HOME/.claude-desktop}"
export CLAUDE_DESKTOP_CONFIG="${CLAUDE_DESKTOP_STATE}/config"
export CLAUDE_DESKTOP_API_KEY_FILE="${CLAUDE_DESKTOP_STATE}/api_key"

_extract_api_key_from_line() {
    local line="$1"
    printf '%s' "$line" | sed -E 's/^ANTHROPIC_API_KEY[[:space:]]*[=:]?[[:space:]]*"?([^"]+)"?/\1/'
}

_extract_api_key_from_file() {
    local file="$1"
    [ -f "$file" ] || return 1
    local raw
    raw="$(sed -nE '/^[[:space:]]*ANTHROPIC_API_KEY/p' "$file" | sed -n '1p')"
    [ -n "$raw" ] || return 1
    local parsed
    parsed="$(_extract_api_key_from_line "$raw")"
    [ -n "$parsed" ] || return 1
    [ "$parsed" != "$raw" ] || return 1
    printf '%s' "$parsed"
}

detect_env_file() {
    local candidates=(
        "${CLAUDE_CODE_ENV_FILE:-}"
        "$SCRIPT_DIR/.env"
        "$SCRIPT_DIR/api_keys.env"
        "$HOME/.env"
    )
    local f
    for f in "${candidates[@]}"; do
        [ -n "$f" ] || continue
        [ -f "$f" ] || continue
        if _extract_api_key_from_file "$f" >/dev/null 2>&1; then
            printf '%s' "$f"
            return 0
        fi
    done
    return 1
}

sync_api_key_from_env() {
    local env_file="${1:-}"
    local key=""
    if [ -n "$env_file" ]; then
        key="$(_extract_api_key_from_file "$env_file" 2>/dev/null || true)"
    else
        env_file="$(detect_env_file 2>/dev/null || true)"
        if [ -n "$env_file" ]; then
            key="$(_extract_api_key_from_file "$env_file" 2>/dev/null || true)"
        fi
    fi
    [ -n "$key" ] || return 1
    mkdir -p "$CLAUDE_DESKTOP_STATE"
    chmod 700 "$CLAUDE_DESKTOP_STATE" 2>/dev/null || true
    umask 077
    printf '%s' "$key" > "$CLAUDE_DESKTOP_API_KEY_FILE"
    chmod 600 "$CLAUDE_DESKTOP_API_KEY_FILE" 2>/dev/null || true
}

nrp_models_list() {
    cat <<'EOF'
qwen3-small|27B · 262k ctx · main — good default for coding
qwen3|397B (MoE) · 262k ctx · main — strongest, slower
gpt-oss|120B · 131k ctx · main
gemma|31B · 262k ctx · main
minimax-m2|230B · 204k ctx · main
gemma-small|~8B · 131k ctx · evaluating
kimi|1T MoE · 262k ctx · evaluating
glm-4.7|358B · 202k ctx · evaluating
olmo|32B · 65k ctx · evaluating
EOF
}

read_nrp_model_from_config() {
    NRP_MODEL=""
    if [ -f "$CLAUDE_DESKTOP_CONFIG" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            [[ "$line" =~ ^[[:space:]]*# ]] && continue
            [[ -z "${line// }" ]] && continue
            case "$line" in
                NRP_MODEL=*) NRP_MODEL="${line#NRP_MODEL=}" ;;
            esac
        done < "$CLAUDE_DESKTOP_CONFIG"
        NRP_MODEL="${NRP_MODEL//$'\r'/}"
        NRP_MODEL="${NRP_MODEL#"${NRP_MODEL%%[![:space:]]*}"}"
        NRP_MODEL="${NRP_MODEL%"${NRP_MODEL##*[![:space:]]}"}"
    fi
    [ -n "$NRP_MODEL" ] || NRP_MODEL="qwen3-small"
}

write_nrp_model_to_config() {
    local model="$1"
    mkdir -p "$CLAUDE_DESKTOP_STATE"
    chmod 700 "$CLAUDE_DESKTOP_STATE" 2>/dev/null || true
    if [ -f "$CLAUDE_DESKTOP_CONFIG" ] && grep -q '^NRP_MODEL=' "$CLAUDE_DESKTOP_CONFIG" 2>/dev/null; then
        if sed --version >/dev/null 2>&1; then
            sed -i "s/^NRP_MODEL=.*/NRP_MODEL=$model/" "$CLAUDE_DESKTOP_CONFIG"
        else
            sed -i '' "s/^NRP_MODEL=.*/NRP_MODEL=$model/" "$CLAUDE_DESKTOP_CONFIG"
        fi
    else
        {
            [ -f "$CLAUDE_DESKTOP_CONFIG" ] && cat "$CLAUDE_DESKTOP_CONFIG"
            echo "NRP_MODEL=$model"
        } > "${CLAUDE_DESKTOP_CONFIG}.tmp"
        mv "${CLAUDE_DESKTOP_CONFIG}.tmp" "$CLAUDE_DESKTOP_CONFIG"
    fi
    chmod 600 "$CLAUDE_DESKTOP_CONFIG" 2>/dev/null || true
}

nrp_export_env() {
    local model="$1"
    local key
    key="$(cat "$CLAUDE_DESKTOP_API_KEY_FILE" 2>/dev/null || true)"
    if [ -z "$key" ]; then
        echo "NRP API key missing at $CLAUDE_DESKTOP_API_KEY_FILE" >&2
        return 1
    fi
    export ANTHROPIC_BASE_URL="https://ellm.nrp-nautilus.io/anthropic"
    unset ANTHROPIC_AUTH_TOKEN
    export ANTHROPIC_API_KEY="$key"
    export ANTHROPIC_DEFAULT_OPUS_MODEL="$model"
    export ANTHROPIC_DEFAULT_SONNET_MODEL="$model"
    export ANTHROPIC_DEFAULT_HAIKU_MODEL="$model"
    export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1"
    export CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY="1"
    export CLAUDE_CODE_ENABLE_TELEMETRY="0"
    export API_TIMEOUT_MS="3000000"
    export DISABLE_TELEMETRY="1"
    unset CLAUDE_MODEL
}
