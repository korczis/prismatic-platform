#!/bin/bash
set -Eeuo pipefail

# Fix duplicate ChartUtils export in hooks.js
cd /Users/korczis/dev/prismatic-platform/apps/prismatic_web/assets/js

# Remove the duplicate export line
sed -i.bak '/^export { ChartUtils };$/d' hooks.js
sed -i.bak '/^.*Export chart utilities for external use.*$/d' hooks.js

echo "Fixed duplicate ChartUtils export"

# Also fix duplicate export in enterprise-hooks.js if needed
sed -i.bak2 '/^export { ChartUtils };$/d' enterprise-hooks.js

echo "Cleaned up all duplicate exports"