# Sprout

An iPhone app that makes learning general knowledge fun.

## Try it on your Mac

You need Xcode 27, from the App Store. Open `ios/Sprout.xcodeproj`, pick an iPhone simulator at the top, and press the play button. The app gets its questions from the online server.

## Test the app by itself

These tests tap through a daily round and practice on an iPhone 15 and an iPhone 13 mini. They use example questions, so your own progress and the server are left alone.

- **On your Mac:** press Command-U in Xcode for the simulator you have picked, or run this in Terminal, from this folder, for both iPhones:

  ```
  ios/Scripts/test-app.sh
  ```

  The screenshots are in `ios/build/app-tests.xcresult`, which opens in Xcode.

- **On GitHub, from your phone:** add the `test-app` label to an issue, and its pull request is tested once when it opens. Or add the label to a pull request to test it now. To run it again, remove the label from the pull request and add it back. Each run uses some of GitHub's free Mac minutes.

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

The server uses Claude to write questions from Wikipedia articles, and checks each one before saving it. Some are guess-the-number questions, answered with a slider. It writes until tomorrow's round is ready, which takes about 5 questions a day. It needs a Claude API key from the [Claude Console](https://platform.claude.com). The key stays on your Mac or the server, never in the app or on GitHub.

1. In Terminal, from this folder, run this and paste your key when asked. The key stays hidden as you paste it:

   ```
   read -s "KEY?Paste your key and press Return: " && echo "ANTHROPIC_API_KEY=$KEY" > server/.dev.vars && unset KEY
   ```

2. Write a sample of 30 questions. It stops at $0.30 even if there are fewer:

   ```
   cd server
   npm run sample
   ```

   The questions, the rejected ones and the cost are in `server/sample.md`. With the server running on your Mac, the app plays them as today's round.

The model, the number of questions a day, the spending limit and the topics are in `server/src/generation/settings.ts`.

## Questions players report

Players can report a question as wrong or unclear. To see the reported questions, most reported first, run this in the `server` folder (sign in with `npx wrangler login` first if asked):

```
npm run reports
```

To remove a question and its reports, put its `id` from that list in place of `QUESTION_ID`:

```
npx wrangler d1 execute DB --remote --command "DELETE FROM questions WHERE id = 'QUESTION_ID'"
```

If the question was in a round, that round is left with one question fewer.

## The online server

It runs on [Cloudflare](https://dash.cloudflare.com) at <https://sprout.sprout-quiz.workers.dev/v1/questions/latest> and writes questions by itself every day. When a change to the server is merged, GitHub tests it and puts it online. You can follow this under **Actions > Deploy server** on GitHub, where **Run workflow** tries again.

GitHub signs in to Cloudflare with a token that can only change this server and the account's databases. To create or replace it:

1. In Cloudflare, open [Account API tokens](https://dash.cloudflare.com/?to=/:account/settings/api-tokens), choose **Create token**, name it `GitHub deploy`, and choose **Start from scratch**.
2. Add a policy for **Specified Workers**, pick `sprout`, and give it **Editor**.
3. Add a second policy for **Entire Account** and set **D1** to **Edit**.
4. Choose **Review token**, then **Create token**, and copy it. Cloudflare shows it only once.
5. On GitHub, open [the repository's secrets](https://github.com/laurelcrelia/Sprout/settings/secrets/actions), and save it as `CLOUDFLARE_API_TOKEN`.

To put the server online from your Mac instead, run `npm run deploy` in the `server` folder. If Cloudflare asks you to sign in, run `npx wrangler login` first.

To replace the Claude API key, run `npx wrangler secret put ANTHROPIC_API_KEY` and paste the new key.
