#!/usr/bin/env bash
# One App Store release, start to submission, for one app. Rerunnable: every
# step checks App Store Connect first and does only what is missing, so a
# failed run is fixed and run again, never finished by hand.
#
#   ./scripts/release.sh <app>            every step up to a ready version
#   ./scripts/release.sh <app> --submit   the same, then the review submission
#
# Steps (the factory store standard, "Release with asc"):
#   record     the app record exists (creating one is MZ's, in the web UI)
#   setup      name, subtitle, categories, price, age rating, Game Center,
#              leaderboards (scripts/appstore.sh <app> setup)
#   available  every territory except China mainland
#   purchase   the support purchase: price, localization, availability,
#              review screenshot (the "support" capture)
#   build      the CURRENT_PROJECT_VERSION build is in App Store Connect;
#              if not: archive, export with the App Store profile, upload
#   listing    metadata and the rendered panels on the version
#   review     copyright, App Review contact and notes
#   privacy    appstore/<app>/privacy.json applied and published (web session)
#   check      asc validate, nothing blocking
#   submit     with --submit: version, purchase, leaderboards in one review
#              submission; the version releases by hand after approval
#
# Needs: asc 5.x, jq, xcodegen, EST_TEAM_ID, EST_ASC_SECRETS (the API key and
# EST_REVIEW_EMAIL, EST_REVIEW_PHONE). The panels come from
# `appstore/render.sh <app>` (Playwright, on the mini). The privacy step needs
# `asc web auth login` once on this Mac.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:-}"
[ -n "$APP" ] && [ -f "$ROOT/appstore/$APP/app.json" ] || { sed -n '2,30p' "$0"; exit 1; }
SUBMIT="${2:-}"
cd "$ROOT"

ASC_SECRETS="${EST_ASC_SECRETS:-$HOME/.cartogram-secrets}"
[ -f "$ASC_SECRETS" ] && { set -a; source "$ASC_SECRETS"; set +a; }
export ASC_PRIVATE_KEY_PATH="${ASC_PRIVATE_KEY_PATH:-${ASC_KEY_PATH:-}}" ASC_BYPASS_KEYCHAIN="${ASC_BYPASS_KEYCHAIN:-1}"
TEAM_ID="${EST_TEAM_ID:?Set EST_TEAM_ID}"

j() { jq -r "$1" "appstore/$APP/app.json"; }
# asc output can carry raw newlines inside strings (review notes); read it
# with Python's lenient parser, never jq.
pj() { python3 -c "import json,sys; d=json.loads(sys.stdin.read(),strict=False); print(eval(sys.argv[1]))" "$1"; }
step() { printf '\n== %s\n' "$1"; }

APP_ID="$(j '.appId // empty')"
BUNDLE_ID="$(j .bundleId)"
SCHEME="$(j .scheme)"
VERSION="$(j .version)"
PRODUCT_ID="$(j '.supportProductId // empty')"
DISPLAY="$(j .displayName)"
BUILD="$(awk -v t="  $SCHEME:" '$0==t{i=1;next} i&&/^  [A-Za-z]/{i=0} i&&/CURRENT_PROJECT_VERSION:/{gsub(/[^0-9]/,"",$2);print $2;exit}' FS=':' project.yml)"

step "record"
[ -n "$APP_ID" ] || {
  echo "✗ No appId in appstore/$APP/app.json. MZ creates the record in App Store Connect"
  echo "  (Apps, +, New App: iOS, name $(j .storeName), bundle $BUNDLE_ID, SKU $(j .sku), full access),"
  echo "  then put its Apple ID in app.json and rerun."
  exit 1
}
echo "· $APP_ID ($BUNDLE_ID) $VERSION build $BUILD"

step "setup"
"$ROOT/scripts/appstore.sh" "$APP" setup "$APP_ID" | grep -v '^{' || true

