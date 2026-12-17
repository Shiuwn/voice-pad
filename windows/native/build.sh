#!/bin/bash
set -eu
cd "$(dirname "$0")"
out=$PWD
build="$PWD/../../build"
version=1.5.4
archive="$build/whisper-$version.tar.gz"
mkdir -p "$build"
cc=${MINGW_CC:-i686-w64-mingw32-gcc-posix}
cxx=${MINGW_CXX:-i686-w64-mingw32-g++-posix}
command -v "$cc" >/dev/null && command -v "$cxx" >/dev/null || {
    echo "Install MinGW-w64 i686 POSIX (gcc and g++) or set MINGW_CC and MINGW_CXX." >&2
    exit 1
}
if [ ! -f "$archive" ]; then
    curl -fLsS --retry 2 "https://codeload.github.com/ggml-org/whisper.cpp/tar.gz/refs/tags/v$version" -o "$archive.part"
    mv "$archive.part" "$archive"
fi
echo "06eed84de310fdf5408527e41e863ac3b80b8603576ba0521177464b1b341a3a  $archive" | shasum -a 256 -c -
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work" --strip-components=1
cd "$work"
flags=(-O3 -DNDEBUG -D_WIN32_WINNT=0x0601 -msse2 -mfpmath=sse -I.)
"$cc" "${flags[@]}" -std=gnu11 -include malloc.h -c ggml.c ggml-alloc.c ggml-backend.c ggml-quants.c
"$cxx" "${flags[@]}" -std=c++17 -static -municode -s -Wl,--no-insert-timestamp -o "$out/worker.exe" "$out/worker.cpp" whisper.cpp ./*.o
# Use the same baseline for the decoder; accelerate tensor math on newer CPUs.
"$cc" "${flags[@]}" -mavx2 -mfma -mf16c -std=gnu11 -include malloc.h -c ggml.c ggml-quants.c
"$cxx" "${flags[@]}" -std=c++17 -static -municode -s -Wl,--no-insert-timestamp -o "$out/worker-avx.exe" "$out/worker.cpp" whisper.cpp ./*.o
