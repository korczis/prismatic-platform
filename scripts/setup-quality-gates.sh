#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

echo "🔧 Setting up Quality Gates for Prismatic Platform"
echo ""

# Determine project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "📍 Project root: $PROJECT_ROOT"
echo ""

# 1. Install pre-commit hook
echo "1️⃣  Installing pre-commit hook..."
if [ -f ".githooks/pre-commit" ]; then
  cp .githooks/pre-commit .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit
  echo "✓ Pre-commit hook installed"
else
  echo "❌ .githooks/pre-commit not found"
  exit 1
fi

# 2. Create quality gates whitelist config
echo ""
echo "2️⃣  Creating quality gates whitelist configuration..."
mkdir -p config
cat > config/quality_gates_whitelist.exs << 'EOF'
# Quality Gates Whitelist Configuration
# Locations where specific patterns are allowed despite general prohibition

import Config

# Whitelisted String.to_atom locations
# Only these locations can use String.to_atom/1
config :quality_gates, :atom_whitelist, [
  ~r{^config/.*\.exs$},
  ~r{^test/support/.*\.ex$},
  ~r{^priv/repo/migrations/.*\.exs$}
]

# Whitelisted Process.sleep locations
# Only test files can use Process.sleep/1
config :quality_gates, :sleep_whitelist, [
  ~r{^test/.*_test\.exs$},
  ~r{^apps/.*/test/.*_test\.exs$}
]

# Allowed guard functions (BIFs only)
# These are the ONLY function patterns allowed in guards
config :quality_gates, :guard_whitelist, [
  # Type checks
  ~r/when is_atom\(/,
  ~r/when is_binary\(/,
  ~r/when is_bitstring\(/,
  ~r/when is_boolean\(/,
  ~r/when is_float\(/,
  ~r/when is_function\(/,
  ~r/when is_integer\(/,
  ~r/when is_list\(/,
  ~r/when is_map\(/,
  ~r/when is_number\(/,
  ~r/when is_pid\(/,
  ~r/when is_port\(/,
  ~r/when is_reference\(/,
  ~r/when is_tuple\(/,

  # Comparisons
  ~r/when .* == /,
  ~r/when .* != /,
  ~r/when .* === /,
  ~r/when .* !== /,
  ~r/when .* > /,
  ~r/when .* < /,
  ~r/when .* >= /,
  ~r/when .* <= /,

  # Size checks
  ~r/when byte_size\(/,
  ~r/when map_size\(/,
  ~r/when tuple_size\(/,

  # List operations
  ~r/when hd\(/,
  ~r/when tl\(/,

  # Membership
  ~r/when .* in \[/,
  ~r/when .* in @/
]

# TODO format requirements
config :quality_gates, :todo_format, ~r/# TODO\([A-Z]+-\d+\):.+\[priority:(low|medium|high|critical)/

# TODO limits
config :quality_gates, :todo_limits,
  per_file: 5,
  platform_wide: 50

# Quality score thresholds
config :quality_gates, :score_thresholds,
  excellent: 95,
  good: 85,
  acceptable: 75,
  poor: 60
EOF
echo "✓ Quality gates whitelist created at config/quality_gates_whitelist.exs"

# 3. Display next steps
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Quality Gates setup complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📋 What was installed:"
echo "  ✓ Pre-commit hook (.git/hooks/pre-commit)"
echo "  ✓ Whitelist configuration (config/quality_gates_whitelist.exs)"
echo ""
echo "🚀 Next steps:"
echo ""
echo "1. Test the pre-commit hook:"
echo "   git add <file>"
echo "   git commit -m 'test'"
echo ""
echo "2. Review whitelist configuration:"
echo "   cat config/quality_gates_whitelist.exs"
echo ""
echo "3. Run static analysis manually:"
echo "   # Memory safety"
echo "   grep -r 'String\.to_atom(' lib/ apps/*/lib/"
echo ""
echo "   # Timing patterns"
echo "   grep -r 'Process\.sleep\|:timer\.sleep' lib/ apps/*/lib/"
echo ""
echo "   # Guard functions"
echo "   grep -r 'when.*Decimal\.' lib/ apps/*/lib/"
echo ""
echo "   # TODO format"
echo "   grep -r '# TODO[^(]' lib/ apps/*/lib/"
echo ""
echo "4. Fix any violations found"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
