<div align="center">

<img src="docs/icon.png" width="128" alt="MySTT icon">

# MySTT

**Push-to-talk dictation for macOS that recognizes speech on your Mac.**

Hold a key, speak, release. A 38 MB model turns speech into text offline, and an optional AI editor named Bob polishes it.

[![Release](https://img.shields.io/github/v/release/BashkaMen/my-stt)](https://github.com/BashkaMen/my-stt/releases/latest)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue.svg)](LICENSE)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-black)

[Website](https://bashkamen.github.io/my-stt/) · [Install](#install) · [Meet Bob](#meet-bob-your-editor) · [Configuration](#configuration) · [Privacy](#privacy)

<img src="docs/states.svg" width="560" alt="Menu bar states: recording, transcribing, the judge's score">

</div>

## Why MySTT

- **Tiny.** The speech model takes 38 MB and ships inside the app. Recognition works offline.
- **Accurate for its size.** It makes about half as many errors as Apple Dictation in Russian and Ukrainian, [see the numbers](#accuracy).
- **Fast.** On an M5 Pro, 5.7 seconds of speech takes 0.14 seconds to transcribe.
- **Yours to tune.** Replacement rules fix the terms the model mishears. Bob, the background editor, follows a prompt you can rewrite.
- **Checked.** A second model compares Bob's text with what you said and shows a score in the menu bar.

English, Russian and Ukrainian are supported, and the language is detected for every dictation. The text is pasted at the cursor in any app, and your clipboard is restored afterwards.

## Meet Bob, your editor

People do not speak in finished sentences. They restart, correct themselves and change their mind halfway. With an [OpenRouter](https://openrouter.ai) key, every dictation goes through Bob before it is pasted. These examples show what the bundled prompt asks him to do:

| You say | Bob does | You get |
| --- | --- | --- |
| So, um, the consumer is lagging because, because we commit every message | Removes fillers and repetitions | The consumer is lagging because we commit every message. |
| Let's meet on Wednesday, no wait, on Thursday | Keeps only your final version | Let's meet on Thursday. |
| Forget the last part. | Deletes the last thought, and the phrase that cancelled it | *(the text before it)* |
| The release is ready, we test it tomorrow. Bob, translate this into German | Follows the command and leaves it out of the text | Das Release ist fertig, wir testen es morgen. |
| Can you check the logs? | Leaves the question to your reader | Can you check the logs? |

Say **"Bob"** anywhere in a dictation to tell him what to do with the text: shorten it, turn it into a list, change the tone or the language.

Bob is only a prompt. The bundled one is in Russian and tells him to answer in the language you spoke. Edit it in [`config.json`](#configuration) to change his rules, his name or his character.

### The judge

An editor can also get you wrong. After every edit, a judge model compares the original transcript with Bob's text and rates from 0 to 100 how well the meaning survived. The score appears in the menu bar for three seconds: green from 80, orange from 50, red below. A red score means you should reread the text before you send it.

The menu also shows what Bob and the judge cost you today and over the last seven days.

## Accuracy

Word error rate on the FLEURS dataset, lower is better. The numbers are [published by tinyasr](https://github.com/dkaraush/tinyasr#models), without Bob.

| Language | MySTT model | Apple Dictation | Apple Speech |
| --- | --- | --- | --- |
| English | 7.8% | 12.1% | **7.4%** |
| Russian | **5.1%** | 10.8% | not listed |
| Ukrainian | **6.5%** | 12.9% | not listed |

## Install

```sh
brew install --cask bashkamen/tap/mystt
```

MySTT is not notarized by Apple, so macOS blocks the first launch. You allow it once:

1. Open MySTT and click **Done** in the warning, not **Move to Trash**.
2. Go to **System Settings → Privacy & Security** and click **Open Anyway** next to MySTT.
3. MySTT shows which permissions are missing. Click **Allow…** next to **Microphone** and **Accessibility**, and it opens the right place. Accessibility is needed to see the hotkey and paste the text.

These choices carry over when you run `brew upgrade`.

## Usage

| Action | Result |
| --- | --- |
| Hold **Right ⌘** | Records while the key is down |
| Release it | Transcribes and pastes the text |
| Press any other key while holding | Cancels the recording |

The menu bar icon opens the settings: microphone, hotkey (Right ⌘, Right ⌥ or Fn), sound volume and **Postprocess with LLM**, which turns Bob on and off. **Copy Last Transcript** brings back the latest text.

**Launch at Login** starts MySTT together with your Mac. It is off by default.

**Mute Sound While Recording** silences your Mac while you hold the hotkey, so music does not get into the dictation. Devices without a system mute, such as most DisplayPort monitors, are left as they are.

## Configuration

MySTT creates `~/.my-stt/config.json` on first launch. **Open Data Folder** in the menu opens its folder. The file is read again for every dictation, so changes apply without a restart.

```json
{
  "languages": "en,ru,uk",
  "replacements": {
    "кафка": "Kafka",
    "кубернетес": "Kubernetes"
  },
  "saveRecordings": false,
  "postprocess": {
    "apiKey": "sk-or-...",
    "model": "anthropic/claude-sonnet-5.6",
    "prompt": "Ты Боб, редактор голосовой диктовки...",
    "judgeModel": "~typesafe/jev-latest"
  }
}
```

To turn Bob on, paste your OpenRouter key into `apiKey`. The [bundled config](Resources/config.json) has the full prompt and a starter vocabulary for developers who dictate in Russian.

| Key | Meaning |
| --- | --- |
| `languages` | Languages to choose from, separated by commas. A single language is faster, but speech in any other language is lost. |
| `replacements` | Whole-word, case-insensitive replacements. Longer keys are applied first. |
| `postprocess.apiKey` | OpenRouter key. Bob and the judge are off while it is empty. |
| `postprocess.model` | Any OpenRouter model that supports structured outputs. |
| `postprocess.prompt` | Bob's instructions. |
| `postprocess.judgeModel` | The judge, a model for the OpenRouter Decisions API. Leave it empty to turn the score off. |
| `saveRecordings` | Keeps every dictation as a WAV file with its transcript in `recordings/`. |

If Bob fails or takes longer than 60 seconds, MySTT pastes the original transcript.

## Privacy

- Audio never leaves your Mac.
- The transcript is sent to OpenRouter only if you set `apiKey` and keep **Postprocess with LLM** turned on in the menu. The judge then receives the transcript and Bob's text.
- MySTT has no telemetry and no account.
- Transcripts are written to `logs/` in the data folder as plain text. Logs and saved recordings are deleted after 30 days, when the app starts.
- The API key is stored as plain text in `config.json`. Only your macOS user can open `~/.my-stt`.

## Build from source

You need Apple Silicon, macOS 14 or later, the Xcode command line tools and [Rust](https://rustup.rs).

```sh
git clone https://github.com/BashkaMen/my-stt.git
cd my-stt
./scripts/make-cert.sh   # self-signed "MySTT Dev" certificate, once
./scripts/setup.sh       # tinyasr sources and models, about 35 MB
./scripts/build.sh       # installs /Applications/MySTT Dev.app
```

The certificate keeps the Microphone and Accessibility permissions between rebuilds.

**MySTT Dev** runs next to the Homebrew version. It has its own permissions and menu settings, and shares `~/.my-stt`. Pick a different hotkey for it in the menu, otherwise both apps record at once.

| Path | Contents |
| --- | --- |
| `Sources/MySTT` | Swift app: menu bar, hotkey, recorder, pasting, Bob and the judge |
| `core` | Rust static library around tinyasr |
| `Resources` | `Info.plist`, icon, sounds, config template |
| `scripts` | Setup, certificate and build |
| `.github/workflows` | Build, release and Homebrew publishing |
| `docs` | Website |

## Releases

GitHub Actions builds every pull request. Every push to `main` is published: the workflow raises the last number of the latest release, signs the app, creates the GitHub release and updates the cask in [homebrew-tap](https://github.com/BashkaMen/homebrew-tap). Pushes that change only `docs` or Markdown files are skipped.

To start a new minor or major version, set `CFBundleShortVersionString` in `Resources/Info.plist`, for example to `0.2.0`.

## Uninstall

```sh
brew uninstall --cask mystt         # keeps your config and logs
brew uninstall --zap --cask mystt   # removes them too
```

## License

[GPL-3.0-or-later](LICENSE). MySTT builds on [tinyasr](https://github.com/dkaraush/tinyasr), [Silero VAD](https://github.com/snakers4/silero-vad) and sounds from [Handy](https://github.com/cjpais/Handy), see [third-party notices](THIRD_PARTY_NOTICES.md).
