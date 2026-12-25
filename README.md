# Sprout

An iPhone app that makes learning general knowledge fun.

## Try it on your Mac

You need Xcode 27, from the App Store, and [Node.js](https://nodejs.org) 22.18 or later.

1. **Start the server.** In Terminal, from this folder:

   ```
   cd server
   npm ci
   npm run dev
   ```

   Leave that window open. The question appears at <http://localhost:8787/v1/questions/latest>.

2. **Start the app.** Open `ios/Sprout.xcodeproj` in Xcode, pick an iPhone simulator at the top, and press the play button.

To see the app without the server, stop it with Control-C and press "Try again" in the app.

## Put the server online

You need a free [Cloudflare](https://dash.cloudflare.com/sign-up) account. In the `server` folder:

```
npx wrangler login
npm run deploy
```

It prints the server's address. Put that address in `ios/Config/Server.xcconfig`, and the app also works on a real iPhone.
