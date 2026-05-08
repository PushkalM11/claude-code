#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib-backend.sh"

check_dep() {
    local cmd="$1"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing required command: $cmd" >&2
        return 1
    fi
}

ensure_shell_hook() {
    local rc_file="$1"
    local hook_line="[ -f \"$SCRIPT_DIR/model-select.sh\" ] && source \"$SCRIPT_DIR/model-select.sh\""
    touch "$rc_file"
    if ! grep -Fqx "$hook_line" "$rc_file" 2>/dev/null; then
        echo "" >> "$rc_file"
        echo "# Claude Code NRP local setup" >> "$rc_file"
        echo "$hook_line" >> "$rc_file"
    fi
}

echo "== Claude Code local install (NRP-only) =="
check_dep node
check_dep npm

if command -v claude >/dev/null 2>&1; then
    echo "Claude Code CLI already installed: $(claude --version 2>/dev/null || echo 'version check unavailable')"
else
    echo "Installing Claude Code CLI globally..."
    npm install -g @anthropic-ai/claude-code
fi

mkdir -p "$CLAUDE_DESKTOP_STATE"
chmod 700 "$CLAUDE_DESKTOP_STATE" 2>/dev/null || true

if sync_api_key_from_env; then
    src_file="$(detect_env_file 2>/dev/null || true)"
    echo "Loaded NRP API key from: ${src_file:-unknown}"
else
    echo "Could not find ANTHROPIC_API_KEY in $SCRIPT_DIR/.env, $SCRIPT_DIR/api_keys.env, or $HOME/.env." >&2
    echo "Add it to one of those files and re-run ./install.sh" >&2
    exit 1
fi

read_nrp_model_from_config
if [ ! -f "$CLAUDE_DESKTOP_CONFIG" ] || [ -z "${NRP_MODEL:-}" ]; then
    write_nrp_model_to_config "qwen3"
    NRP_MODEL="qwen3"
fi

nrp_export_env "$NRP_MODEL" >/dev/null

ensure_shell_hook "$HOME/.bashrc"
[ -f "$HOME/.zshrc" ] && ensure_shell_hook "$HOME/.zshrc"

chmod 600 "$CLAUDE_DESKTOP_API_KEY_FILE" 2>/dev/null || true
chmod 600 "$CLAUDE_DESKTOP_CONFIG" 2>/dev/null || true

echo ""
echo "Install complete."
echo "- State dir: $CLAUDE_DESKTOP_STATE"
echo "- Model: $NRP_MODEL"
echo "- Open a new terminal, then run: claude --version"
echo "- To change model later, run: claude-select"
