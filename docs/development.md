# Run and test Sprout

[Back to the README](../README.md)

- [Try the app on your Mac](#try-the-app-on-your-mac)
- [Test the app by itself](#test-the-app-by-itself)
- [Test the rules and the server](#test-the-rules-and-the-server)
- [Run the server on your Mac](#run-the-server-on-your-mac)

## Try the app on your Mac

You need Xcode 27, from the App Store. Open `ios/Sprout.xcodeproj`, pick an iPhone simulator at the top, and press the play button. The app gets its questions from the online server.

## Test the app by itself

These tests tap through a daily round and practice on an iPhone 15 and an iPhone 13 mini. They use example questions, so your own progress and the server are left alone.

- **On your Mac:** press Command-U in Xcode for the simulator you have picked, or run this in Terminal, from the main folder of the repository, for both iPhones:

  ```
  ios/Scripts/test-app.sh
  ```

  The screenshots are in `ios/build/app-tests.xcresult`, which opens in Xcode.

- **On GitHub:** nothing to do. Every pull request that changes the app is tested, and a comment on it shows the screenshots. New commits update that comment. You can merge without waiting for it. To skip it for a small change, add the `skip-app-test` label to the pull request. That also stops a run that has already started, and removing the label starts a new one.

## Test the rules and the server

These are quick, don't need an iPhone simulator, and run on GitHub for every pull request.

- **Quiz rules, content and progress:** from the main folder, run `swift test --package-path ios/SproutKit`.
- **Server:** in the `server` folder, run `npm ci` once, then `npm run check` and `npm test`.

## Run the server on your Mac

Do this to try a change to the server before it goes online. You need [Node.js](https://nodejs.org) 22.18 or later.

1. In Terminal, from the main folder of the repository:

   ```
   cd server
   npm ci
   npm run dev
   ```

   Leave that window open. The question appears at <http://localhost:8787/v1/questions/latest>.

2. To make the app use it, switch the address in `ios/Config/Server.xcconfig`. The file says how.
