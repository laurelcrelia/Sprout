#!/bin/bash
# Taps through the app on an iPhone 15 and an iPhone 13 mini. Needs a Mac with Xcode 27.
# Uses its own two simulators, so the ones you play in keep their progress.
set -euo pipefail
cd "$(dirname "$0")/../.."

# A Mac that has had Apple's command line tools may not be set to use Xcode in Terminal.
if [[ "$(xcode-select -p 2> /dev/null)" != *.app/* && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

destinations=()
for phone in "iPhone 15" "iPhone 13 mini"; do
  name="Sprout tests $phone"
  if ! xcrun simctl list devices available | grep -qF "$name ("; then
    xcrun simctl create "$name" "$phone" > /dev/null
  fi
  destinations+=(-destination "platform=iOS Simulator,name=$name")
done

result=ios/build/app-tests.xcresult
rm -rf "$result"
xcodebuild test -quiet -project ios/Sprout.xcodeproj -scheme Sprout \
  "${destinations[@]}" -resultBundlePath "$result"
echo "The app tests passed on both iPhones. Screenshots: $result"
