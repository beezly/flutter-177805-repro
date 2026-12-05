#!/bin/sh -e
# Usage: tool/run_benchmark.sh <device-id>
# Runs the decode benchmark in profile mode with Impeller on, then off
# (toggled via the io.flutter.embedding.android.EnableImpeller manifest flag).
cd "$(dirname "$0")/.."
DEVICE="$1"
mkdir -p results
for impeller in true false; do
  echo "=== EnableImpeller=$impeller ==="
  ENABLE_IMPELLER=$impeller flutter drive --profile -d "$DEVICE" \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/decode_benchmark_test.dart \
    | tee "results/impeller-$impeller.log"
done
