#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

DATA_DIR="${MODELS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/spectacle-translate}"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"

HF=https://huggingface.co/PaddlePaddle
DET_REPO=PP-OCRv6_small_det_onnx
DET_REV=28fe5895c24fd108c19eb3e8479f4ab385fbfc62
DET_SHA=d73e0058b7a8086bbd57f3d10b8bcd4ff95363f67e06e2762b5e814fe9c9410e
REC_REPO=PP-OCRv6_small_rec_onnx
REC_REV=b8f84f0b80c529de40b4fbb3544b84fa7233a513
REC_SHA=5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634

for cmd in python3 curl sha256sum fc-match; do
    command -v "$cmd" >/dev/null || { echo "missing: $cmd" >&2; exit 1; }
done
for cmd in spectacle wl-copy notify-send gdbus; do
    command -v "$cmd" >/dev/null || echo "warning: $cmd not found, set capture_command, clipboard_command or notifications in the config" >&2
done
python3 -c 'import cv2, numpy, onnxruntime, PIL, requests, yaml' || { echo "missing Python modules, see README" >&2; exit 1; }

mkdir -p "$DATA_DIR" "$APPS_DIR" "$BIN_DIR"

fetch() {
    local repo=$1 rev=$2 file=$3 out=$4 sha=${5:-}
    if [[ -n $sha && -f $out ]] && echo "$sha  $out" | sha256sum -c --quiet 2>/dev/null; then
        return
    fi
    curl -fL --progress-bar -o "$out.part" "$HF/$repo/resolve/$rev/$file"
    if [[ -n $sha ]]; then
        echo "$sha  $out.part" | sha256sum -c --quiet || { rm -f "$out.part"; echo "checksum mismatch: $repo/$file" >&2; exit 1; }
    fi
    mv "$out.part" "$out"
}

fetch "$DET_REPO" "$DET_REV" inference.onnx "$DATA_DIR/det.onnx" "$DET_SHA"
fetch "$REC_REPO" "$REC_REV" inference.onnx "$DATA_DIR/rec.onnx" "$REC_SHA"
fetch "$REC_REPO" "$REC_REV" inference.yml "$DATA_DIR/rec.yml"
python3 -c '
import sys, yaml
chars = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))["PostProcess"]["character_dict"]
open(sys.argv[2], "w", encoding="utf-8").write("\n".join(chars))
' "$DATA_DIR/rec.yml" "$DATA_DIR/rec_dict.txt"
rm "$DATA_DIR/rec.yml"

install -m 755 spectacle-translate "$BIN_DIR/spectacle-translate"
sed "s|^Exec=spectacle-translate|Exec=$BIN_DIR/spectacle-translate|" spectacle-translate.desktop > "$APPS_DIR/spectacle-translate.desktop"
command -v update-desktop-database >/dev/null && update-desktop-database -q "$APPS_DIR" || true
command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 --noincremental >/dev/null 2>&1 || true

echo "installed: $BIN_DIR/spectacle-translate"
