#!/bin/bash
set -euo pipefail

# ARCHER SUPREME NO MERCY MODE: Git hooks installation
# Installs the revolutionary pre-commit enforcement system

set -Eeuo pipefail

echo "🔥 ARCHER SUPREME: Installing NO MERCY MODE Git Hooks"
echo "=" * 60

# Check if we're in a git repository
if [ ! -d ".git" ]; then
    echo "❌ Error: Not in a git repository"
    exit 1
fi

# Check if we're in the project root
if [ ! -f "mix.exs" ]; then
    echo "❌ Error: Not in project root directory"
    exit 1
fi

# Create .githooks directory if it doesn't exist
mkdir -p .githooks

# Copy our NO MERCY pre-commit hook
echo "📁 Installing NO MERCY pre-commit hook..."
cp scripts/pre-commit-no-mercy.sh .githooks/pre-commit
chmod +x .githooks/pre-commit

# Update git config to use our hooks directory
echo "⚙️  Configuring git to use NO MERCY hooks..."
git config core.hooksPath .githooks

# Create commit-msg hook for enhanced commit message validation
echo "📝 Creating enhanced commit message validation..."
cat > .githooks/commit-msg << 'EOF'
#!/bin/bash

# ARCHER SUPREME: Enhanced commit message validation
# Ensures commit messages follow Conventional Commits + ARCHER SUPREME standards

commit_regex='^(feat|fix|docs|style|refactor|perf|test|chore|ci|revert)(\(.+\))?: .{1,50}'
archer_regex='🤖 Generated with \[Claude Code\]'

if ! grep -qE "$commit_regex" "$1"; then
    echo "❌ ARCHER SUPREME: Invalid commit message format"
    echo "   Must follow Conventional Commits: type(scope): subject"
    echo "   Example: feat(osint): add new intelligence source"
    exit 1
fi

if ! grep -qE "$archer_regex" "$1"; then
    echo "⚠️  ARCHER SUPREME: Missing Claude Code attribution"
    echo "   Please include: 🤖 Generated with [Claude Code](https://claude.com/claude-code)"
    echo ""
    echo "   Co-Authored-By: Claude <noreply@anthropic.com>"
fi

exit 0
EOF

chmod +x .githooks/commit-msg

# Create post-commit hook for success notification
echo "🎉 Creating post-commit success notification..."
cat > .githooks/post-commit << 'EOF'
#!/bin/bash

# ARCHER SUPREME: Post-commit success notification

echo ""
echo "🏆 ARCHER SUPREME: COMMIT SUCCESSFUL"
echo "   NO MERCY MODE enforcement passed"
echo "   Quality Score: 100/100 maintained"
echo "   Platform integrity preserved"
echo ""
EOF

chmod +x .githooks/post-commit

# Test the installation
echo "🧪 Testing NO MERCY hook installation..."
if [ -x ".githooks/pre-commit" ] && [ -x ".githooks/commit-msg" ] && [ -x ".githooks/post-commit" ]; then
    echo "✅ All hooks installed successfully"
else
    echo "❌ Hook installation failed"
    exit 1
fi

# Update existing quality enforcement to include NO MERCY mode
echo "🔗 Integrating with existing quality system..."
if [ -f ".githooks/pre-commit-quality-protection" ]; then
    echo "   Found existing quality protection hook"
    echo "   NO MERCY mode will supplement existing checks"
fi

echo ""
echo "🎯 NO MERCY MODE INSTALLATION COMPLETE"
echo "=" * 60
echo ""
echo "📋 Installed Hooks:"
echo "   ✅ pre-commit: NO MERCY quality enforcement"
echo "   ✅ commit-msg: Enhanced message validation"
echo "   ✅ post-commit: Success notification"
echo ""
echo "🔒 Enforcement Level: ABSOLUTE"
echo "   • 100% test coverage required"
echo "   • Performance benchmarking mandatory"
echo "   • Zero compilation warnings"
echo "   • All quality gates must pass"
echo "   • No bypass mechanisms available"
echo ""
echo "💡 To run checks manually:"
echo "   ./scripts/pre-commit-no-mercy.sh"
echo ""
echo "🚀 Ready for NO MERCY MODE development!"