#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_dir"

fail() {
  printf 'security check failed: %s\n' "$1" >&2
  exit 1
}

if ! git check-ignore -q .env; then
  fail '.env is not ignored by the aggregate repository'
fi

if ! git -C database check-ignore -q snapshots/private/production.json; then
  fail 'database/snapshots/private is not ignored by the database repository'
fi

for repository in . frontend backend database; do
  tracked_env=$(git -C "$repository" ls-files | grep -E '(^|/)\.env($|\.)' | grep -vE '(^|/)\.env\.example$' || true)
  if [ -n "$tracked_env" ]; then
    printf '%s\n' "$tracked_env" >&2
    fail "$repository tracks a real environment file"
  fi
done

private_snapshots=$(git -C database ls-files 'snapshots/private/*' | grep -v '^snapshots/private/.gitkeep$' || true)
if [ -n "$private_snapshots" ]; then
  printf '%s\n' "$private_snapshots" >&2
  fail 'the public database repository tracks a private snapshot'
fi

unexpected_snapshots=$(git -C database ls-files 'snapshots/*.json' 'snapshots/**/*.json' | grep -v '^snapshots/demo/published-spots.json$' || true)
if [ -n "$unexpected_snapshots" ]; then
  printf '%s\n' "$unexpected_snapshots" >&2
  fail 'the public database repository tracks a non-demo JSON snapshot'
fi

for forbidden_path in Solver SolverOutputs TexasSolver-v0.2.0-MacOs console_solver output_result.json solver.log; do
  if git ls-files | grep -E "(^|/)${forbidden_path}($|/)" >/dev/null 2>&1; then
    fail "aggregate repository tracks forbidden solver content: $forbidden_path"
  fi
done

credential_pattern='-----BEGIN (RSA |OPENSSH |EC |DSA )?PRIVATE KEY-----|github_pat_[A-Za-z0-9_]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|sk-(proj-|svcacct-)?[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|npm_[A-Za-z0-9]{30,}|//[^/@[:space:]]+:[^/@[:space:]]+@github\.com|/Users/[A-Za-z0-9._-]+|Anviths-MacBook'

for repository in . frontend backend database; do
  matches=$(git -C "$repository" grep -nEI "$credential_pattern" -- . \
    ':!pnpm-lock.yaml' ':!package-lock.json' 2>/dev/null || true)
  if [ -n "$matches" ]; then
    printf '%s\n' "$matches" >&2
    fail "$repository contains a credential, private-key, or machine-path signature"
  fi
done

if grep -qE '"(Account|AdminAudit|Attempt|GuestIdentity|GuestSession)"[[:space:]]*:' \
  database/snapshots/demo/published-spots.json; then
  fail 'the public demo snapshot contains visitor, attempt, account, or audit data'
fi

for repository in frontend backend database; do
  remote=$(git -C "$repository" remote get-url origin)
  case "$remote" in
    https://github.com/*) ;;
    *) fail "$repository origin is not a credential-free GitHub HTTPS URL" ;;
  esac
done

printf 'security checks passed: no tracked secrets, private snapshots, visitor data, or solver artifacts\n'
