#!/bin/bash

# Elegant UI Comparison Script
# Supreme Command Utility for Design Evaluation

echo "====================================="
echo "🎨 ELEGANT UI DESIGN COMPARISON"
echo "====================================="
echo ""
echo "Opening both designs for comparison:"
echo ""

# Check if server is running
if ! curl -s http://localhost:4002 > /dev/null 2>&1; then
    echo "⚠️  Phoenix server not running on port 4002"
    echo "Starting server..."
    mix phx.server &
    sleep 5
fi

echo "✅ Original Design:"
echo "   http://localhost:4002/"
echo ""
echo "✅ Elegant Design (NEW):"
echo "   http://localhost:4002/elegant"
echo ""
echo "====================================="
echo "Design Comparison Points:"
echo ""
echo "1. Typography Scale"
echo "   - Original: 5xl headlines"
echo "   - Elegant: 7xl headlines with gradient accents"
echo ""
echo "2. Visual Hierarchy"
echo "   - Original: Basic spacing"
echo "   - Elegant: Premium spacing with golden ratios"
echo ""
echo "3. Interaction Design"
echo "   - Original: Simple hover states"
echo "   - Elegant: Animated underlines, shadow transitions"
echo ""
echo "4. Color Usage"
echo "   - Original: Flat colors"
echo "   - Elegant: Strategic gradients, sophisticated palette"
echo ""
echo "5. Component Polish"
echo "   - Original: Functional cards"
echo "   - Elegant: Elevated cards with hover transforms"
echo ""
echo "====================================="
echo "Opening in default browser..."

# Open both URLs in browser
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS
    open "http://localhost:4002/"
    sleep 1
    open "http://localhost:4002/elegant"
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    # Linux
    xdg-open "http://localhost:4002/" &
    sleep 1
    xdg-open "http://localhost:4002/elegant" &
fi

echo ""
echo "✨ Designs opened for comparison!"
echo "📖 Full documentation: docs/ELEGANT_UI_DESIGN_DOCUMENTATION.md"
echo ""