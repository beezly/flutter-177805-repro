#!/bin/sh -e
# Generates the test images. Requires ffmpeg, exiftool and libwebp tools (macOS for the ICC files).
# Every variant of a given size has byte-identical JPEG scan data; only the embedded
# ICC profile differs, so any decode-time difference is due to colour management.
cd "$(dirname "$0")/../assets"
ICC=/System/Library/ColorSync/Profiles
for size in 4000x3000 1000x750; do
  rm -f "${size}"_*.jpg "${size}"_*.webp
  ffmpeg -v error -y -f lavfi -i "mandelbrot=s=${size}:end_pts=1,noise=alls=15:allf=u" \
    -frames:v 1 -q:v 2 -pix_fmt yuvj420p "base_${size}.jpg"
  cp "base_${size}.jpg" "${size}_no_profile.jpg"
  exiftool -q -o "${size}_srgb_profile.jpg" "-ICC_Profile<=$ICC/sRGB Profile.icc" "base_${size}.jpg"
  exiftool -q -o "${size}_display_p3_profile.jpg" "-ICC_Profile<=$ICC/Display P3.icc" "base_${size}.jpg"
  # WebP pair: one lossy bitstream, with and without a Display P3 ICC chunk.
  cwebp -quiet -q 90 "${size}_no_profile.jpg" -o "${size}_no_profile.webp"
  webpmux -set icc "$ICC/Display P3.icc" "${size}_no_profile.webp" \
    -o "${size}_display_p3_profile.webp"
  rm "base_${size}.jpg"
done
ls -l
