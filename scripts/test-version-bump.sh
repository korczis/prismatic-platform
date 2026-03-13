#!/bin/bash
# Test script for version bump functionality

set -euo pipefail

echo "🧪 Testing Prismatic Version Management System"
echo "============================================="

# Save current version
echo "💾 Saving current state..."
ORIGINAL_VERSION=$(grep 'version: ' mix.exs | head -1)
cp mix.exs mix.exs.backup

echo ""
echo "📊 Current version status:"
mix version current

echo ""
echo "🔧 Testing patch bump..."
mix version bump patch
echo "After patch bump:"
mix version current

echo ""
echo "🔧 Testing minor bump..."
mix version bump minor
echo "After minor bump:"
mix version current

echo ""
echo "🔧 Testing major bump..."
mix version bump major
echo "After major bump:"
mix version current

echo ""
echo "🔍 Testing auto-detection..."
mix version auto

echo ""
echo "♻️  Restoring original version..."
mv mix.exs.backup mix.exs
echo "Restored to:"
mix version current

echo ""
echo "✅ All tests completed successfully!"
echo ""
echo "💡 Usage examples:"
echo "  mix version current                    # Show current version"
echo "  mix version bump patch                 # Bump patch version"
echo "  mix version bump patch && mix version commit  # Bump and commit"
echo "  mix version auto                       # Auto-bump based on git commits"