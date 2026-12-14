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
- Nudges, tips and countdowns never grow beyond one line and never take keyboard focus. Only the menu may grow, and it takes the keyboard only when the user clicks a text field in it, or when the app is already the active one. The user opens it from the menu bar icon, with a click on the notch or by opening the app; it opens by itself only on the very first launch, to offer the languages.
