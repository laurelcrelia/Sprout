---
name: work-issue
description: Take a Sprout GitHub issue from description to a pull request ready for Laurel. Use when asked to work on, build, implement or fix an issue.
---

# Work on an issue

1. **Read** the issue and all its comments, then only the code it touches. Search before opening whole files.
2. **Check it is ready.** You need to know what "done" looks like. If a missing answer would change what gets built, ask in one comment on the issue and stop. Otherwise choose the simplest reading and note it in the pull request.
3. **Check the order.** If the issue depends on another that is still open, say so and stop.
4. **Branch** from the latest `main`. If you were already given a branch, use it.
5. **Build** the smallest change that meets every "Done when" item. Write tests for rules as you go.
6. **Check** with the build and test commands in `CLAUDE.md`. While fixing a failure, re-run only the tests that failed and read only the failing part of the output. If a screen or its wording changes, update the app tests in `ios/SproutUITests` to match, but keep them few: one player's path per feature. Make sure that path reaches the screens the issue changes, with a `check` on each, because its screenshots are what Laurel sees on the pull request. Note what you could not run.
7. **Review your own diff** against the issue, the architecture rules and the list below. Remove anything the issue did not ask for.
8. **Open a pull request.** First write its whole description to `pr-description.md` in the main folder, which git ignores: the headings of `.github/pull_request_template.md`, filled in, with `Closes #<issue number>` at the top. Then run `gh pr create --title "<title>" --body-file pr-description.md` from there, exactly in that form. One or two short lines per heading; leave out a heading with nothing to say, and anything the diff or the issue already shows. If you cannot open one from where you are running, push the branch and give Laurel a link that opens it prefilled.
9. **Stop there.** Laurel reviews and merges.

## Before you open the pull request

These are mistakes from earlier pull requests. For each one your change touches, follow the code through that case and fix what you find. If only a phone or simulator can tell, name it under "How it was checked" as not tried.

- **Screens**: on an iPhone 15 and an iPhone 13 mini, nothing is cut off, squashed or hidden behind the bottom bar, and every button can be reached.
- **Basic accessibility**: every button and picture has a clear label. Nothing more is needed unless the issue asks.
- **After an answer**: the right answer is always shown, headings match what is under them, and the texts make sense for 0, 1 and many.
- **Fair questions**: nothing on the screen gives the answer away, and nobody can be right without doing anything.
- **Empty screens and old progress**: someone who just updated the app sees why a screen is empty, and half-played rounds can still be finished.
- **Wording**: names and capital letters match the rest of the app. Reuse `Wording.swift`.
- **Questions written by AI**: the second check accepts only exactly the same answer, not a close one.

When a review finds a new kind of mistake, add it here in the same pull request, in one line.

## Afterwards

If the same problem survives three attempts, stop and tell Laurel what you tried instead of continuing.

When Laurel leaves review comments, or anyone finds a problem in the pull request, fix it on the same branch, update the description and say what changed. Never open a second pull request for the same issue.
