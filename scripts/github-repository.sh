#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=${GITHUB_REPOSITORY:-}
if [[ -z "$repo" ]]; then
    remote=$(git remote get-url origin 2>/dev/null || true)
    case "$remote" in
        https://github.com/*) repo=${remote#https://github.com/} ;;
        git@github.com:*) repo=${remote#git@github.com:} ;;
        ssh://git@github.com/*) repo=${remote#ssh://git@github.com/} ;;
        '') exit 0 ;;
        *) echo "Le dépôt origin doit être sur GitHub." >&2; exit 1 ;;
    esac
    repo=${repo%/}
    repo=${repo%.git}
fi
[[ "$repo" =~ ^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$ ]] || { echo "Dépôt GitHub invalide." >&2; exit 1; }
echo "$repo"
