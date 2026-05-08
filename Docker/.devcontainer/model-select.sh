#!/bin/bash
SELECTED_FILE="/tmp/claude-model-selected"
MODEL_FILE="/tmp/ollama-models.txt"

if [ -f /usr/local/bin/lib-backend.sh ]; then
    # shellcheck source=/dev/null
    . /usr/local/bin/lib-backend.sh
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
    # shellcheck source=/dev/null
    . "$SCRIPT_DIR/lib-backend.sh"
fi

mkdir -p "$CLAUDE_DEVCONTAINER_STATE"
chmod 700 "$CLAUDE_DEVCONTAINER_STATE" 2>/dev/null || true

read_backend_from_config

# Prompts require a real terminal; VS Code tasks / some attach shells are not TTYs.
_claude_dc_interactive() {
    [ -t 0 ] && [ -t 1 ]
}

claude-select() {
    rm -f "$SELECTED_FILE"
    printf "Reconfigure backend (Ollama vs NRP) too? [y/N]: "
    read -r full
    if [[ "$full" =~ ^[Yy]$ ]]; then
        rm -f "$CLAUDE_DEVCONTAINER_CONFIG" "$CLAUDE_DEVCONTAINER_API_KEY_FILE"
    fi
    if [ -f /usr/local/bin/model-select.sh ]; then
        # shellcheck source=/dev/null
        . /usr/local/bin/model-select.sh
    else
        SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
        # shellcheck source=/dev/null
        . "$SCRIPT_DIR/model-select.sh"
    fi
}

configure_wizard() {
    if ! _claude_dc_interactive; then
        echo "" >&2
        echo "[claude-devcontainer] This shell has no interactive TTY; skipping the setup wizard." >&2
        echo "  Open: Terminal → New Terminal (profile: bash), or run:" >&2
        echo "    source /usr/local/bin/model-select.sh" >&2
        echo "" >&2
        return 1
    fi
    echo ""
    echo "╔══════════════════════════════════════════════════════╗"
    echo "║  Claude Code dev container — choose backend          ║"
    echo "╚══════════════════════════════════════════════════════╝"
    echo ""
    echo "  [1] Ollama — SSH tunnel to self-hosted Ollama (localhost:11434)"
    echo "  [2] NRP   — Anthropic-compatible API at ellm.nrp-nautilus.io"
    echo ""
    local def_be=1
    [ "${CLAUDE_CODE_BACKEND:-}" = "nrp" ] && def_be=2
    [ "${CLAUDE_CODE_BACKEND:-}" = "ollama" ] && def_be=1
    printf "Enter number (default: %s): " "$def_be"
    if ! read -r be_choice; then
        echo "" >&2
        echo "[claude-devcontainer] Could not read your choice (stdin closed). Open a normal integrated terminal and try again." >&2
        return 1
    fi
    [ -z "$be_choice" ] && be_choice="$def_be"
    case "$be_choice" in
        2) BACKEND="nrp" ;;
        *) BACKEND="ollama" ;;
    esac

    if [ "$BACKEND" = "nrp" ]; then
        echo ""
        echo "Paste your NRP LLM token (input hidden):"
        if ! read -rs token; then
            echo "" >&2
            echo "[claude-devcontainer] Could not read API token. Try again in an interactive terminal." >&2
            return 1
        fi
        echo ""
        if [ -z "${token// }" ]; then
            echo "No token entered; using Ollama for this session."
            BACKEND="ollama"
        else
            umask 077
            printf '%s' "$token" > "$CLAUDE_DEVCONTAINER_API_KEY_FILE"
            chmod 600 "$CLAUDE_DEVCONTAINER_API_KEY_FILE"
        fi
    fi

    {
        echo "BACKEND=$BACKEND"
    } > "$CLAUDE_DEVCONTAINER_CONFIG"
    chmod 600 "$CLAUDE_DEVCONTAINER_CONFIG" 2>/dev/null || true

    rm -f "$SELECTED_FILE"
}

if [ ! -f "$CLAUDE_DEVCONTAINER_CONFIG" ]; then
    if ! configure_wizard; then
        return 0
    fi
    read_backend_from_config
fi

