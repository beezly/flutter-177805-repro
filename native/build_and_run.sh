#!/bin/sh -e
# Builds native/vkbench.cc for Android arm64 and runs it on a device.
#
# It allocates each host-visible Vulkan memory type, maps it, and times a
# 4000x3000 Display P3 -> sRGB skcms conversion done
#   (a) in place in the mapped memory (what SkJpegCodec does for RGBA8888
#       output when decoding into Impeller's ImpellerAllocator buffer), and
#   (b) from a heap scratch row into the mapped memory (write-only).
#
# Usage: native/build_and_run.sh <adb-device-id>
# Requires ANDROID_NDK_HOME (or the latest NDK under ~/Library/Android/sdk/ndk).
cd "$(dirname "$0")"
DEVICE="$1"
# Skia revision pinned by Flutter 3.50.2 (DEPS: skia_revision).
SKIA_REV=0e5d8d1be81b22f5529a41cf4810dd89b63527ba
NDK="${ANDROID_NDK_HOME:-$(ls -d "$HOME"/Library/Android/sdk/ndk/* | sort -V | tail -1)}"
CXX=$(ls "$NDK"/toolchains/llvm/prebuilt/*/bin/aarch64-linux-android29-clang++ | head -1)

mkdir -p build/skcms/src
for f in skcms.cc skcms.h src/skcms_internals.h src/skcms_public.h \
         src/skcms_Transform.h src/skcms_TransformBaseline.cc src/Transform_inl.h; do
  [ -f "build/skcms/$f" ] || curl -sf \
    "https://skia.googlesource.com/skia/+/$SKIA_REV/modules/skcms/$f?format=TEXT" \
    | base64 -d > "build/skcms/$f"
done

"$CXX" -std=c++17 -O2 -static-libstdc++ -Ibuild/skcms vkbench.cc \
  build/skcms/skcms.cc build/skcms/src/skcms_TransformBaseline.cc \
  -lvulkan -o build/vkbench

# Same Display P3 profile as the test images (macOS ColorSync), or extract it.
ICC="/System/Library/ColorSync/Profiles/Display P3.icc"
if [ ! -f "$ICC" ]; then
  exiftool -b -ICC_Profile ../assets/4000x3000_display_p3_profile.jpg > build/p3.icc
  ICC=build/p3.icc
fi
adb -s "$DEVICE" push build/vkbench /data/local/tmp/vkbench >/dev/null
adb -s "$DEVICE" push "$ICC" /data/local/tmp/p3.icc >/dev/null
adb -s "$DEVICE" shell 'cd /data/local/tmp && chmod +x vkbench && ./vkbench p3.icc'