step "available"
availability_counts() {
  asc pricing availability territory-availabilities --availability "$APP_ID" --paginate --output json |
    pj '"%d available, CHN %s" % (sum(1 for t in d["data"] if t["attributes"]["available"]), next((t["attributes"]["available"] for t in d["data"] if t["relationships"]["territory"]["data"]["id"]=="CHN"), None))'
}
before="$(availability_counts)"
case "$before" in
  "174 available, CHN False") echo "· $before" ;;
  *)
    asc pricing availability edit --app "$APP_ID" --all-territories --available true >/dev/null
    # China mainland needs a government ISBN for a game with an in-app purchase.
    asc pricing availability edit --app "$APP_ID" --territory CHN --available false >/dev/null
    echo "· $before → $(availability_counts)" ;;
esac

if [ -n "$PRODUCT_ID" ]; then
  step "purchase"
  iap_id="$(asc iap list --app "$APP_ID" --paginate --output json | pj "next((i['id'] for i in d['data'] if i['attributes']['productId']=='$PRODUCT_ID'), '')")"
  if [ -z "$iap_id" ]; then
    # Same price and words as every game's support purchase. The version
    # localization description is capped at 45 characters.
    iap_id="$(asc iap setup --app "$APP_ID" --type NON_CONSUMABLE --product-id "$PRODUCT_ID" \
      --reference-name "Support $DISPLAY" --locale en-US --display-name "Support $DISPLAY" \
      --description "$(j '.supportDescription // "A one-time gift. Unlocks no gameplay."')" --price 9.99 --base-territory USA \
      --output json | pj "d['steps'][0]['id']")"
    echo "· created $PRODUCT_ID ($iap_id)"
  else
    echo "· $PRODUCT_ID exists ($iap_id)"
  fi
  territories="$(asc pricing availability territory-availabilities --availability "$APP_ID" --paginate --output json |
    pj "','.join(t['relationships']['territory']['data']['id'] for t in d['data'] if t['attributes']['available'])")"
  asc iap pricing availability set --iap-id "$iap_id" --territories "$territories" --available-in-new-territories >/dev/null
  echo "· purchase sold where the app is"
  shot="appstore/$APP/raw/iphone69/light/support.png"
  [ -f "$shot" ] || { echo "✗ $shot is missing: run appstore/capture.sh $APP iphone69"; exit 1; }
  # Apple refuses a second review screenshot; that refusal means it is there.
  if out="$(asc iap review-screenshots create --iap-id "$iap_id" --file "$shot" 2>&1)"; then
    echo "· review screenshot uploaded"
  elif grep -qE "already exists|can not be modified" <<<"$out"; then
    echo "· review screenshot present"
  else
    echo "$out"; exit 1
  fi
fi

step "build"
build_id="$(asc builds list --app "$APP_ID" --paginate --output json | pj "next((b['id'] for b in d['data'] if b['attributes']['version']=='$BUILD' and b['attributes']['processingState']=='VALID'), '')")"
if [ -n "$build_id" ]; then
  echo "· build $BUILD is in App Store Connect ($build_id)"
else
  "$ROOT/scripts/upload-build.sh" "$APP"
  build_id="$(asc builds list --app "$APP_ID" --paginate --output json | pj "next((b['id'] for b in d['data'] if b['attributes']['version']=='$BUILD'), '')")"
fi

step "listing"
version_id="$(asc versions list --app "$APP_ID" --platform IOS --paginate --output json | pj "next((v['id'] for v in d['data'] if v['attributes']['appStoreState'] in ('PREPARE_FOR_SUBMISSION','DEVELOPER_REJECTED','REJECTED','METADATA_REJECTED')), '')")"
[ -n "$version_id" ] || { echo "✗ No editable App Store version. Create $VERSION: asc versions create --app $APP_ID --version $VERSION --platform IOS"; exit 1; }
# The web form names the first version "1.0"; the binary says MARKETING_VERSION.
asc versions update --version-id "$version_id" --version "$VERSION" >/dev/null
released="$(asc versions list --app "$APP_ID" --platform IOS --paginate --output json | pj "sum(1 for v in d['data'] if v['attributes']['appStoreState']=='READY_FOR_SALE')")"
if [ "$released" = "0" ]; then export INITIAL_RELEASE=1; fi
node appstore/metadata.mjs --app "$APP"
node appstore/validate.mjs --app "$APP"
asc release stage --app "$APP_ID" --version "$VERSION" --build-id "$build_id" \
  --metadata-dir "appstore/$APP/metadata" --confirm --output json >/dev/null 2>&1 || true
