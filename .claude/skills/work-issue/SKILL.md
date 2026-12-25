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
6. **Check** with the build and test commands in `CLAUDE.md`. While fixing a failure, re-run only the tests that failed and read only the failing part of the output. Note what you could not run.
7. **Review your own diff** against the issue and the architecture rules. Remove anything the issue did not ask for.
8. **Open a pull request** using `.github/pull_request_template.md`, with `Closes #<issue number>` in the body. One or two short lines per heading; leave out a heading with nothing to say, and anything the diff or the issue already shows. If you cannot open one from where you are running, push the branch and give Laurel a link that opens it prefilled.
9. **Stop there.** Laurel reviews and merges.

If the same problem survives three attempts, stop and tell Laurel what you tried instead of continuing.

When Laurel leaves review comments, fix them on the same branch and reply with what changed.
