<div align="center">

<img src="docs/images/logo.png" width="96" alt="Sprout's logo: a green seedling on blue">

# Sprout

**An iPhone app that makes learning general knowledge fun.**<br>
Five new questions a day, each with the story behind the answer and a source you can check.

Swift 6 · SwiftUI · TypeScript · Cloudflare Workers · D1 · Claude API

<img src="docs/images/home.png" width="23%" alt="Start screen with today's round, practice and the calendar">
<img src="docs/images/answer.png" width="23%" alt="A right answer with the story behind it and its source">
<img src="docs/images/map.png" width="23%" alt="A map question after answering, showing the guess and the right place">
<img src="docs/images/number.png" width="23%" alt="A slider to guess the height of Mount Everest">

</div>

## What you can do

- **Play the daily round.** Everyone gets the same five questions, about history, geography, culture, science and everyday life. Missed a day? Play it from the calendar.
- **Answer in different ways.** Pick an answer, tap a place on the map, slide to a number, or put things in order.
- **Keep practising.** Choose your topics and a level, and play for as long as you like.
- **Just start.** There is no account to make. Your progress stays on your phone.

## How it works

```mermaid
flowchart LR
    A[AI writes questions<br>from Wikipedia] --> C[Code checks<br>the quotes]
    C --> B[AI answers without<br>being told the answer]
    B --> F[AI checks the<br>explanations]
    F --> P[Ready for<br>players]
```

The interesting part is **trusting questions written by AI**. Each one has to quote the article it came from. Then a second AI call answers it without being told the answer, and a third checks the explanation against the article. Only questions that pass everything reach players.

- **Cheap to run.** Questions are written ahead of time and shared by all players, so more players don't mean more AI costs. Spending on AI is capped at 3 cents a day.
- **Easy to extend.** The quiz rules are separate from the screens and tested without an iPhone. Each question type is its own piece.
- **Safe to update.** The app and the server are tested against the same examples, and older versions of the app keep working when the server changes.

[Read how it is built](docs/architecture.md)

## How it is made

Laurel decides what Sprout should do, and reviews and merges every change. [Claude Code](https://claude.com/claude-code) writes most of the code, following [the project's rules](CLAUDE.md). Tests run on every pull request, and merged server changes go online by themselves.

## Find your way

| I want to… | Go to |
|---|---|
| Run the app, or test it | [Run and test Sprout](docs/development.md) |
| Understand the design | [How Sprout is built](docs/architecture.md) |
| Write questions, or handle reported ones | [Write and look after questions](docs/questions.md) |
| Put the server online, or replace its keys | [The online server](docs/online-server.md) |

**Quick start:** open `ios/Sprout.xcodeproj` in Xcode 27, pick an iPhone simulator and press the play button.

---

Daily questions are based on [Wikipedia](https://www.wikipedia.org) articles, linked in the app. Practice questions come from [Open Trivia Database](https://opentdb.com), licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
