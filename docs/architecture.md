# How Sprout is built

[Back to the README](../README.md)

Sprout is an iPhone app and a small server. The app has no questions built in, so new ones reach players without an app update.

## The parts

| Part | Where | What it does |
|---|---|---|
| Screens | `ios/Sprout` | Native SwiftUI. What the player sees, with no quiz rules. |
| Content | `ios/SproutKit/Sources/Content` | What a question is and where it comes from. |
| Quiz rules | `ios/SproutKit/Sources/QuizRules` | Checks answers and keeps score. Each question type is its own piece. |
| Progress | `ios/SproutKit/Sources/PlayerProgress` | What the player has done, saved on the phone. |
| Server | `server` | A Cloudflare Worker in TypeScript with a D1 database. Stores questions and shares them between all players. |
| Shared examples | `shared` | Examples of what the server sends, tested on both sides. |

## How a question is made

Every hour the server checks whether tomorrow's round is ready. If it isn't, it takes one Wikipedia article for the topic with the fewest questions, and:

1. **Claude writes** a few questions, each with a quote from the article that proves the answer.
2. **Code checks** each one without AI. The quote must really be in the article, for example, and the question must not give the answer away.
3. **Claude answers** the questions with the article at hand, but without being told the answer. A question is rejected if the answers differ, or if it is unclear, dull, too specialist or a repeat.
4. **Claude compares** every explanation with the article and rejects any that it doesn't support.
5. **The best two at most** are saved, so that a day's questions stay varied.

The database records what each run kept, rejected and cost. A run only starts if it fits within the daily spending limit in `server/src/generation/settings.ts`.

Each round has five questions from at least three topics, and is prepared a day ahead because the day starts earlier in some time zones. Practice questions come from [Open Trivia Database](https://opentdb.com) and from [Wikidata](https://www.wikidata.org), and are kept apart from Sprout's own. The ones from Wikidata are map, put-in-order and guess-the-number questions with an explanation and a source. Three of every ten practice questions are of those types, for apps that can show them.

## Choices behind it

- **Rules without screens.** `SproutKit` doesn't use SwiftUI, so its tests don't need an iPhone simulator and also run on Linux.
- **Replaceable storage.** Screens reach questions and progress only through protocols, so either can move without changing the screens.
- **Old apps keep working.** Players update late or never, so the server only ever adds to what it sends. The app also says which question types it knows, and gets only those.
- **Keys stay on the server.** The app never holds the key for the Claude API.
- **Few dependencies.** The app uses none from outside Apple. The server uses one when it runs: the Claude SDK.
