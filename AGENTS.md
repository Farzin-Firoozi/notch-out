# Agent instructions

## Setup

- After cloning, run `make hooks`: `commit-msg` rejects `Co-Authored-By` trailers, `pre-push` runs `make test`.
- `make test` runs all tests, `make run` builds and opens the app.
- `NotchOut.xcodeproj` and `App/Info.plist` are generated from `project.yml`. Never edit them by hand.

## Rules

- **Never add `Co-Authored-By` trailers** or other AI attribution to commits or PRs.
- Conventional Commits, one commit per finished piece of work. Don't push unless asked.
- Ask before adding a dependency, permission or entitlement. No Accessibility or Screen Recording.
- Pure logic goes in `Packages/NotchOutCore` with tests; `App` holds UI and system monitors.
- The notch never grows beyond one line and never takes keyboard focus.
