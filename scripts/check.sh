#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_dir"

git submodule status --recursive
./scripts/security-check.sh
cmp database/prisma/schema.prisma backend/prisma/schema.prisma
docker compose config >/dev/null

(cd database && node scripts/validate-snapshot.mjs --input snapshots/demo/published-spots.json)
(cd database && node --test tests/*.test.mjs)
(cd database && node scripts/check-schema-drift.mjs --backend ../backend/prisma/schema.prisma)

docker build --tag poker-daily-backend-check --file backend/Dockerfile.check backend
docker run --rm poker-daily-backend-check
docker build --tag poker-daily-frontend-check --file frontend/Dockerfile.check frontend

printf 'security, repository, schema, snapshot, backend, and frontend checks passed\n'
