# Claude Code setup (NRP & Ollama)

Personal tooling to run **[Claude Code](https://claude.ai/code)** with either:

- **NRP** — Anthropic-compatible **ellm** API at `https://ellm.nrp-nautilus.io/anthropic`
- **Ollama** — models served locally or reached over an SSH tunnel from a dev container

This repository has two installs; pick the one that matches how you work.

---

## Repository layout

| Path | Purpose |
|------|---------|
| [`Local/`](Local/) | **Native install** — CLI on your machine (**Linux** and **macOS**), NRP-only, shell hooks and `claude-select` |
| [`Docker/.devcontainer/`](Docker/.devcontainer/) | **VS Code Dev Container** — Claude Code inside Docker with Ollama (tunnel) or NRP wizard |

Detailed steps, troubleshooting, and verification commands live in:

- [`Local/README.md`](Local/README.md)
- [`Docker/README.md`](Docker/README.md)

---

## Quick start

### Option A — Local (desktop, NRP only)

The Local scripts work on **Linux** and **macOS** (requires `bash`, `node`, and `npm`; hooks are installed into `~/.bashrc` and `~/.zshrc` when present).

From [`Local/`](Local/):

```bash
cd Local
chmod +x install.sh model-select.sh
# Put ANTHROPIC_API_KEY in .env or api_keys.env (never commit real keys)
./install.sh
```

Open a **new** terminal, then run `claude` / `claude-select` as described in the Local README.

### Option B — Dev container (remote server + VS Code)

Copy `Docker/.devcontainer/` into **your application project’s root** as `.devcontainer/`, edit `setup.sh` for your Ollama SSH tunnel if needed, then **Remote SSH → Open Folder → Reopen in Container**.

See [`Docker/README.md`](Docker/README.md) for architecture, prerequisites, backend wizard (`Ollama` vs `NRP`), and troubleshooting.

---

## Before you push to GitHub

- **Do not commit API keys or tokens.** Use `.env`, `api_keys.env`, or NRP prompts only on your machines; keep them out of git.
- Confirm `git status` shows no secret files before `git push`. Add a `.gitignore` entry for `.env`, `**/api_keys.env`, and similar if you store keys next to these scripts.

---

## License

Add a `LICENSE` file if you want this repo to be clearly reusable by others.
