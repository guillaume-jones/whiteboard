#!/bin/zsh
# Downloads what dictation runs on into ~/.whiteboard/speech (540 MB): transcribe.cpp (MIT) and its conversions of Whisper
# large-v3-turbo and Silero VAD (MIT), pinned by hash. Prints the folder of the library. Safe to run again.
library=transcribe-cpp-0.4.2
library_url=https://files.pythonhosted.org/packages/74/64/2881eb2784c12cc897b37f48bbdd88e55f803c63b5498fbf0b8c9b1d1d52/transcribe_cpp_native-0.4.2-py3-none-macosx_11_0_arm64.whl
library_sha=23e015303788951042a0a9c325be83618dee9bfd239432147e25b725b83034f0
whisper=model/whisper-large-v3-turbo-Q4_K_M.gguf
whisper_url=https://huggingface.co/handy-computer/whisper-large-v3-turbo-gguf/resolve/18ada752005f5fddef499256f9a458d0b37a203a/whisper-large-v3-turbo-Q4_K_M.gguf
whisper_sha=c6e172d0074f0fa9440b88247854b50643cd4bb58b8515c797bbed16d858c7df
detector=model/silero-vad-v6.2-F32.gguf
detector_url=https://huggingface.co/handy-computer/silero-vad-v6.2-gguf/resolve/a9b2d61c20ae4ddf3644edb34969e8185a485448/silero-vad-v6.2-F32.gguf
detector_sha=0d871a800c420fdd5d1b17a3aea4296d1c39608f0ff4a9295eb76457eb1c88e6

fail() {
  print -u2 -r -- "$1"
  exit 1
}

mkdir -p ~/.whiteboard/speech/model && chmod 700 ~/.whiteboard && cd ~/.whiteboard/speech || fail "Could not create ~/.whiteboard/speech"
zmodload zsh/system
: >> .lock
zsystem flock -t 0 .lock || fail "The speech files are already being downloaded"
# Left by a download that was killed.
rm -rf .staging.*(N)
staging=$(mktemp -d .staging.XXXXXX) || fail "Could not create a folder to download into"
trap 'rm -rf $staging' EXIT
trap 'exit 1' HUP INT TERM

# fetch <url> <SHA-256> <file>
fetch() {
  print -u2 "Downloading ${1:t}"
  curl -fL --progress-bar --retry 3 --connect-timeout 20 -o $3 $1 || fail "Could not download ${1:t}. Check the connection and the free space"
  print -r -- "$2  $3" | shasum -a 256 -c - >/dev/null 2>&1 || fail "${1:t} did not match its checksum, so it was not installed"
}

if [[ ! -d $library ]]; then
  fetch $library_url $library_sha $staging/library.zip
  unzip -q $staging/library.zip -d $staging/library && mv $staging/library $library || fail "Could not unpack the speech library"
fi
if [[ ! -f $whisper ]]; then
  fetch $whisper_url $whisper_sha $staging/whisper
  mv $staging/whisper $whisper || fail "Could not install the speech model"
fi
if [[ ! -f $detector ]]; then
  fetch $detector_url $detector_sha $staging/detector
  mv $staging/detector $detector || fail "Could not install the speech detector"
fi
print -r -- $PWD/$library/transcribe_cpp_native/_native
