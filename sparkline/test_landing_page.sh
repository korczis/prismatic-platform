#!/bin/bash

echo "Testing Landing Page Implementation"
echo "===================================="

# Wait for server to start
echo "Waiting for server to start..."
sleep 5

# Test 1: Check if landing page loads without overlay
echo ""
echo "Test 1: Landing page without overlay"
curl -s "http://localhost:4000/" | grep -q "Know before you post" && echo "✅ Landing page loads" || echo "❌ Landing page failed"

# Test 2: Check if overlay parameter works
echo ""
echo "Test 2: Landing page with overlay parameter"
curl -s "http://localhost:4000/?overlay=1" | grep -q "reference-landing.png" && echo "✅ Overlay parameter works" || echo "❌ Overlay parameter failed"

# Test 3: Check for brand color
echo ""
echo "Test 3: Brand color implementation"
curl -s "http://localhost:4000/" | grep -q "#E10600" && echo "✅ Brand color #E10600 found" || echo "❌ Brand color missing"

# Test 4: Check for pricing section
echo ""
echo "Test 4: Pricing section"
curl -s "http://localhost:4000/" | grep -q "Simple pricing" && echo "✅ Pricing section present" || echo "❌ Pricing section missing"

# Test 5: Check for How it works section
echo ""
echo "Test 5: How it works section"
curl -s "http://localhost:4000/" | grep -q "How it works" && echo "✅ How it works section present" || echo "❌ How it works section missing"

echo ""
echo "===================================="
echo "Testing complete"
echo ""
echo "To manually test the overlay:"
echo "1. Open http://localhost:4000/ (normal view)"
echo "2. Open http://localhost:4000/?overlay=1 (with overlay)"
echo "3. Replace priv/static/images/reference-landing.png with your actual reference image"