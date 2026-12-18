<p align="center">
  <a href="https://grmlin.org"><img src="docs/grmlin-logo.png" width="140" alt="Grmlin, free and open-source starter kits and tools" /></a>
</p>

<h1 align="center">Listen to Me Man</h1>

<p align="center">
  Voice to text for the Omarchy bar: talk, check your words, copy them.<br />
  Free and open source (MIT), from <a href="https://grmlin.org">Grmlin</a>.<br />
  Made by <a href="https://github.com/clarkesp">clarkesp</a> on GitHub.
</p>

![The Listen to Me Man pop-up, with a microphone, a box of text and a Copy button](preview.png)

**Click the microphone in the bar, talk, and copy the text.** Good for prompting
AI agents, writing messages, or anything else you would rather say than type.
Your voice never leaves your computer.

## Overview

| | |
|---|---|
| **What it does** | Turns what you say into text you can correct and copy |
| **Who it is for** | Omarchy users who would rather talk than type |
| **Needs** | Omarchy 4.6 or later, a microphone, and whisper.cpp |
| **Language** | English |
| **Built with** | QML for the Omarchy shell (Quickshell), and a shell script |
| **Price** | Free. No account, no tracking, no paid version |
| **License** | MIT |

## Install

```sh
omarchy plugin add https://github.com/clarkesp/omarchy-listen-to-me-man.git --enable
sudo pacman -S whisper-cpp
bash ~/.config/omarchy/plugins/io.github.clarkesp.listen-to-me-man/dictate.sh setup
```

The first line puts a microphone on the right of the bar. The second installs
[whisper.cpp](https://github.com/ggml-org/whisper.cpp), which turns speech into
text. The third downloads its two models (143 MB) from Hugging Face to
`~/.local/share/listen-to-me-man`, once.

## Use

1. Click the microphone in the bar. A pop-up opens in the middle of the screen.
2. Click the big microphone and talk. It is red while it listens.
3. Click it again. Your words appear, and you can correct them, or record more.
4. Click **Copy**, and paste with Ctrl+V anywhere.

The pop-up stays open until you close it, and you can paste while it is open. The
text stays until you press **Clear**, even if you close the pop-up.

| Key | Does |
|---|---|
| Space | starts and stops recording |
| Enter | copies |
| Esc | drops the recording, or closes the pop-up |
| Ctrl+Enter | copies while you are correcting the text |

A short prompt takes a second or two to become text. A recording stops by itself
after 10 minutes.

For a shortcut, add this to `~/.config/hypr/bindings.lua` with any free keys. It
opens the pop-up, then starts and stops the recording:

```lua
o.bind("SUPER + ALT + M", "Listen to me", "omarchy-shell io.github.clarkesp.listen-to-me-man toggle")
```

## Remove

```sh
omarchy plugin remove io.github.clarkesp.listen-to-me-man
rm -r ~/.local/share/listen-to-me-man
```

The second line deletes the models. whisper.cpp stays installed, since other
programs may use it.

## What it changes on your system

It writes no settings. The only files it keeps are the two models.

- The microphone is on only while the pop-up says it is listening. Locking the
  session stops it and throws that recording away.
- The recording is kept in memory and deleted as soon as it is text. The text is
  only in memory too, until you clear it or the Omarchy shell restarts.
- Your clipboard changes only when you copy.
- It goes online only when you run the setup yourself, and never asks for your
  password.

## Dependencies

| Needs | For |
|---|---|
| Omarchy 4.6 or later | the bar, and the tools it uses: `bash`, `curl`, `pw-record`, `wl-copy` |
| `whisper-cpp` | turning speech into text, on your own computer |

Apart from the two models, it downloads and adds nothing else.

## Develop

| File | Does |
|---|---|
| `BarWidget.qml` | the bar button and the pop-up window |
| `SpeechCard.qml` | what is in the pop-up |
| `Dictation.qml` | what the pop-up knows and does |
| `dictate.sh` | records, and transcribes with whisper.cpp |

Check a change with `node --test tests/` and `omarchy plugin validate .`, then run
`omarchy-restart-shell` to load it. See [AGENTS.md](AGENTS.md).

## More from Grmlin

This tool is made by [clarkesp](https://github.com/clarkesp), the person behind [Grmlin](https://grmlin.org): free, open-source
starter kits for people building software on their own. Everything is MIT
licensed, with no paid tier.

- **[SaaS starter kit](https://grmlin.org)**: a free, open-source SaaS
  boilerplate on React Router, Bun and Tailwind CSS, with auth, billing
  (Stripe, Paddle or Polar), teams and a back office, for a one-person SaaS.
- **[React Native starter kits](https://grmlin.org/react-native-starter-kits)**:
  free Expo app templates for e-commerce, food delivery, fitness, banking,
  travel, meditation, learning and AI chat.
- **UI kits**: [Grmlin UI](https://ui.grmlin.org), React components on Base UI
  and Tailwind CSS in the style of shadcn/ui, and
  [Grmlin React Native](https://react-native.grmlin.org), components for Expo
  and NativeWind.

All the code: [grmlinjs/grmlin-kit-live-n-public](https://github.com/grmlinjs/grmlin-kit-live-n-public).

Other free Omarchy tools:

- [CPU Boss](https://github.com/clarkesp/omarchy-cpu-boss-app): keeps the CPU from hitting 100 °C, with a temperature guard
- [CPU Boss bar widget](https://github.com/clarkesp/omarchy-cpu-boss-plugin): the CPU temperature and power profiles in the Omarchy bar
- [Omarchy Everything](https://github.com/clarkesp/omarchy-everything): the whole machine in one drop-down: vitals, caches, packages
- [Files Double Doc](https://github.com/clarkesp/omarchy-double-doc): two Files windows side by side
- [Zed's Dead](https://github.com/clarkesp/omarchy-zeds-dead): opens the Zed editor where you are, and shows its vitals

## License

The code is [MIT](LICENSE): free to use, change, share and sell.
The Grmlin name, logo and mascot are not part of that license; see
[Grmlin's brand rules](https://github.com/grmlinjs/grmlin-kit-live-n-public/blob/main/TRADEMARKS.md).