# A build with the Game Center entitlement needs Game Center on the version,
# or App Review refuses the version. Apple refuses a second one: that is fine.
if grep -q "com.apple.developer.game-center" "$SCHEME/$SCHEME.entitlements" 2>/dev/null; then
  asc game-center app-versions create --app-store-version-id "$version_id" --output json >/dev/null 2>&1 || true
  echo "· Game Center on for $VERSION"
fi
for device in $(node --input-type=module -e 'import { app } from "./appstore/app.mjs"; console.log(app(process.argv[1]).devices.join(" "))' "$APP"); do
  type="$(node --input-type=module -e 'import { device } from "./appstore/devices.mjs"; console.log(device(process.argv[1]).ascDeviceType)' "$device")"
  asc screenshots upload --app "$APP_ID" --version "$VERSION" --path "appstore/$APP/screenshots/$device" \
    --device-type "$type" --platform IOS --replace --confirm --output json >/dev/null
  echo "· $device panels uploaded"
done

step "review"
asc versions update --version-id "$version_id" --copyright "$(date +%Y) Michell Zappa" >/dev/null
"$ROOT/scripts/appstore.sh" "$APP" review-details "$APP_ID" >/dev/null
echo "· copyright, contact and notes set"

step "privacy"
if [ -f "appstore/$APP/privacy.json" ]; then
  if asc web privacy apply --app "$APP_ID" --file "appstore/$APP/privacy.json" --output json >/dev/null &&
     asc web privacy publish --app "$APP_ID" --confirm --output json >/dev/null; then
    echo "· App Privacy applied and published"
  else
    echo "✗ App Privacy needs a web session. MZ runs once: asc web auth login --apple-id mz@centaur-labs.io"
    exit 1
  fi
else
  echo "✗ appstore/$APP/privacy.json is missing (copy another game's: every game sends the same telemetry)"
  exit 1
fi

step "check"
asc validate --app "$APP_ID" --version "$VERSION" --platform IOS --output table
blocking="$(asc validate --app "$APP_ID" --version "$VERSION" --platform IOS --output json | pj "d['summary']['blocking']")"
[ "$blocking" = "0" ] || { echo "✗ $blocking blocking issue(s) above"; exit 1; }
echo "· ready to submit"

[ "$SUBMIT" = "--submit" ] || { echo; echo "Ready. Submit with: $0 $APP --submit"; exit 0; }

step "submit"
open_sub="$(asc review submissions-list --app "$APP_ID" --paginate --output json | pj "next((s['id'] for s in d['data'] if s['attributes']['state']=='READY_FOR_REVIEW'), '')")"
sub="${open_sub:-$(asc review submissions-create --app "$APP_ID" --platform IOS --output json | pj "d['data']['id']")}"
add() { asc review items-add --submission "$sub" --item-type "$1" --item-id "$2" --if-exists skip >/dev/null && echo "· $1 $2"; }
add appStoreVersions "$version_id"
if [ -n "$PRODUCT_ID" ]; then
  iap_version="$(asc iap versions list --iap-id "$iap_id" --paginate --output json | pj "next((v['id'] for v in d['data'] if v['attributes']['state'] in ('PREPARE_FOR_SUBMISSION','READY_TO_SUBMIT','DEVELOPER_ACTION_NEEDED','REJECTED')), '')")"
  [ -z "$iap_version" ] || add inAppPurchaseVersions "$iap_version"
fi
# A new leaderboard goes live only inside a review submission.
for lb in $(asc game-center leaderboards list --app "$APP_ID" --paginate --output json | pj "' '.join(l['id'] for l in d['data'])"); do
  lv="$(asc game-center leaderboards v2 versions list --leaderboard-id "$lb" --paginate --output json | pj "next((v['id'] for v in d['data'] if v['attributes']['state']=='PREPARE_FOR_SUBMISSION'), '')")"
  [ -z "$lv" ] || add gameCenterLeaderboardVersions "$lv"
done
# MZ releases by hand after approval.
asc versions update --version-id "$version_id" --release-type MANUAL >/dev/null 2>&1 || true
asc review submissions-submit --id "$sub" --confirm >/dev/null
echo "✓ submitted ($sub). After approval, MZ releases $VERSION in App Store Connect."
