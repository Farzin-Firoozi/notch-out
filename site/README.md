# Website

The page at [notch-out.vercel.app](https://notch-out.vercel.app). Plain HTML, CSS and JavaScript with no build step. Vercel publishes it on every push to `main` that changes this folder.

```sh
python3 -m http.server 4321 -d site   # from the root of the repo
```

## Story

The page is a Mac screen and the notch tells the story. Scrolling takes your eyes from near to far, through one whole day.

| Scene | What happens |
|---|---|
| `top` | Before dawn. The view is a blur of lights and the notch gives its first nudge. |
| `look` | You fly between the windows on the desk and the mountains come into focus. The one big moment. |
| `hour` | The scroll turns the clock from 9:00 to 10:00, with a nudge at every break. |
| `manners` | It waits while you type, watch and talk. |
| `menu` | The notch opens into the app's menu. The controls work, also the custom timer. A click on the notch or the eye opens it anywhere on the page. |
| `tips` | Rows of real tips. |
| `friends` | It shares the notch with other notch apps. |
| `privacy` | Four things it does not do. |
| `get` | Night. The eye follows you, then falls asleep. |

## Files

- `site.js`: the notch, and what it and the view do at each point of the scroll (`SCENES`).
- `language.js` and `languages/`: the translations. See below.
- `world.js`: the view, drawn by one WebGL shader. `focus`, `day`, `zoom` and `shade` control it.
- `vendor/`: GSAP with ScrollTrigger and SplitText ([license](https://gsap.com/standard-license)), and Lenis (MIT).

Everything moves with one ease, and only the notch springs. With Reduce Motion the page is a normal, still document. Keep the text in step with what the app does.

## Languages

The page is written in English, in `index.html` and `site.js`. `languages/<code>.json` holds the other languages, with the English text as the key, so whatever is missing stays in English. A visitor gets the language of their browser, the one they picked in the menu bar, or the one in the address (`/?lang=fa`).

After changing any text, change the key in every file too. `python3 scripts/check-site-languages.py` (part of `make test`) lists what is missing. The menu and the tips use the same words as the app. Persian and Arabic run from right to left in Vazirmatn ([license](assets/Vazirmatn-OFL.txt)).
