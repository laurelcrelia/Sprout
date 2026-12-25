# Sprout

An iPhone app that makes learning general knowledge fun: history, geography, culture, trivia and more. Laurel owns the product and approves every change.

The app has not been built yet. Issue "Set up the iPhone app" creates it. Whoever does that issue adds the build and test commands here.

## Architecture

The app must stay easy to expand, maintain and scale. It is native SwiftUI, in four parts:

- **Content**: topics and questions, stored as data files. A new topic is a new file, not new code.
- **Quiz rules**: picking questions, scoring, streaks. Each question type is its own piece.
- **Progress**: what the player has done, saved on the phone.
- **Screens**: what the player sees. No quiz rules here.

Rules that keep it that way:

- Content, Quiz rules and Progress must not import SwiftUI or UIKit, so their tests can run without an iPhone simulator.
- Screens reach questions and progress only through protocols, so either can move online later.
- A change to the saved progress format must keep existing progress readable.
- Ask Laurel before adding a third-party dependency, a server or accounts.

## How work happens

- Every change starts from a GitHub issue and reaches `main` only through a pull request that Laurel merges. Never push to `main`, and never merge.
- To work on an issue, follow `.claude/skills/work-issue/SKILL.md`.
- One issue per pull request. Suggest unrelated improvements as new issues.
- New or changed rules need tests. Never skip or weaken a test to make it pass.
- SwiftUI only builds on a Mac. If you are running on Linux, say in the pull request that the app itself was not built.
- Every question needs an explanation and a source someone can check. Never invent a source.

## Writing for Laurel

Use plain language in issues and pull requests. Say what changes for someone using the app before how the code does it.
