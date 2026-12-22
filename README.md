# MySTT

A macOS menu bar app for push-to-talk dictation. Hold the hotkey, speak, release, and the text is pasted into the active window.

Speech recognition runs locally on Apple Silicon through the Rust crate [tinyasr](https://github.com/dkaraush/tinyasr) (English, Russian, Ukrainian) with Silero VAD. An optional LLM pass through [OpenRouter](https://openrouter.ai) can clean up or condense the transcript before it is pasted.

## Layout

| Path | Contents |
| --- | --- |
| `Sources/MySTT` | Swift app: menu bar UI, hotkey, recorder, paster, OpenRouter postprocessing |
| `Sources/CSttCore` | C header and module map for the Rust core |
| `core` | Rust static library wrapping tinyasr |
| `vendor/tinyasr` | tinyasr sources, fetched by `scripts/setup.sh` (not tracked) |
| `Resources` | `Info.plist`, icon, sounds, config template |
| `scripts` | setup, signing certificate and build scripts |

## Setup

Requires macOS 14+, Apple Silicon, Xcode command line tools and Rust.

```sh
./scripts/make-cert.sh   # self-signed "MySTT Dev" code signing certificate, once
./scripts/setup.sh       # vendor tinyasr, download models, create the config
./scripts/build.sh       # build and install /Applications/MySTT.app
```

Signing with a stable certificate keeps the Microphone and Accessibility permissions across rebuilds. Grant both on first launch.

Models and the config live in `~/Library/Application Support/MySTT` (menu → Open Data Folder). Logs go to `logs/YYYY-MM-DD.log` there: raw transcripts, postprocessed text, timings and errors. On launch, logs and recordings older than 30 days are deleted.

## Usage

- Hold the hotkey (Right ⌘ by default) to record, release to transcribe and paste.
- Pressing another key while holding cancels the recording.
- The menu selects the microphone, the hotkey, the sound volume and toggles LLM postprocessing.
- Mute Sound While Recording in the menu mutes the default output device until you release the hotkey. Devices without a system mute, such as most DisplayPort monitors, are left as they are.

The menu bar icon shows the state: a red pill while recording, a blue pill while transcribing, a blue pill with rotating arrows while the LLM is working.

## Config

`config.json` in the data folder is re-read on every dictation, so edits apply without a restart.

```json
{
  "languages": "ru",
  "replacements": {
    "кафка": "Kafka"
  },
  "postprocess": {
    "apiKey": "sk-or-...",
    "model": "anthropic/claude-sonnet-5.5",
    "prompt": "Fix recognition errors and punctuation, condense long rambling passages..."
  }
}
```

- `languages` — language hint passed to the recognizer.
- `replacements` — whole-word, case-insensitive replacements applied to the transcript, longest key first. Useful for technical terms the model mishears.
- `postprocess.judgeModel` — optional. After a postprocessed dictation, asks this OpenRouter Decisions API model (for example `~typesafe/jev-latest`) how likely the edit kept the meaning of the transcript, as a score from 0 to 100, and shows the score in the menu bar for three seconds (green 80+, orange 50+, red below).
- `saveRecordings` — when `true`, every dictation is kept in `recordings/` in the data folder as a 16 kHz WAV plus a JSON with the local transcript and the pasted text.
- `postprocess` — sends the transcript to OpenRouter with `prompt` as the system message and pastes the `text` field of a JSON-schema response. Skipped when `apiKey` or `prompt` is empty. Any failure or a 60-second timeout falls back to the raw transcript. The prompt is sent with a cache breakpoint, so dictations less than five minutes apart reuse it at the cached price. The cost of every request is logged, and the menu shows the total for today with the last seven days in a submenu.

Never commit a real `apiKey`: `Resources/config.json` is only a template.