apply_nrp_model_menu() {
    if ! _claude_dc_interactive; then
        echo "[claude-devcontainer] Need an interactive terminal to pick an NRP model. Run: source /usr/local/bin/model-select.sh" >&2
        return 1
    fi
    echo ""
    echo "╔══════════════════════════════════════╗"
    echo "║     NRP model for Claude Code        ║"
    echo "╚══════════════════════════════════════╝"
    echo ""

    mapfile -t LINES < <(nrp_models_list)
    for i in "${!LINES[@]}"; do
        IFS='|' read -r id rest <<< "${LINES[$i]}"
        printf "  [%2d] %-16s %s\n" "$((i + 1))" "$id" "$rest"
    done
    echo ""
    printf "Enter number (default: 1 = qwen3-small): "
    if ! read -r mchoice; then
        echo "[claude-devcontainer] Could not read model choice." >&2
        return 1
    fi
    [ -z "$mchoice" ] && mchoice=1
    if ! [[ "$mchoice" =~ ^[0-9]+$ ]] || [ "$mchoice" -lt 1 ] || [ "$mchoice" -gt "${#LINES[@]}" ]; then
        mchoice=1
    fi
    IFS='|' read -r picked _ <<< "${LINES[$((mchoice - 1))]}"
    picked="${picked// /}"

    if grep -q '^NRP_MODEL=' "$CLAUDE_DEVCONTAINER_CONFIG" 2>/dev/null; then
        sed -i "s/^NRP_MODEL=.*/NRP_MODEL=$picked/" "$CLAUDE_DEVCONTAINER_CONFIG"
    else
        echo "NRP_MODEL=$picked" >> "$CLAUDE_DEVCONTAINER_CONFIG"
    fi
    read_backend_from_config
}

# --- NRP path ---
if [ "$BACKEND" = "nrp" ]; then
    if [ ! -f "$CLAUDE_DEVCONTAINER_API_KEY_FILE" ] || [ ! -s "$CLAUDE_DEVCONTAINER_API_KEY_FILE" ]; then
        echo "NRP selected but API key file missing. Starting wizard again."
        rm -f "$CLAUDE_DEVCONTAINER_CONFIG"
        if ! configure_wizard; then
            return 0
        fi
        read_backend_from_config
    fi

    if [ "$BACKEND" != "nrp" ]; then
        ollama_export_env
    elif [ -z "${NRP_MODEL:-}" ]; then
        if ! apply_nrp_model_menu; then
            return 0
        fi
    fi

    if [ "$BACKEND" = "nrp" ]; then
        NRP_MODEL=$(grep -m1 '^NRP_MODEL=' "$CLAUDE_DEVCONTAINER_CONFIG" 2>/dev/null | cut -d= -f2- || true)
        NRP_MODEL="${NRP_MODEL//$'\r'/}"
        NRP_MODEL="${NRP_MODEL#"${NRP_MODEL%%[![:space:]]*}"}"
        NRP_MODEL="${NRP_MODEL%"${NRP_MODEL##*[![:space:]]}"}"
        [ -z "$NRP_MODEL" ] && NRP_MODEL="qwen3-small"
        echo "$NRP_MODEL" > "$SELECTED_FILE"
        nrp_export_env "$NRP_MODEL" || return 1
        unalias claude 2>/dev/null || true
        echo "✓ Claude Code → NRP · opus/sonnet/haiku → $NRP_MODEL  (type 'claude-select' to change)"
        return 0
    fi
fi

# --- Ollama path ---
ollama_export_env

if [ -f "$SELECTED_FILE" ] && [ -s "$MODEL_FILE" ]; then
    CLAUDE_MODEL=$(cat "$SELECTED_FILE")
    if grep -qxF "$CLAUDE_MODEL" "$MODEL_FILE" 2>/dev/null; then
        export CLAUDE_MODEL
        alias claude="claude --model $CLAUDE_MODEL"
        echo "✓ Claude model: $CLAUDE_MODEL  (type 'claude-select' to change)"
        return 0
    fi
fi

if [ ! -f "$MODEL_FILE" ] || [ ! -s "$MODEL_FILE" ]; then
    echo "⚠️  No Ollama models list. Is the tunnel up? Run: curl http://localhost:11434/api/tags"
    echo "    Or switch backend: claude-select → answer y to reconfigure backend"
    return 1
fi

echo ""
echo "╔══════════════════════════════════════╗"
echo "║     Select model for Claude Code     ║"
echo "╚══════════════════════════════════════╝"
echo ""

mapfile -t MODELS < "$MODEL_FILE"

for i in "${!MODELS[@]}"; do
    printf "  [%2d] %s\n" "$((i + 1))" "${MODELS[$i]}"
done

echo ""
printf "Enter number (default: 1): "
if ! read -r choice; then
    echo "[claude-devcontainer] Could not read model choice. Open an interactive bash terminal." >&2
    return 1
fi

if [ -z "$choice" ]; then
    choice=1
fi

if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "${#MODELS[@]}" ]; then
    echo "Invalid choice, defaulting to: ${MODELS[0]}"
    choice=1
fi

CLAUDE_MODEL="${MODELS[$((choice - 1))]}"
export CLAUDE_MODEL

echo "$CLAUDE_MODEL" > "$SELECTED_FILE"

echo ""
echo "✓ Model set to: $CLAUDE_MODEL"
echo "  Just type: claude"
echo ""

alias claude="claude --model $CLAUDE_MODEL"
