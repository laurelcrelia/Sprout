# Write and look after questions

[Back to the README](../README.md)

- [Write real questions](#write-real-questions)
- [Make practice questions from Wikidata](#make-practice-questions-from-wikidata)
- [Questions players report](#questions-players-report)

[How it is built](architecture.md#how-a-question-is-made) explains the checks each question has to pass.

## Write real questions

The server uses Claude to write questions from Wikipedia articles, and checks each one before saving it. Some are guess-the-number questions, answered with a slider. It writes until tomorrow's round is ready, which takes about 5 questions a day. It needs a Claude API key from the [Claude Console](https://platform.claude.com). The key stays on your Mac or the server, never in the app or on GitHub.

1. In Terminal, from the main folder of the repository, run this and paste your key when asked. The key stays hidden as you paste it:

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

## Make practice questions from Wikidata

Practice also has map, put-in-order and guess-the-number questions made from the free facts in [Wikidata](https://www.wikidata.org), with no AI and no cost. They are made once, on your Mac, not by the server. In Terminal, in the `server` folder:

1. Make a sample of about 30 to look at first. It asks Wikidata for facts, which takes a few minutes, and keeps the answers in `server/.wikidata-cache` so it asks only once:

   ```
   npm run wikidata-sample
   ```

   The sample is in `server/wikidata-sample.md`, and `server/wikidata-rejected.md` says what was left out and why.

2. Once the sample looks right, make the whole set. It becomes a new migration, so it goes online when the pull request is merged:

   ```
   npm run wikidata-set
   ```

The kinds of question, their wordings and what counts as well known are in `server/src/varied/kinds.ts`.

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

A question with an `id` like `practice-123` is a practice question. Remove it with its number in place of `123`:

```
npx wrangler d1 execute DB --remote --command "DELETE FROM practice_questions WHERE id = 123"
```
