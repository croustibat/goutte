#!/bin/bash
# Publie sur GitHub ce que script/release.sh a préparé dans dist/. Les apps installées le proposent dans la journée.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "✗ $1" >&2; exit 1; }

value() { /usr/libexec/PlistBuddy -c "Print :$1" App/Resources/Info.plist; }
VERSION=$(value CFBundleShortVersionString)
git fetch -q --tags origin main
[ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] \
    || fail "publier depuis main, propre et à jour"
git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null && fail "v$VERSION est déjà publiée"
grep -q "<sparkle:version>$(value CFBundleVersion)</sparkle:version>" dist/appcast.xml \
    && grep -q "/v$VERSION/Goutte.dmg" dist/appcast.xml || fail "dist/ ne contient pas la version $VERSION : relancer script/release.sh"
xcrun stapler validate -q dist/Goutte.dmg || fail "dist/Goutte.dmg n'est pas validé par Apple"

git tag -a "v$VERSION" -m "Goutte $VERSION"
git push -q origin "v$VERSION"
awk -v v="$VERSION" '/^## /{found = ($2 == v); next} found' CHANGELOG.md \
    | gh release create "v$VERSION" dist/Goutte.dmg dist/appcast.xml --repo croustibat/goutte --verify-tag \
        --title "Goutte $VERSION" --notes-file -
