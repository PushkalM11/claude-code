# Claude Code – Containerized Dev Environment

A plug-and-play `.devcontainer` setup that runs [Claude Code](https://claude.ai/code) inside a Docker container. Choose either a self-hosted [Ollama](https://ollama.com) instance over an SSH tunnel, or the NRP **ellm** Anthropic-compatible API at `https://ellm.nrp-nautilus.io/anthropic` (see NRP’s Claude Code documentation for your site). Drop the `.devcontainer` folder into any project and VS Code handles the rest.

---

## Deployment Targets

| Target | Status |
|---|---|
| Remote server (SSH + VS Code) | ✅ Built |
| Local laptop | 🚧 Under development |
| Kubernetes cluster | 🚧 Under development |

This README covers the **remote server** setup.

---

## Architecture

```
Your Laptop
    │
    │  VS Code Remote SSH
    ▼
Server A  (your dev server, e.g. s42)
    │
    │  VS Code Dev Containers
    ▼
Docker Container
    │  ├── Claude Code installed
    │  ├── Optional: SSH tunnel → Server B (Ollama), or NRP HTTPS API
    │  └── /workspaces/<project> ← your project files (bind mount)
    ▼
Server B  (Ollama path only)
    └── ollama serving models on port 11434

NRP path: no tunnel; traffic goes to `https://ellm.nrp-nautilus.io/anthropic` using your NRP LLM token (stored under `~/.claude-devcontainer/` inside the container).
```

Your SSH key stays on your laptop only. VS Code forwards it through the chain automatically via SSH agent forwarding — no keys are stored on any server.

---

## Prerequisites

### On your laptop
- [VS Code](https://code.visualstudio.com/)
- VS Code extensions:
  - `ms-vscode-remote.remote-ssh` (Remote SSH)
  - `ms-vscode-remote.remote-containers` (Dev Containers)
- SSH key added to your agent (`ssh-add -l` should show your key)

### On your dev server (Server A)
- Docker or Podman installed and accessible by your user
- Your user able to run `docker ps` without sudo (add to `docker` group if needed)

### On the Ollama host (Server B) — only if you use the Ollama backend
- Ollama running and serving on port `11434`
- Your SSH key in `authorized_keys` so you can SSH in from Server A

### NRP backend — only if you use NRP instead of Ollama
- An NRP LLM token with access to the models you want (never commit it; paste it only in the first-terminal wizard, or rotate if it was ever exposed)

---

## Repository Structure

```
your-project/
├── .devcontainer/
│   ├── devcontainer.json    ← VS Code dev container config
│   ├── Dockerfile           ← container image definition
│   ├── lib-backend.sh       ← shared paths, NRP model list, env exports
│   ├── setup.sh             ← post-start: Ollama SSH tunnel + model list, or skip for NRP
│   └── model-select.sh      ← first terminal: backend wizard + model selection + env
└── ... your project files
```

---

## Setup Guide

### Step 1 – Clone this repo and copy `.devcontainer` into your project

```bash
# On your dev server
git clone <this-repo-url>
cp -r claude-code-setup/.devcontainer /path/to/your/project/
```

### Step 2 – Edit the configuration for your environment

You need to update two files with your specific server details.

#### `devcontainer.json` – optional backend hint for `postStartCommand`

`remoteEnv.CLAUDE_CODE_BACKEND` defaults to `"ollama"`. If you **only** use NRP and do not want the container to attempt an SSH tunnel on every start, set it to `"nrp"` and rebuild the container. Your first interactive terminal still runs the setup wizard (token + model) unless you already have `~/.claude-devcontainer/config` from a persisted volume.

#### `setup.sh` – update the SSH tunnel target (Ollama only)

Open `.devcontainer/setup.sh` and replace the SSH tunnel line with your details (this block is skipped when the effective backend is NRP):

```bash
# Replace these values:
#   <YOUR_OLLAMA_SERVER_IP>  → IP address of the server running ollama (e.g. 67.58.54.136)
#   <SSH_PORT>               → SSH port on that server (e.g. 42672)
#   <YOUR_USERNAME>          → your username on that server (e.g. pushkalm11)

ssh -fN -o StrictHostKeyChecking=no -p <SSH_PORT> \
    -L 11434:localhost:11434 <YOUR_USERNAME>@<YOUR_OLLAMA_SERVER_IP>
```

Example for the WCSNG lab:
```bash
ssh -fN -o StrictHostKeyChecking=no -p 42672 \
    -L 11434:localhost:11434 pushkalm11@67.58.54.136
```

> **Why IP address and not hostname?** The Docker container has its own DNS and does not inherit the host's `/etc/hosts` or SSH config. Use the raw IP address of the ollama server.

### Step 3 – Open the project in VS Code via Remote SSH

1. On your laptop, connect to your dev server: `Ctrl+Shift+P` → `Remote-SSH: Connect to Host`
2. Open your project folder on the server: `File → Open Folder`
3. VS Code detects `.devcontainer/` and shows a popup: **"Reopen in Container"** → click it
   - If you miss the popup: `Ctrl+Shift+P` → `Dev Containers: Reopen in Container`
4. VS Code builds the image (first time ~2–3 min), starts the container, and attaches

The bottom-left corner of VS Code will show `>< Dev Container: claude-code` when ready.

### Step 4 – Backend and model (first terminal)

The wizard runs **only when an interactive `bash` session starts** and sources `~/.bashrc` (the image appends `source /usr/local/bin/model-select.sh` there). **Attaching or reopening the dev container alone does not run it** — open **Terminal → New Terminal** (profile **bash**, not zsh unless you add your own hook). After attach, VS Code also prints a one-line reminder via `postAttachCommand`.

If your default shell is **zsh**, `~/.bashrc` is never read; run `bash` once, or change the integrated terminal default to bash for this workspace.

Non-interactive shells (no TTY) skip prompts so they cannot accidentally write a default config; in that case you will see a short message telling you to open a normal terminal or run `source /usr/local/bin/model-select.sh`.

1. **If `~/.claude-devcontainer/config` does not exist yet**, you get a short wizard:
   - Choose **Ollama** (local tunnel to port 11434) or **NRP** (HTTPS API).
   - For NRP, paste your LLM token once (input is hidden); it is stored in `~/.claude-devcontainer/api_key` with mode `600` inside the container.
2. **Ollama**: numbered list of models from `/tmp/ollama-models.txt` (filled by `setup.sh` when the tunnel works).
3. **NRP**: numbered list of NRP-hosted models (see `lib-backend.sh`); default option **1** is `qwen3-small`.

Subsequent terminals reload the same backend and model and print a one-line confirmation. To change the model (Ollama) or re-run the wizard / optionally switch backend, run:

```bash
claude-select
```

Answer `y` when asked about reconfiguring the backend if you want to move between Ollama and NRP or supply a new NRP token.

### Step 5 – Run Claude Code

```bash
claude
```

For **Ollama**, the `claude` command is aliased to `claude --model <your-tag>`. For **NRP**, Claude Code uses the Anthropic-compatible defaults (`ANTHROPIC_DEFAULT_OPUS_MODEL` / `SONNET` / `HAIKU` all set to the model you picked); no `--model` alias is required.

---

## How the SSH Agent Forwarding Works

No SSH keys are stored on any server. The chain works like this:

1. Your laptop's SSH agent holds your private key
2. VS Code's Remote SSH extension forwards the agent to your dev server
3. The Dev Containers extension forwards it again into the Docker container
4. The container's `setup.sh` uses the forwarded agent to open an SSH tunnel to the ollama server
5. Claude Code talks to `http://localhost:11434` inside the container, which is tunneled to ollama

You can verify the agent is working inside the container:
```bash
ssh-add -l
# Should show your key from your laptop
```

---

## Verification Checklist

Run these inside the container terminal after setup:

```bash
# 1. SSH agent is forwarded
ssh-add -l

# 2. Ollama tunnel is up
curl http://localhost:11434/api/tags

# 3. Claude Code is installed
claude --version

# 4. Env vars (after model-select has run in a terminal)
# Ollama:
echo "$ANTHROPIC_AUTH_TOKEN"   # ollama
echo "$ANTHROPIC_BASE_URL"     # http://localhost:11434

# NRP:
echo "$ANTHROPIC_BASE_URL"     # https://ellm.nrp-nautilus.io/anthropic
echo "$ANTHROPIC_DEFAULT_SONNET_MODEL"   # e.g. qwen3-small
```

---

## Troubleshooting

**SSH tunnel fails on container start**

The `postStartCommand` log will show the error. Common causes:
- Wrong IP or port in `setup.sh` → fix and rebuild (`Ctrl+Shift+P` → `Dev Containers: Rebuild Container`)
- SSH agent not forwarded → check `ssh-add -l` on your dev server before opening the container
- Ollama not running on the target server → `ssh <server>` and check `systemctl status ollama`

**`curl http://localhost:11434/api/tags` fails**

The tunnel is down. Start it manually to see the error:
```bash
ssh -v -p <SSH_PORT> <YOUR_USERNAME>@<OLLAMA_SERVER_IP> echo "hello"
```

**Model selector shows no models**

The tunnel was not ready when the model list was fetched. Run:
```bash
curl http://localhost:11434/api/tags   # check tunnel
claude-select                          # re-run model selector
```

**`Dev Containers: Reopen in Container` not available**

The Dev Containers extension is not installed on the remote. In your Remote SSH session, go to Extensions (`Ctrl+Shift+X`), search `Dev Containers`, and install it **on the remote** (not just locally).

**No backend / model prompts when I open a terminal**

Confirm the integrated terminal profile is **bash** and that `tail -3 ~/.bashrc` inside the container shows `source /usr/local/bin/model-select.sh`. Rebuild the dev container if you added that line recently but did not rebuild the image. If `~/.claude-devcontainer/config` already exists from an earlier session (or a persisted home volume), the wizard is skipped — remove that directory to reset, or run `claude-select` and answer `y` to reconfigure the backend.

**NRP: 401 / invalid token / model not found**

Confirm the token in `~/.claude-devcontainer/api_key` matches your current NRP LLM token. If the model id does not match what ellm expects, edit `NRP_MODEL` in `~/.claude-devcontainer/config` or pick another entry in `lib-backend.sh`, then open a new terminal or run `claude-select`.

---

## Rebuilding vs Restarting

| Scenario | Action |
|---|---|
| Changed `devcontainer.json` or `Dockerfile` | `Dev Containers: Rebuild Container` |
| Just reopening after closing VS Code | `Dev Containers: Reopen in Container` (no rebuild) |
| Container stopped unexpectedly | `Dev Containers: Reopen in Container` |

---

## Recommended models

### NRP (ellm)

NRP’s **main**-status models are the safest defaults. For everyday coding, **`qwen3-small`** (27B, 262k context, tools + reasoning) is an excellent balance of quality and latency. Use **`qwen3`** when you need maximum capability and can accept slower responses. Open-weights models on NRP do not expose Anthropic’s built-in web search tool; use MCP or custom commands instead (per NRP docs).

Exact API model ids can differ from the short names in the selector; if a model fails to route, check NRP’s vLLM ↔ Claude Code guide and adjust the ids in `lib-backend.sh`.

### Ollama (WCSNG s36)

| Model | Size | Good for |
|---|---|---|
| `qwen3-vl:8b` | 8B | Code + vision tasks |
| `qwen3:8b` | 8B | General coding |
| `llama3.2-vision:11b` | 11B | Vision + reasoning |
| `deepseek-r1:8b` | 8B | Complex reasoning |
| `gemma3:27b` | 27B | High quality, slower |

For coding tasks, models with at least 64k context work best with Claude Code's multi-file editing.

---

## Contributing / Extending

To add support for a new deployment target (local laptop, Kubernetes), create a new branch and add a corresponding section to this README along with any new config files. Keep the `.devcontainer` structure as the common base.