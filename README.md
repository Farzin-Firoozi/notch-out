# Notch Out

**Look out for your eyes, with Notch Out.**

A tiny native macOS menu bar app that nudges you to rest your eyes, right from the MacBook notch. One line, no full-screen takeovers, no accounts, no network calls.

> Early development. Breaks, tips, sounds and smart pause work; the settings window and stats are not built yet.

Tips and messages live in [`Tips.json`](Packages/NotchOutCore/Sources/NotchOutCore/Resources/Tips.json). Sounds live in [`App/Resources/Sounds`](App/Resources/Sounds).

## Build

Requires macOS 14+, Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make run    # build and open
make test   # run all tests
```

## License

[MIT](LICENSE)
