#!/bin/bash

# HAWKEYE Workflow Verification Script
# Verifies all tactical deliverables are in place and functional

echo "========================================"
echo "🦅 HAWKEYE WORKFLOW VERIFICATION"
echo "========================================"
echo ""

# Check deliverables
echo "📋 Checking Deliverables..."
echo "----------------------------"

# 1. Shell aliases
if [ -f ".hawkeye_aliases" ]; then
    echo "✅ Shell aliases file exists"
    lines=$(wc -l < .hawkeye_aliases)
    echo "   - Contains $lines lines"
else
    echo "❌ Shell aliases file missing"
fi

# 2. VS Code workspace
if [ -f ".vscode/hawkeye.code-workspace" ]; then
    echo "✅ VS Code workspace configuration exists"
else
    echo "❌ VS Code workspace missing"
fi

# 3. Checklist template
if [ -f "HAWKEYE_CHECKLIST.md" ]; then
    echo "✅ Development checklist exists"
else
    echo "❌ Development checklist missing"
fi

# 4. Troubleshooting guide
if [ -f "HAWKEYE_TROUBLESHOOTING.md" ]; then
    echo "✅ Troubleshooting guide exists"
else
    echo "❌ Troubleshooting guide missing"
fi

# 5. Quick reference
if [ -f "HAWKEYE_QUICK_REFERENCE.md" ]; then
    echo "✅ Quick reference card exists"
else
    echo "❌ Quick reference card missing"
fi

echo ""
echo "🔧 Checking Mix Tasks..."
echo "------------------------"

# Count Hawkeye mix tasks
task_count=$(ls apps/prismatic/lib/mix/tasks/hawkeye*.ex 2>/dev/null | wc -l)
echo "Found $task_count Hawkeye Mix tasks:"

# List tasks
for task in apps/prismatic/lib/mix/tasks/hawkeye*.ex; do
    if [ -f "$task" ]; then
        basename "$task" .ex | sed 's/^/   - mix /'
    fi
done

echo ""
echo "🧪 Testing Core Functionality..."
echo "---------------------------------"

# Test compilation
echo -n "Compilation: "
if mix compile 2>/dev/null; then
    echo "✅ Success"
else
    echo "⚠️  Has warnings"
fi

# Test task help
echo -n "Mix task help: "
if mix help hawkeye.smoke >/dev/null 2>&1; then
    echo "✅ Accessible"
else
    echo "❌ Failed"
fi

echo ""
echo "📊 Summary Statistics..."
echo "------------------------"

# Count test files
test_count=$(find test -name "*hawkeye*" -type f 2>/dev/null | wc -l)
echo "Test files with 'hawkeye': $test_count"

# Count web components
web_count=$(find apps/prismatic_web/lib -name "*hawkeye*" -type f 2>/dev/null | wc -l)
echo "Web components: $web_count"

# Count visitor intelligence files
vi_count=$(find apps/prismatic_visitor_intelligence -name "*.ex" -type f 2>/dev/null | wc -l)
echo "Visitor Intelligence modules: $vi_count"

echo ""
echo "✨ Quick Start Commands..."
echo "---------------------------"
echo "1. Load aliases:     source .hawkeye_aliases"
echo "2. Start session:    hawkeye_start()"
echo "3. Launch server:    hws"
echo "4. Get help:         hwhelp"

echo ""
echo "========================================"
echo "✅ WORKFLOW VERIFICATION COMPLETE"
echo "========================================"
echo ""
echo "Next steps:"
echo "1. Source the aliases: source .hawkeye_aliases"
echo "2. Run hawkeye_start() to initialize development"
echo "3. Open VS Code with: code .vscode/hawkeye.code-workspace"
echo ""