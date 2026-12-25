# Sprout

An iPhone app that makes learning general knowledge fun.

## Try it on your Mac

You need Xcode 27, from the App Store. Open `ios/Sprout.xcodeproj`, pick an iPhone simulator at the top, and press the play button. The app gets its questions from the online server.

## Run the server on your Mac

Do this to try a change to the server before it goes online. You need [Node.js](https://nodejs.org) 22.18 or later.

1. In Terminal, from this folder:

   ```
   cd server
   npm ci
   npm run dev
   ```

   Leave that window open. The question appears at <http://localhost:8787/v1/questions/latest>.

2. To make the app use it, switch the address in `ios/Config/Server.xcconfig`. The file says how.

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

   The questions, the rejected ones and the cost are in `server/sample.md`. With the server running on your Mac, the app shows the newest one.

The model, the number of questions a day, the spending limit and the topics are in `server/src/generation/settings.ts`.

## The online server

It runs on [Cloudflare](https://dash.cloudflare.com) at <https://sprout.sprout-quiz.workers.dev/v1/questions/latest> and writes questions by itself every day. After a change to the server is merged, put it online from the `server` folder:

```
npm run deploy
```

If Cloudflare asks you to sign in, run `npx wrangler login` first. To replace the Claude API key, run `npx wrangler secret put ANTHROPIC_API_KEY` and paste the new key.
