#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_dir"

git submodule update --init --recursive
node scripts/init-env.mjs
docker compose up -d --build
docker compose ps

printf '\nPoker Daily: http://localhost:%s\n' "$(sed -n 's/^FRONTEND_PORT=//p' .env)"
