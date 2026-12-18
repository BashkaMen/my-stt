#!/bin/zsh
set -euo pipefail

TINYASR_SHA=bcf0eb100590d737f07952736d9391fa18d88c49
RAW=https://raw.githubusercontent.com/dkaraush/tinyasr/$TINYASR_SHA
ROOT=${0:A:h:h}
DATA="$HOME/Library/Application Support/MySTT"

fetch() {
  [[ -f $2 ]] && return
  mkdir -p ${2:h}
  curl --fail --location --retry 5 --continue-at - --output "$2.part" "$RAW/$1"
  mv "$2.part" "$2"
}

VENDOR=$ROOT/vendor/tinyasr
for f in Cargo.toml LICENSE src/{compat,fbank,ffi,file,kernels,lib,model,no_std_runtime,onnx,par,pool,session,text,vad}.rs; do
  fetch $f $VENDOR/$f
done
echo $TINYASR_SHA > $VENDOR/REVISION

for m in en-ru-uk.tzf silero_vad.onnx; do
  [[ -f $DATA/models/$m ]] && continue
  fetch models/$m.gz "$DATA/models/$m.gz"
  gunzip "$DATA/models/$m.gz"
done

[[ -f $DATA/config.json ]] || cp $ROOT/Resources/config.json "$DATA/config.json"
echo "Data folder: $DATA"
