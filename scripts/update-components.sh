#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_dir"

for component in frontend backend database; do
  git -C "$component" fetch origin main
  git -C "$component" checkout --detach origin/main
done

git status --short
printf 'Review, test, then commit the three updated submodule pointers.\n'
