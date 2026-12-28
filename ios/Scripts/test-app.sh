#!/bin/bash
# Taps through the app on an iPhone 15 and an iPhone 13 mini. Needs a Mac with Xcode 27.
# To use only one of them, name it: ios/Scripts/test-app.sh "iPhone 15"
# Uses its own two simulators, so the ones you play in keep their progress.
set -euo pipefail
cd "$(dirname "$0")/../.."

# A Mac that has had Apple's command line tools may not be set to use Xcode in Terminal.
if [[ "$(xcode-select -p 2> /dev/null)" != *.app/* && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

# A new iPhone simulator starts hundreds of services at once, which keeps GitHub's Macs too busy to
# run the tests for minutes. Sprout needs none of these, so they are turned off before the first
# start. The simulator reads the list from this file, which Apple does not document: if it ever stops
# working, the tests only get slower.
unused_services=(
  PosterBoard chronod apsd diagnosticd mobileassetd MobileAsset.ManifestStorageService assetsubscriptiond
  assistantd assistant_service assistant_cdmd siriactionsd siriknowledged siriinferenced
  sirittsd corespeechd siri.context.service searchd spotlightknowledged
  spotlightknowledged.updater corespotlightservice suggestd parsecd parsec-fbf
  proactiveeventtrackerd intelligenceplatformd intelligencecontextd intelligenceflowd
  intelligencetasksd knowledgeconstructiond generativeexperiencesd modelcatalogd modelmanagerd
  mlhostd mlruntimed triald geoanalyticsd imageplaygroundd photoanalysisd mediaanalysisd
  mediaanalysisd.service assetsd assetsd.nebulad cloudphotod photosface mediastream.mstreamd
  healthd healthappd healthrecordsd healtheventsd healthcontentd finhealthd fitcore
  fitcore.session fitnesscoachingd fitnessintelligenced activityawardsd activitysharingd sleepd
  amsengagementd amsondevicestoraged amsaccountsd appstored appstorecomponentsd itunesstored
  itunescloudd storekitd managedappdistributiond jetpackassetd musicd merchantd financed passd
  email.maild icloudmailagent remindd calaccessd exchangesyncd newsd weatherd tipsd gamed homed
  homeeventsd bookdatastored voicebankingd translationd nanoregistryd nanoregistrylaunchd
  nanotimekitcompaniond nanobackupd companiond rapportd sharingd
  telephonyutilities.callservicesd callintelligenced cloudd bird biomesyncd syncdefaultsd
  ScreenTimeAgent familycircled followupd findmy.findmylocated
)
turn_off_unused_services() {
  local folder="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$1"
  mkdir -p "$folder"
  {
    echo '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'
    printf '<key>com.apple.%s</key><true/>\n' "${unused_services[@]}"
    echo '</dict></plist>'
  } > "$folder/disabled.plist"
}

if [[ $# -eq 0 ]]; then set -- "iPhone 15" "iPhone 13 mini"; fi
destinations=()
for phone in "$@"; do
  name="Sprout tests $phone"
  if ! xcrun simctl list devices available | grep -qF "$name ("; then
    turn_off_unused_services "$(xcrun simctl create "$name" "$phone")"
  fi
  destinations+=(-destination "platform=iOS Simulator,name=$name")
done

result=ios/build/app-tests.xcresult
rm -rf "$result"
# After a failure, Xcode would spend minutes collecting logs of the whole simulator.
if ! xcodebuild test -quiet -project ios/Sprout.xcodeproj -scheme Sprout \
  -collect-test-diagnostics never "${destinations[@]}" -resultBundlePath "$result"; then
  # Without this, the output names the test that failed but not what went wrong.
  xcrun xcresulttool get test-results summary --path "$result" |
    jq -r '.testFailures[]? | "\(.testName): \(.failureText)"' || true
  exit 1
fi
echo "The app tests passed on: $(printf '%s, ' "$@" | sed 's/, $//'). Screenshots: $result"
