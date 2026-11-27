# repo-guard-sandbox: runs a repository's own code under strace, with fake secrets only.
FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends git python3 python3-pip python3-venv strace procps ca-certificates \
 && rm -rf /var/lib/apt/lists/* && useradd -m -u 10001 dev
USER dev
WORKDIR /work
