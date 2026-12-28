<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" alt="Notch Out icon: an eye looking out of a notch">
</p>

<h1 align="center">Notch Out</h1>

<p align="center"><b>👀 Look out for your eyes, with Notch Out.</b></p>

<p align="center">
  <a href="https://notch-out.vercel.app"><img src="docs/visit.svg" height="54" alt="Visit notch-out.vercel.app"></a>
</p>

<p align="center">
  <a href="https://notch-out.vercel.app"><img src="site/assets/og.jpg" width="820" alt="The Notch Out website: Look out for your eyes"></a>
</p>

<p align="center">✨ <b>Try a 20-second break right on <a href="https://notch-out.vercel.app">the website</a></b>, no install needed.</p>

A tiny native macOS menu bar app that nudges you to rest your eyes, right from the MacBook notch. One line, no full-screen takeovers, no accounts, no tracking.

## 🎬 See it in action

![The notch grows into a one-line nudge, counts down a break, then opens into the menu, where a timer is set](docs/demo.gif)

## 💡 What it does

- 👁️ **Small breaks** for your eyes every 20 minutes and **long breaks** to move every hour, each with its own timer. Only active screen time counts.
- 🤫 **Smart pause:** waits while you type, are in full screen, or are in a call. Up to 10 minutes by default, or for as long as it lasts if you choose.
- ⏰ **A timer for anything:** set the minutes in the menu, and the notch tells you when they are up.
- 🖤 **Notch menu:** click the notch, or the eye in the menu bar, and it opens with your timers, pause and settings. If a crowded menu bar hides the eye, open the app again. Playing a game? Turn the notch off for 30 minutes, an hour or until tomorrow.
- 🎨 **Settings** for intervals, rules, displays, sounds and the glow around the notch, and a 7-day history that stays on your Mac.

🌍 **10 languages:** English, Español, Português (Brasil), Türkçe, Русский, فارسی, العربية, हिन्दी, 简体中文 and 日本語. Pick yours the first time you open the app, or later under Settings → General.

🔒 It needs no Accessibility, Screen Recording or microphone permission. On a Mac or display without a notch, a small pill at the top of the screen takes its place. Prefer the pill on a Mac with a notch? Turn it on under Settings → General.

🤝 It works alongside other notch apps: it shows one line just below the notch for a few seconds, then it is gone. If another notch app should get your clicks, turn off "Open with a click on the notch" under Settings → General.

🚪 It opens when you log in, so the reminders keep coming. You can turn that off under Settings → General.

🔄 Once a week it asks GitHub whether there is a new version, and tells you in the menu. It sends nothing about you or your breaks, installs nothing by itself, and makes no other network request. Turn it off under Settings → About.

## ⭐ Like it? Give it a star

Notch Out is free, with no ads, no accounts and nothing to upsell. I build it in my own time, and a star is how other people with tired eyes find it. It takes two seconds, less than one eye break.

**[⭐ Star Notch Out on GitHub](https://github.com/Farzin-Firoozi/notch-out)**

## 📦 Install

Requires macOS 14 or later, on Apple silicon or Intel.

```sh
brew install --cask farzin-firoozi/tap/notch-out
```

Or download the zip from [Releases](https://github.com/Farzin-Firoozi/notch-out/releases) and move `NotchOut.app` to Applications.

Notch Out is signed ad hoc and **not notarized** by Apple, because that needs a paid developer account. The Homebrew cask clears the quarantine flag for you. With the zip, macOS blocks the first launch: open the app once, then choose **Open Anyway** in System Settings → Privacy & Security.

## 🚧 Known limits

- Focus modes are not detected.
- Any app that keeps the display awake, such as Caffeine, counts as screen time until the screen locks. Turn this off under Settings → Smart Pause.
- With both the menu bar and the Dock set to hide, a maximised window looks like full screen.
- "In a call" means the default microphone is in use or a listed meeting app is in front.

## 🤝 Contribute

Contributions are welcome, and you don't have to write code:

- 🐛 **Found a bug or have an idea?** [Open an issue](https://github.com/Farzin-Firoozi/notch-out/issues).
- 🌍 **Does a line sound off in your language?** Fix it, or suggest a better one.
- 💬 **Got a good eye-break tip?** Add it to the list.
- 🛠️ **Want to code?** Run `make hooks` once after cloning, then `make test` before you open a pull request. For anything big, open an issue first so we can agree on it.

💬 Tips and messages live in [`Tips.json`](Packages/NotchOutCore/Sources/NotchOutCore/Resources/Tips.json). Sounds live in [`App/Resources/Sounds`](App/Resources/Sounds).

🌍 Each language is a single file in [`Languages`](Packages/NotchOutCore/Sources/NotchOutCore/Resources/Languages). Rewrite rather than translate, keep the `{placeholders}`, and run `make test`, which checks that everything is there and fits the notch. Persian and Arabic use [Vazirmatn](https://github.com/rastikerdar/vazirmatn) ([OFL](Packages/NotchOutCore/Sources/NotchOutCore/Resources/Fonts/Vazirmatn-OFL.txt)).

## 🛠️ Build

Requires macOS 14+, Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The website lives in [`site/`](site).

```sh
make run     # build and open
make test    # run all tests
make release # test, then build dist/NotchOut-<version>.zip and update the cask
```

## 📄 License

[MIT](LICENSE)
