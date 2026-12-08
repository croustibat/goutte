#!/bin/bash
# Prépare dist/Goutte.dmg et dist/appcast.xml : compile, teste, signe et fait valider par Apple. Ne publie rien.
#
# 1. Dans App/Resources/Info.plist, augmenter CFBundleShortVersionString et CFBundleVersion (Sparkle ne compare que lui).
# 2. Écrire la section « ## X.Y.Z » de CHANGELOG.md, puis merger.
# 3. ./script/release.sh && ./script/publish.sh
#
# Il faut dans le trousseau le certificat « Developer ID Application » et le profil notarytool « sillage-notary ».
#   ./script/release.sh --essai   sans validation d'Apple, avec le premier certificat venu et une clé jetable
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "✗ $1" >&2; exit 1; }

PLIST=App/Resources/Info.plist
BUILD="$HOME/Library/Caches/Goutte/Build"
SPARKLE="$BUILD/SourcePackages/artifacts/sparkle/Sparkle/bin"
NOTARY=sillage-notary
KIND="Developer ID Application" ACCOUNT=goutte TIMESTAMP=--timestamp ESSAI=
[ "${1:-}" = --essai ] && KIND="" ACCOUNT=goutte-essai TIMESTAMP=--timestamp=none ESSAI=1

IDENTITY=$(security find-identity -v -p codesigning | grep "\"$KIND" | awk '{print $2; exit}')
[ -n "$IDENTITY" ] || fail "certificat « ${KIND} » absent du trousseau"
[ -n "$ESSAI" ] || xcrun notarytool history --keychain-profile "$NOTARY" >/dev/null || fail "profil notarytool « ${NOTARY} » inutilisable"
value() { /usr/libexec/PlistBuddy -c "Print :$1" "$2"; }
VERSION=$(value CFBundleShortVersionString $PLIST)
NOTES=$(awk -v v="$VERSION" '/^## /{found = ($2 == v); next} found' CHANGELOG.md)
[ -n "$NOTES" ] || fail "pas de section « ## ${VERSION} » dans CHANGELOG.md"

STAGING=$(mktemp -d)
cp $PLIST "$STAGING/Info.plist"
trap '[ -z "$ESSAI" ] || cp "$STAGING/Info.plist" $PLIST; rm -rf "$STAGING"' EXIT

# La clé qui signe les mises à jour vit dans le trousseau. Perdue, les apps installées refuseraient toute nouvelle version.
echo "▸ Clé des mises à jour"
xcodegen generate --quiet
xcodebuild -resolvePackageDependencies -project Goutte.xcodeproj -scheme Goutte -derivedDataPath "$BUILD" >/dev/null
KEY=$("$SPARKLE/generate_keys" --account $ACCOUNT -p 2>/dev/null) || {
    [ -n "$ESSAI" ] || [ -z "$(value SUPublicEDKey $PLIST)" ] || fail "clé « ${ACCOUNT} » absente de ce trousseau : l'importer avec generate_keys -f"
    "$SPARKLE/generate_keys" --account $ACCOUNT >/dev/null
    KEY=$("$SPARKLE/generate_keys" --account $ACCOUNT -p)
    echo "  nouvelle clé créée : la sauvegarder dans un gestionnaire de mots de passe"
}
if [ "$(value SUPublicEDKey $PLIST)" != "$KEY" ]; then
    [ -n "$ESSAI" ] || [ -z "$(value SUPublicEDKey $PLIST)" ] || fail "la clé du trousseau n'est pas celle d'Info.plist"
    plutil -replace SUPublicEDKey -string "$KEY" $PLIST
fi

echo "▸ Compilation et tests"
./script/build_and_run.sh --build-only
APP="$STAGING/dmg/Goutte.app"
mkdir "$STAGING/dmg" "$STAGING/updates"
ditto "$BUILD/Build/Products/Release/Goutte.app" "$APP"

echo "▸ Signature"
FRAMEWORK="$APP/Contents/Frameworks/Sparkle.framework"
rm -rf "$FRAMEWORK/XPCServices" "$FRAMEWORK/Versions/B/XPCServices" # seulement pour les apps en bac à sable
for part in "$FRAMEWORK/Versions/B/Autoupdate" "$FRAMEWORK/Versions/B/Updater.app" "$FRAMEWORK" "$APP"; do
    codesign --force --options runtime $TIMESTAMP --sign "$IDENTITY" "$part" 2>/dev/null || fail "signature refusée : $part"
done
codesign --verify --deep --strict "$APP"

echo "▸ Image disque"
mkdir -p dist
rm -f dist/Goutte.dmg dist/appcast.xml
ln -s /Applications "$STAGING/dmg/Applications"
hdiutil create -quiet -volname Goutte -srcfolder "$STAGING/dmg" -fs HFS+ -format UDZO dist/Goutte.dmg
codesign --force $TIMESTAMP --sign "$IDENTITY" dist/Goutte.dmg 2>/dev/null

if [ -z "$ESSAI" ]; then
    echo "▸ Validation par Apple (quelques minutes)"
    xcrun notarytool submit dist/Goutte.dmg --keychain-profile "$NOTARY" --wait | tee "$STAGING/notary.log"
    if ! grep -q "status: Accepted" "$STAGING/notary.log"; then
        xcrun notarytool log "$(awk '/ id:/{print $2; exit}' "$STAGING/notary.log")" --keychain-profile "$NOTARY" >&2
        fail "refusé par Apple"
    fi
    xcrun stapler staple -q dist/Goutte.dmg
    spctl --assess --type open --context context:primary-signature dist/Goutte.dmg || fail "macOS bloquerait l'image disque"
fi

echo "▸ Annonce de la version" # après l'agrafage, qui modifie l'image disque
cp dist/Goutte.dmg "$STAGING/updates/"
echo "$NOTES" > "$STAGING/updates/Goutte.md"
"$SPARKLE/generate_appcast" --account $ACCOUNT --embed-release-notes --maximum-deltas 0 \
    --download-url-prefix "https://github.com/croustibat/goutte/releases/download/v$VERSION/" \
    -o dist/appcast.xml "$STAGING/updates" >/dev/null
grep -q "sparkle:edSignature=" dist/appcast.xml || fail "appcast.xml n'est pas signé"
echo "✓ Goutte $VERSION est prête dans dist/"
