#!/bin/bash
set -Eeuo pipefail

# Replace the original landing_live.ex with the enhanced version
cp apps/prismatic_web/lib/prismatic_web/live/landing_live.ex apps/prismatic_web/lib/prismatic_web/live/landing_live_original_backup.ex
cp apps/prismatic_web/lib/prismatic_web/live/landing_live_new.ex apps/prismatic_web/lib/prismatic_web/live/landing_live.ex

# Clean up temporary files
rm apps/prismatic_web/lib/prismatic_web/live/landing_live_new.ex
rm apps/prismatic_web/lib/prismatic_web/live/landing_live_enhanced.ex
rm apps/prismatic_web/lib/prismatic_web/live/landing_live_backup.ex

echo "Landing page enhanced successfully!"