# Claude Code Local Setup (NRP-only)

This folder provides a desktop-only Claude Code setup using NRP as the only backend.

## What this setup does
- Installs Claude Code CLI locally (no Docker/devcontainer).
- Loads `ANTHROPIC_API_KEY` from `.env` or `api_keys.env`.
- Exports NRP endpoint and model env vars for Claude Code.
- Lets you switch models with `claude-select`.

## Files
- `install.sh` - one-time installer and shell hook setup.
- `lib-backend.sh` - shared NRP model/env/key helpers.
- `model-select.sh` - sourced in shell; exports env + provides `claude-select`.
- `.env` or `api_keys.env` - should contain `ANTHROPIC_API_KEY`.

## API key format
Preferred:

```bash
ANTHROPIC_API_KEY="your_key_here"
```

Also accepted:

```bash
ANTHROPIC_API_KEY=your_key_here
```

## Install
From this directory:

```bash
chmod +x install.sh model-select.sh
./install.sh
```

Installer behavior:
- checks `node` and `npm`
- installs `@anthropic-ai/claude-code` globally if needed
- creates `~/.claude-desktop` with secure permissions
- reads API key from `.env`, `api_keys.env`, or `~/.env`
- writes default model (`qwen3-small`) if no model is configured
- adds a shell hook to `~/.bashrc` (and `~/.zshrc` if present)

## Daily usage
Open a new terminal and run:

```bash
claude --version
```

To change model and optionally refresh key from env:

```bash
claude-select
```

## Verification
After opening a fresh terminal:

```bash
echo "$ANTHROPIC_BASE_URL"
echo "$ANTHROPIC_DEFAULT_SONNET_MODEL"
test -s "$HOME/.claude-desktop/api_key" && echo "api key present"
stat -c "%a %n" "$HOME/.claude-desktop" "$HOME/.claude-desktop/config" "$HOME/.claude-desktop/api_key"
```

Expected:
- `ANTHROPIC_BASE_URL` is `https://ellm.nrp-nautilus.io/anthropic`
- model vars are set to your selected model
- permissions show `700` for dir and `600` for files
