# spectacle-translate

Translate a screenshot and copy the translation into the clipboard.

## Dependencies

- Python 3 with OpenCV, onnxruntime, NumPy, Pillow, requests and PyYAML
- fontconfig (`fc-match`) and a font covering the source and target scripts, by default Noto Sans CJK
- An Ollama server with the model pulled. It must accept images (gemma3 4B and up) for scripts PP-OCRv6 cannot read, or `vision_model` must name one that does
- Defaults that can be swapped in the config: Spectacle (capture), `wl-copy` (clipboard), `notify-send` and `gdbus` (notifications)

Arch Linux:

```
sudo pacman -S --needed python-opencv python-onnxruntime-cpu python-numpy python-pillow python-requests python-yaml wl-clipboard libnotify noto-fonts-cjk
```

## Install

```
./install.sh
```

This installs `spectacle-translate` and the `Translate Screenshot` application entry, and downloads the two OCR model. Paths can be overridden with environment variables:

| Variable | Default |
|---|---|
| `BIN_DIR` | `~/.local/bin` |
| `MODELS_DIR` | `$XDG_DATA_HOME/spectacle-translate` (set `models_dir` in the config to match) |
| `XDG_DATA_HOME` | `~/.local/share` (application entry goes in its `applications` folder) |

## Usage

```
spectacle-translate                     # select a region, translated image goes to the clipboard
spectacle-translate shot.png            # translate an existing image
spectacle-translate -t French shot.png  # other target language
spectacle-translate -m qwen3 shot.png   # other model
spectacle-translate -c my.json shot.png # other config file
spectacle-translate -o out.png shot.png # write a file instead of the clipboard
spectacle-translate --debug -q shot.png # print OCR, translations and timings to stderr
```

## Config

Optional, `$XDG_CONFIG_HOME/spectacle-translate/config.json` (`~/.config` by default). All the keys are optional. Defaults:

```json
{
  "ollama_url": "http://localhost:11434",
  "model": "gemma3",
  "target_language": "English",
  "timeout": 60,
  "parallel": 1,
  "temperature": 0,
  "chunk_blocks": 10,
  "chunk_chars": 600,
  "font": "",
  "font_family": "Noto Sans CJK JP",
  "models_dir": "",
  "max_side": 2560,
  "min_confidence": 0.6,
  "capture_command": ["spectacle", "-r", "-b", "-n", "-o", "{output}"],
  "clipboard_command": ["wl-copy", "--type", "image/png"],
  "notifications": true,
  "vision_fallback": true,
  "vision_model": ""
}
```

| Key | Meaning |
|---|---|
| `timeout` | Seconds per Ollama request. |
| `parallel` | Concurrent translation requests. Raise it only if the server has `OLLAMA_NUM_PARALLEL` above 1. |
| `chunk_blocks`, `chunk_chars` | Most blocks and characters per request. Large requests make small models drop or renumber lines. |
| `font` | Font file path, used at one weight for all text. Overrides `font_family`. |
| `font_family` | fontconfig family, matched at Regular, Medium, Bold and Black. Falls back to `sans-serif` if missing. |
| `models_dir` | Where `install.sh` put the OCR models. Empty means `$XDG_DATA_HOME/spectacle-translate`. |
| `max_side` | Longest image side fed to text detection, in pixels. |
| `min_confidence` | OCR lines below this recognition confidence (0 to 1) are left untouched. |
| `capture_command` | Run when no image is given. `{output}` is replaced with the PNG path it must write. |
| `clipboard_command` | Receives the PNG on stdin. On X11: `["xclip", "-selection", "clipboard", "-t", "image/png"]`. |
| `notifications` | `false` prints progress to stderr, same as `-q`. |
| `vision_fallback` | Send text lines PP-OCRv6 cannot read (Korean, Cyrillic, Arabic, Thai, Devanagari...) to the vision model for transcription. |
| `vision_model` | Ollama model for the fallback. Empty means `model`. |

Unknown keys are rejected.

## Limits

- Scripts outside PP-OCRv6 (Chinese, Japanese, Latin) rely on the vision model, which is slower and less exact. Near-square boxes (icons, single glyphs) are not sent to it.
- Cyrillic or Greek lines made only of Latin look-alike letters (`КРТІ`) are converted only when another line of the screenshot needed the vision model.
- One text color per paragraph, so inline links take the paragraph color.
- Small models (gemma3 4B) leave occasional fragments untranslated and translate OCR errors literally.
- Translations longer than the original are shrunk to fit, down to 55% of the original size.
