#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# In image, scripts live in /usr/local/bin; devcontainer build copies from .devcontainer/
if [ -f /usr/local/bin/lib-backend.sh ]; then
    # shellcheck source=/dev/null
    . /usr/local/bin/lib-backend.sh
else
    # shellcheck source=/dev/null
    . "$SCRIPT_DIR/lib-backend.sh"
fi

mkdir -p "$CLAUDE_DEVCONTAINER_STATE"
chmod 700 "$CLAUDE_DEVCONTAINER_STATE" 2>/dev/null || true

read_backend_from_config

if [ "$BACKEND" = "nrp" ]; then
    echo "Claude Code backend: NRP (ellm.nrp-nautilus.io). SSH tunnel to Ollama skipped."
    exit 0
fi

# Ollama: SSH tunnel to s36 (edit host/port/user for your lab)
ssh -fN -o StrictHostKeyChecking=no -p 42672 -L 11434:localhost:11434 pushkalm11@67.58.54.136

sleep 2

curl -s http://localhost:11434/api/tags \
    | python3 -c "
import json, sys
data = json.load(sys.stdin)
models = [m['name'] for m in data['models']]
for m in models:
    print(m)
" > /tmp/ollama-models.txt 2>/dev/null || true

if [ -s /tmp/ollama-models.txt ]; then
    echo "Ollama tunnel ready. $(wc -l < /tmp/ollama-models.txt) models available."
else
    echo "⚠️  Ollama tunnel started but model list empty. Check tunnel: curl http://localhost:11434/api/tags"
fi
