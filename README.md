# Notch Out

**Look out for your eyes, with Notch Out.**

A tiny native macOS menu bar app that nudges you to rest your eyes, right from the MacBook notch. One line, no full-screen takeovers, no accounts, no network calls.

> Early development. Everything below works; there is no packaged release yet.

- **Small breaks** for your eyes every 20 minutes and **long breaks** to move every hour, each with its own timer. Only active screen time counts.
- **Smart pause:** waits while you type, are in full screen, or are in a call.
- **Notch menu:** click the eye in the menu bar and the notch opens with your timers, pause and settings. If a crowded menu bar hides the eye, open the app again.
- **Settings** for intervals, rules, displays, sounds and the glow around the notch, and a 7-day history that stays on your Mac.

It needs no Accessibility, Screen Recording or microphone permission.

## Known limits

- Focus modes are not detected.
- Any app that keeps the display awake, such as Caffeine, counts as screen time until the screen locks. Turn this off under Settings → Smart Pause.
- With both the menu bar and the Dock set to hide, a maximised window looks like full screen.
- "In a call" means the default microphone is in use or a listed meeting app is in front.

Tips and messages live in [`Tips.json`](Packages/NotchOutCore/Sources/NotchOutCore/Resources/Tips.json). Sounds live in [`App/Resources/Sounds`](App/Resources/Sounds).

## Build

Requires macOS 14+, Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make run    # build and open
make test   # run all tests
```

## License

[MIT](LICENSE)
