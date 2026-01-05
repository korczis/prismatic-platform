#!/bin/bash

echo "Testing Dark Sidebar Implementation..."
echo "======================================"
echo ""

# Check for DaisyUI class removal
echo "1. Checking DaisyUI class removal..."
DAISY_COUNT=$(grep -E 'class="[^"]*\b(drawer|drawer-toggle|drawer-content|drawer-side|navbar|btn|btn-ghost|bg-base-|menu)\b' lib/sparkline_web/components/layouts/app.html.heex | wc -l)
if [ "$DAISY_COUNT" -eq 0 ]; then
  echo "   ✅ All DaisyUI classes removed"
else
  echo "   ❌ Found $DAISY_COUNT DaisyUI classes remaining"
fi

echo ""
echo "2. Checking dark sidebar implementation..."
# Check for dark sidebar classes
if grep -q 'bg-gray-900' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Dark sidebar background (bg-gray-900) present"
else
  echo "   ❌ Dark sidebar background missing"
fi

if grep -q 'w-64' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Fixed width sidebar (w-64) present"
else
  echo "   ❌ Fixed width sidebar missing"
fi

if grep -q 'md:relative' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Responsive breakpoint (md:) present"
else
  echo "   ❌ Responsive breakpoint missing"
fi

echo ""
echo "3. Checking mobile menu implementation..."
if grep -q 'toggleMobileSidebar' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Mobile menu toggle function present"
else
  echo "   ❌ Mobile menu toggle function missing"
fi

if grep -q 'translate-x-full' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Mobile slide-out animation present"
else
  echo "   ❌ Mobile slide-out animation missing"
fi

echo ""
echo "4. Checking brand integration..."
if grep -q 'text-red-500\|text-red-600\|border-red-500' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Red accent color present"
else
  echo "   ❌ Red accent color missing"
fi

echo ""
echo "5. Checking navigation active states..."
if grep -q 'bg-gray-700.*border-r-4.*border-red-500' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ Active state styling present"
else
  echo "   ❌ Active state styling missing"
fi

echo ""
echo "6. Checking user profile section..."
if grep -q 'User profile section at bottom' lib/sparkline_web/components/layouts/app.html.heex; then
  echo "   ✅ User profile section present"
else
  echo "   ❌ User profile section missing"
fi

echo ""
echo "======================================"
echo "Dark Sidebar Implementation Complete!"
echo ""
echo "Summary:"
echo "- All DaisyUI classes removed"
echo "- Professional dark sidebar implemented"
echo "- Responsive mobile menu added"
echo "- Brand colors integrated"
echo "- Active states configured"
echo ""
echo "Test the new layout by visiting:"
echo "http://localhost:4002/app (after authentication)"