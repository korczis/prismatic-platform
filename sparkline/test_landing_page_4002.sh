#!/bin/bash

echo "Testing Landing Page Implementation on Port 4002"
echo "================================================="

# Test 1: Check if landing page loads without overlay
echo ""
echo "Test 1: Landing page without overlay"
curl -s "http://localhost:4002/" | grep -q "Know before you post" && echo "✅ Landing page loads" || echo "❌ Landing page failed"

# Test 2: Check if overlay parameter works
echo ""
echo "Test 2: Landing page with overlay parameter"
curl -s "http://localhost:4002/?overlay=1" | grep -q "reference-landing.png" && echo "✅ Overlay parameter works" || echo "❌ Overlay parameter failed"

# Test 3: Check for brand color
echo ""
echo "Test 3: Brand color implementation"
curl -s "http://localhost:4002/" | grep -q "#E10600" && echo "✅ Brand color #E10600 found" || echo "❌ Brand color missing"

# Test 4: Check for pricing section
echo ""
echo "Test 4: Pricing section"
curl -s "http://localhost:4002/" | grep -q "Simple pricing" && echo "✅ Pricing section present" || echo "❌ Pricing section missing"

# Test 5: Check for How it works section
echo ""
echo "Test 5: How it works section"
curl -s "http://localhost:4002/" | grep -q "How it works" && echo "✅ How it works section present" || echo "❌ How it works section missing"

# Test 6: Check for all three pricing cards
echo ""
echo "Test 6: Pricing cards"
curl -s "http://localhost:4002/" | grep -q "Free" && echo "✅ Free plan present" || echo "❌ Free plan missing"
curl -s "http://localhost:4002/" | grep -q "Starter" && echo "✅ Starter plan present" || echo "❌ Starter plan missing"
curl -s "http://localhost:4002/" | grep -q "Pro" && echo "✅ Pro plan present" || echo "❌ Pro plan missing"
curl -s "http://localhost:4002/" | grep -q "Most Popular" && echo "✅ Most Popular badge present" || echo "❌ Most Popular badge missing"

# Test 7: Check for navigation elements
echo ""
echo "Test 7: Navigation elements"
curl -s "http://localhost:4002/" | grep -q "Sign up" && echo "✅ Sign up button present" || echo "❌ Sign up button missing"
curl -s "http://localhost:4002/" | grep -q "Log in" && echo "✅ Log in link present" || echo "❌ Log in link missing"

# Test 8: Check for precise measurements
echo ""
echo "Test 8: Precise styling"
curl -s "http://localhost:4002/" | grep -q "text-\[72px\]" && echo "✅ Large heading size (72px) applied" || echo "❌ Large heading size missing"
curl -s "http://localhost:4002/" | grep -q "max-w-\[1280px\]" && echo "✅ Container max-width applied" || echo "❌ Container max-width missing"

echo ""
echo "================================================="
echo "Testing complete"
echo ""
echo "To manually test the overlay and pixel-perfect alignment:"
echo "1. Open http://localhost:4002/ (normal view)"
echo "2. Open http://localhost:4002/?overlay=1 (with 35% opacity overlay)"
echo "3. Replace priv/static/images/reference-landing.png with your actual reference image"
echo "4. Use the overlay to align elements precisely with your design"