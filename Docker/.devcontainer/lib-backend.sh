#!/bin/bash
# Shared paths and NRP model list for setup.sh + model-select.sh

export CLAUDE_DEVCONTAINER_STATE="${CLAUDE_DEVCONTAINER_STATE:-$HOME/.claude-devcontainer}"
export CLAUDE_DEVCONTAINER_CONFIG="${CLAUDE_DEVCONTAINER_STATE}/config"
export CLAUDE_DEVCONTAINER_API_KEY_FILE="${CLAUDE_DEVCONTAINER_STATE}/api_key"

# NRP ellm model ids (see NRP docs; "main" tier preferred for Claude Code)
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

nrp_export_env() {
    local model="$1"
    local key
    key=$(cat "$CLAUDE_DEVCONTAINER_API_KEY_FILE" 2>/dev/null) || true
    if [ -z "$key" ]; then
        echo "⚠️  NRP API key missing at $CLAUDE_DEVCONTAINER_API_KEY_FILE" >&2
        return 1
    fi
    export ANTHROPIC_BASE_URL="https://ellm.nrp-nautilus.io/anthropic"
    # Claude Code warns if both API_KEY and AUTH_TOKEN are set; NRP uses API key flow only.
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

ollama_export_env() {
    export ANTHROPIC_AUTH_TOKEN="ollama"
    export ANTHROPIC_BASE_URL="http://localhost:11434"
    unset ANTHROPIC_API_KEY
    unset ANTHROPIC_DEFAULT_OPUS_MODEL
    unset ANTHROPIC_DEFAULT_SONNET_MODEL
    unset ANTHROPIC_DEFAULT_HAIKU_MODEL
}

read_backend_from_config() {
    BACKEND=""
    NRP_MODEL=""
    if [ -f "$CLAUDE_DEVCONTAINER_CONFIG" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            [[ "$line" =~ ^[[:space:]]*# ]] && continue
            [[ -z "${line// }" ]] && continue
            case "$line" in
                BACKEND=*) BACKEND="${line#BACKEND=}" ;;
                NRP_MODEL=*) NRP_MODEL="${line#NRP_MODEL=}" ;;
            esac
        done < "$CLAUDE_DEVCONTAINER_CONFIG"
        BACKEND="${BACKEND//$'\r'/}"
        BACKEND="${BACKEND#"${BACKEND%%[![:space:]]*}"}"
        BACKEND="${BACKEND%"${BACKEND##*[![:space:]]}"}"
        NRP_MODEL="${NRP_MODEL//$'\r'/}"
        NRP_MODEL="${NRP_MODEL#"${NRP_MODEL%%[![:space:]]*}"}"
        NRP_MODEL="${NRP_MODEL%"${NRP_MODEL##*[![:space:]]}"}"
    fi
    if [ -z "$BACKEND" ] && [ -n "${CLAUDE_CODE_BACKEND:-}" ]; then
        BACKEND="$CLAUDE_CODE_BACKEND"
        BACKEND="${BACKEND//$'\r'/}"
        BACKEND="${BACKEND#"${BACKEND%%[![:space:]]*}"}"
        BACKEND="${BACKEND%"${BACKEND##*[![:space:]]}"}"
    fi
    if [ -z "$BACKEND" ]; then
        BACKEND="ollama"
    fi
}
