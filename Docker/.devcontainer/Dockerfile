FROM node:20

# System dependencies
RUN apt-get update && apt-get install -y \
    git \
    curl \
    python3 \
    python3-pip \
    openssh-client \
    && rm -rf /var/lib/apt/lists/*

# Install Claude Code globally
RUN npm install -g @anthropic-ai/claude-code

# Copy devcontainer scripts
COPY lib-backend.sh /usr/local/bin/lib-backend.sh
COPY setup.sh /usr/local/bin/setup.sh
COPY model-select.sh /usr/local/bin/model-select.sh
RUN chmod +x /usr/local/bin/lib-backend.sh /usr/local/bin/setup.sh /usr/local/bin/model-select.sh

# Hook model selector into every new terminal (claude-select is defined inside model-select.sh)
RUN echo 'source /usr/local/bin/model-select.sh' >> /home/node/.bashrc

# Set working directory (VS Code will mount the project here)
WORKDIR /workspaces

# Default user (non-root, comes with node:20 image)
USER node