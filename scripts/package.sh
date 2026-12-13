#!/usr/bin/env bash
# Build the CurseForge upload: .release/QuickFoodBar-<version>.zip with one top folder, QuickFoodBar/,
# and the TOC's @project-version@ replaced by the version. Only QuickFoodBar/ goes in the zip.
# Usage: scripts/package.sh            # version from git: the tag (v1.0.0 -> 1.0.0), else the commit
#        scripts/package.sh 1.0.0      # this version
set -euo pipefail
cd "$(dirname "$0")/.."

ADDON=QuickFoodBar
version="${1:-$(git describe --tags --always --dirty)}"
version="${version#v}"
if [[ "$version" == *dirty* ]]; then
	echo "package: the working tree has uncommitted changes; commit first or pass a version." >&2
	exit 1
fi

scripts/test.sh

out="$PWD/.release"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$out"
# Only committed files, so editor leftovers never ship.
git archive HEAD "$ADDON" | tar -x -C "$stage"
sed -i "s/@project-version@/$version/g" "$stage/$ADDON/$ADDON.toc"
if grep -rq "@project-version@" "$stage/$ADDON"; then
	echo "package: @project-version@ is still in the package." >&2
	exit 1
fi

zip_path="$out/$ADDON-$version.zip"
rm -f "$zip_path"
(cd "$stage" && zip -qr "$zip_path" "$ADDON")
echo "packaged $zip_path"
unzip -l "$zip_path" | tail -n 1
