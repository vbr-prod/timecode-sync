#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export VERSION=${1:?Indiquez le numéro de version, par exemple 0.5.2}
repo=$(scripts/github-repository.sh)
[[ -n "$repo" ]] || { echo "Reliez d’abord ce projet au futur dépôt GitHub public (origin)." >&2; exit 1; }
sdk=$(scripts/sparkle.sh)
account=fr.tcsync.mac
public_key=$("$sdk/bin/generate_keys" --account "$account" -p)
[[ "$public_key" == "$(cat Resources/update-public-key.txt)" ]] || { echo "Clé de signature de mise à jour incorrecte." >&2; exit 1; }
scripts/build.sh
Tests/package-smoke.sh
stage=$(mktemp -d "$PWD/build/release.XXXXXX")
trap 'rm -rf "$stage"' EXIT
zip="TC-Sync-$VERSION-macOS.zip"
cp "dist/$zip" "$stage/"
"$sdk/bin/generate_appcast" --account "$account" --maximum-deltas 0 --download-url-prefix "https://github.com/$repo/releases/download/v$VERSION/" "$stage"
mkdir -p "dist/v$VERSION"
cp "$stage/appcast.xml" "dist/$zip" "dist/$zip.sha256" "dist/v$VERSION/"
echo "Prêt dans dist/v$VERSION. Joignez les trois fichiers à la release GitHub v$VERSION et marquez-la comme dernière version stable."
