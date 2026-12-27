#!/bin/zsh
# speech.sh [voice]: downloads what dictation runs on into ~/.whiteboard/speech (550 MB), and with `voice` also the agent's voice
# (330 MB), pinned by hash: transcribe.cpp (MIT) and its conversions of Whisper large-v3-turbo and Silero VAD (MIT), and
# sherpa-onnx (Apache 2.0, with espeak-ng, GPL 3, built in) and its conversion of Kokoro (Apache 2.0). Prints the folders of the
# two libraries. Safe to run again.
library=transcribe-cpp-0.4.2
library_url=https://files.pythonhosted.org/packages/74/64/2881eb2784c12cc897b37f48bbdd88e55f803c63b5498fbf0b8c9b1d1d52/transcribe_cpp_native-0.4.2-py3-none-macosx_11_0_arm64.whl
library_sha=23e015303788951042a0a9c325be83618dee9bfd239432147e25b725b83034f0
whisper=model/whisper-large-v3-turbo-Q4_K_M.gguf
whisper_url=https://huggingface.co/handy-computer/whisper-large-v3-turbo-gguf/resolve/18ada752005f5fddef499256f9a458d0b37a203a/whisper-large-v3-turbo-Q4_K_M.gguf
whisper_sha=c6e172d0074f0fa9440b88247854b50643cd4bb58b8515c797bbed16d858c7df
detector=model/silero-vad-v6.2-F32.gguf
detector_url=https://huggingface.co/handy-computer/silero-vad-v6.2-gguf/resolve/a9b2d61c20ae4ddf3644edb34969e8185a485448/silero-vad-v6.2-F32.gguf
detector_sha=0d871a800c420fdd5d1b17a3aea4296d1c39608f0ff4a9295eb76457eb1c88e6
# From 2.0 on, sherpa-onnx skips the words it does not know.
voice_library=sherpa-onnx-v1.13.8-osx-arm64-shared-lib
voice_library_url=https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.13.8/$voice_library.tar.bz2
voice_library_sha=ae77050cdae565496059d96f5ab33d77b397a0864282a4e4a26e3b3b3effb948
voice=kokoro-multi-lang-v1_0
voice_url=https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$voice.tar.bz2
voice_sha=554078e536e7f426be00f3bda601307dbc26b3baa3607af962abe61fe167c25c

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
if [[ ! -d $voice_library ]]; then
  fetch $voice_library_url $voice_library_sha $staging/voice-library.tar.bz2
  tar -xjf $staging/voice-library.tar.bz2 -C $staging && mv $staging/$voice_library . || fail "Could not unpack the voice library"
fi
if [[ $1 == voice && ! -d $voice ]]; then
  fetch $voice_url $voice_sha $staging/voice.tar.bz2
  # Without what only Chinese needs.
  tar -xjf $staging/voice.tar.bz2 -C $staging $voice/{model.onnx,voices.bin,tokens.txt,espeak-ng-data,LICENSE} &&
    mv $staging/$voice . || fail "Could not unpack the voice"
fi
print -rl -- $PWD/$library/transcribe_cpp_native/_native $PWD/$voice_library/lib
