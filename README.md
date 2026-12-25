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

## Write real questions

The server writes up to 10 questions a day with Claude, from Wikipedia articles, and checks each one before saving it. It needs a Claude API key from the [Claude Console](https://platform.claude.com). The key stays on your Mac or the server, never in the app or on GitHub.

1. In Terminal, from this folder, run this and paste your key when asked. The key stays hidden as you paste it:

   ```
   read -s "KEY?Paste your key and press Return: " && echo "ANTHROPIC_API_KEY=$KEY" > server/.dev.vars && unset KEY
   ```

2. Write a sample of 30 questions. It stops at $0.30 even if there are fewer:

   ```
   cd server
   npm run sample
   ```

   The questions, the rejected ones and the cost are in `server/sample.md`. The app now shows the newest one.

The model, the number of questions a day, the spending limit and the topics are in `server/src/generation/settings.ts`.

## Put the server online

You need a free [Cloudflare](https://dash.cloudflare.com/sign-up) account. In the `server` folder:

```
npx wrangler login
npm run deploy
npx wrangler secret put ANTHROPIC_API_KEY
```

The last command asks for your Claude API key and stores it as a secret. From then on, the server writes questions by itself every day.

`npm run deploy` prints the server's address. Put that address in `ios/Config/Server.xcconfig`, and the app also works on a real iPhone.
