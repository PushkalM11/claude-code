#!/bin/bash
# NRP-only model/key loader for local Claude Code.

_script_path="${BASH_SOURCE[0]:-$0}"
if [ -n "${ZSH_VERSION:-}" ]; then
    _script_path="${(%):-%N}"
fi
SCRIPT_DIR="$(cd "$(dirname "$_script_path")" && pwd)"
unset _script_path
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib-backend.sh"

_is_interactive() {
    [ -t 0 ] && [ -t 1 ]
}

_pick_nrp_model() {
    if ! _is_interactive; then
        read_nrp_model_from_config
        if [ -n "${NRP_MODEL:-}" ]; then
            return 0
        fi
        echo "[claude-desktop] Non-interactive shell: defaulting model to qwen3." >&2
        write_nrp_model_to_config "qwen3"
        return 0
    fi

    echo ""
    echo "╔══════════════════════════════════════╗"
    echo "║        NRP model for Claude Code     ║"
    echo "╚══════════════════════════════════════╝"
    echo ""

    line_count=0
    while IFS='|' read -r id rest; do
        [ -n "${id:-}" ] || continue
        line_count=$((line_count + 1))
        eval "model_${line_count}=\"\$id\""
        printf "  [%2d] %-16s %s\n" "$line_count" "$id" "$rest"
    done <<EOF
$(nrp_models_list)
EOF
    echo ""
    printf "Enter number (default: 2 = qwen3): "
    read -r mchoice || mchoice=""
    [ -z "$mchoice" ] && mchoice=2
    case "$mchoice" in
        ''|*[!0-9]*) mchoice=2 ;;
    esac
    if [ "$mchoice" -lt 1 ] || [ "$mchoice" -gt "$line_count" ]; then
        mchoice=2
    fi
    eval "picked=\${model_${mchoice}}"
    picked="${picked%% }"
    picked="${picked## }"
    i=1
    while [ "$i" -le "$line_count" ]; do
        eval "unset model_${i}"
        i=$((i + 1))
    done
    unset i line_count
    write_nrp_model_to_config "$picked"
}

claude-select() {
    if ! _is_interactive; then
        echo "[claude-desktop] Run claude-select from an interactive terminal." >&2
        return 1
    fi
    echo ""
    echo "Update API key from .env/api_keys.env before selecting model? [Y/n]"
    read -r refresh_choice || refresh_choice=""
    if [[ ! "$refresh_choice" =~ ^[Nn]$ ]]; then
        if sync_api_key_from_env; then
            echo "Updated NRP API key from env file."
        else
            echo "Could not refresh key from .env/api_keys.env. Keeping existing key."
        fi
    fi
    _pick_nrp_model || return 1
    read_nrp_model_from_config
    nrp_export_env "$NRP_MODEL" || return 1
    echo "✓ Claude Code → NRP model: $NRP_MODEL"
}

mkdir -p "$CLAUDE_DESKTOP_STATE"
chmod 700 "$CLAUDE_DESKTOP_STATE" 2>/dev/null || true

if [ ! -s "$CLAUDE_DESKTOP_API_KEY_FILE" ]; then
    if ! sync_api_key_from_env; then
        echo "[claude-desktop] Missing API key. Add ANTHROPIC_API_KEY to $SCRIPT_DIR/.env or $SCRIPT_DIR/api_keys.env and run ./install.sh" >&2
        return 0 2>/dev/null || exit 0
    fi
fi

read_nrp_model_from_config
if [ ! -f "$CLAUDE_DESKTOP_CONFIG" ] || [ -z "${NRP_MODEL:-}" ]; then
    _pick_nrp_model || { return 0 2>/dev/null || exit 0; }
    read_nrp_model_from_config
fi

# Keep shell init quiet (e.g., Powerlevel10k instant prompt).
# `claude-select` still prints explicit feedback when run manually.
nrp_export_env "$NRP_MODEL" >/dev/null 2>&1 || true
