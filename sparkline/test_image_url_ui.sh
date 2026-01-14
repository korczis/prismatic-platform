#!/bin/bash
# test_image_url_ui.sh - Test the new image URL UI works correctly

set -e

echo "=== Testing Image URL UI ==="
echo ""

echo "1. Starting Phoenix server..."
echo "2. Navigate to http://localhost:4000"
echo "3. Test checklist:"
echo ""
echo "✅ Enter some content text"
echo "✅ Leave image URL empty - should analyze text only"
echo "✅ Add valid image URL (e.g., https://example.com/image.jpg)"
echo "✅ Clear and retry with invalid URL - should show validation error"
echo "✅ Test with both text AND image URL - should process both"
echo ""
echo "Starting server now..."

iex -S mix phx.server