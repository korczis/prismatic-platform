#!/bin/bash
set -Eeuo pipefail

echo "=== Testing Kernel ==="
cd /Users/korczis/dev/prismatic-platform
mix test apps/prismatic_kernel/test/prismatic_kernel/core/kernel_test.exs --trace --seed 0 --max-failures 5
