#!/usr/bin/env bash
# Archive, export and upload one app's build to App Store Connect, on this Mac.
#
#   ./scripts/upload-build.sh <app>
#
# Xcode here has no signed-in account and the API key has no cloud-signing
# permission, so automatic export fails ("No Accounts", "Cloud signing
# permission error"). The export uses a manual App Store profile instead,
# made through the API from the Apple Distribution certificate whose private
# key is in this Mac's keychain. The profile is made once per app and reused.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:?usage: upload-build.sh <app>}"
cd "$ROOT"
ASC_SECRETS="${EST_ASC_SECRETS:-$HOME/.cartogram-secrets}"
[ -f "$ASC_SECRETS" ] && { set -a; source "$ASC_SECRETS"; set +a; }
export ASC_PRIVATE_KEY_PATH="${ASC_PRIVATE_KEY_PATH:-${ASC_KEY_PATH:-}}" ASC_BYPASS_KEYCHAIN="${ASC_BYPASS_KEYCHAIN:-1}"
TEAM_ID="${EST_TEAM_ID:?Set EST_TEAM_ID}"
j() { jq -r "$1" "appstore/$APP/app.json"; }
pj() { python3 -c "import json,sys; d=json.loads(sys.stdin.read(),strict=False); print(eval(sys.argv[1]))" "$1"; }

APP_ID="$(j .appId)"; BUNDLE_ID="$(j .bundleId)"; SCHEME="$(j .scheme)"; VERSION="$(j .version)"
BUILD="$(awk -v t="  $SCHEME:" '$0==t{i=1;next} i&&/^  [A-Za-z]/{i=0} i&&/CURRENT_PROJECT_VERSION:/{gsub(/[^0-9]/,"",$2);print $2;exit}' FS=':' project.yml)"
PROFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
NAME="$(j .displayName) App Store"

# The Apple Distribution certificate this keychain can sign with.
serial="$(security find-certificate -c "Apple Distribution: " -p | openssl x509 -noout -serial | cut -d= -f2)"
cert_id="$(asc certificates list --paginate --output json | pj "next(c['id'] for c in d['data'] if c['attributes']['serialNumber'].upper()=='$serial'.upper())")"
bundle_res="$(asc bundle-ids list --paginate --output json | pj "next(b['id'] for b in d['data'] if b['attributes']['identifier']=='$BUNDLE_ID')")"

profile_id="$(asc profiles list --paginate --output json | pj "next((p['id'] for p in d['data'] if p['attributes']['name']=='$NAME' and p['attributes']['profileState']=='ACTIVE'), '')")"
if [ -z "$profile_id" ]; then
  profile_id="$(asc profiles create --name "$NAME" --profile-type IOS_APP_STORE --bundle "$bundle_res" --certificate "$cert_id" --output json | pj "d['data']['id']")"
  echo "· profile \"$NAME\" created"
fi
tmp="$(mktemp -d)"
asc profiles download --id "$profile_id" --output "$tmp/p.mobileprovision" >/dev/null
uuid="$(security cms -D -i "$tmp/p.mobileprovision" | plutil -extract UUID raw -)"
mkdir -p "$PROFILES" && cp "$tmp/p.mobileprovision" "$PROFILES/$uuid.mobileprovision"

cat > "$tmp/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>teamID</key><string>$TEAM_ID</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Apple Distribution</string>
<key>provisioningProfiles</key><dict><key>$BUNDLE_ID</key><string>$uuid</string></dict>
<key>destination</key><string>export</string>
<key>uploadSymbols</key><true/>
</dict></plist>
PLIST

archive=".asc/artifacts/$SCHEME-IOS-$VERSION-$BUILD.xcarchive"
xcodegen generate >/dev/null
echo "· archiving $SCHEME $VERSION ($BUILD)"
build-lock "$SCHEME archive" xcodebuild archive -project EST.xcodeproj -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" DEVELOPMENT_TEAM="$TEAM_ID" -quiet
build-lock "$SCHEME export" xcodebuild -exportArchive -archivePath "$archive" -exportPath "$tmp/out" \
  -exportOptionsPlist "$tmp/export.plist" -quiet
asc publish testflight --app "$APP_ID" --ipa "$tmp/out/$SCHEME.ipa" --group Team --wait --timeout 60m --output json |
  pj "'· uploaded build %s: %s' % (d['buildNumber'], d['processingState'])"
rm -rf "$tmp"
