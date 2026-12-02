#!/bin/sh
# llama.cpp's llama-server for ARMv7 (32-bit ARM, hard-float, NEON, VFPv4), built on Linux x86_64
# with Zig as the cross compiler (static musl, no NDK needed). Same tag as build-llama.sh.
# Output: dist-armv7/llama-server-armv7 (stripped at link time, ~11 MB)
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
TAG=v0.8.0
work=${WORK:-$HOME/armv7}
PY=${PY:-python3}
mkdir -p "$work" && cd "$work"
[ -x venv/bin/python ] || { "$PY" -m venv venv && venv/bin/pip install -q ziglang cmake ninja; }
cat > zcc <<EOS
#!/bin/sh
exec "$work/venv/bin/python" -m ziglang cc -target arm-linux-musleabihf -mcpu=cortex_a7 -static "\$@"
EOS
cat > zcxx <<EOS
#!/bin/sh
exec "$work/venv/bin/python" -m ziglang c++ -target arm-linux-musleabihf -mcpu=cortex_a7 -static "\$@"
EOS
chmod +x zcc zcxx
cat > toolchain.cmake <<EOS
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR armv7)
set(CMAKE_C_COMPILER $work/zcc)
set(CMAKE_CXX_COMPILER $work/zcxx)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE NEVER)
EOS
[ -d llama.cpp ] || git clone -q --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp.git llama.cpp
git -C llama.cpp checkout -q "$TAG"
venv/bin/cmake -S llama.cpp -B build-armv7 -G "Unix Makefiles" -DCMAKE_TOOLCHAIN_FILE="$work/toolchain.cmake" \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
    -DLLAMA_CURL=OFF -DLLAMA_OPENSSL=OFF -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF -DGGML_LLAMAFILE=OFF \
    -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_SERVER=ON \
    -DCMAKE_EXE_LINKER_FLAGS="-static -s" \
    -DCMAKE_C_FLAGS="-DSUBPROCESS_HAVE_CWD=0" -DCMAKE_CXX_FLAGS="-DSUBPROCESS_HAVE_CWD=0" >/dev/null
venv/bin/cmake --build build-armv7 --target llama-server -j "$(nproc)" >/dev/null
mkdir -p "$here/dist-armv7"
cp build-armv7/bin/llama-server "$here/dist-armv7/llama-server-armv7"
readelf -h "$here/dist-armv7/llama-server-armv7" | grep -E 'Machine|Flags'
sha256sum "$here/dist-armv7/llama-server-armv7"
