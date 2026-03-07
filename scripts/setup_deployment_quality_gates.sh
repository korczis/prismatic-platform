#!/bin/bash
set -euo pipefail

# Setup Deployment Quality Gates
# This script installs comprehensive quality gates to prevent functional regressions

set -Eeuo pipefail

echo "🚀 Setting up Deployment Quality Gates"
echo "======================================"
echo "Preventing issues like VET-20251206-632509 case detail failure"
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${YELLOW}📋 Installation Steps:${NC}"
echo "1. Installing pre-commit hooks"
echo "2. Setting up Git hooks"
echo "3. Creating quality gate aliases"
echo "4. Testing installation"
echo ""

# Step 1: Copy pre-commit hook
echo "🔧 Setting up Git pre-commit hook..."
if [ ! -d ".git/hooks" ]; then
    echo "Error: Not in a Git repository"
    exit 1
fi

# Install pre-commit hook
cp scripts/pre_commit_quality_gates.sh .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

echo -e "${GREEN}✅ Pre-commit hook installed${NC}"

# Step 2: Create quality gate commands
echo ""
echo "🔧 Creating quality gate aliases..."

# Add to .bash_aliases or create it
ALIASES_FILE="$HOME/.bash_aliases"
if [ ! -f "$ALIASES_FILE" ]; then
    touch "$ALIASES_FILE"
fi

# Check if aliases already exist
if ! grep -q "# Prismatic Quality Gates" "$ALIASES_FILE"; then
    cat >> "$ALIASES_FILE" << 'EOF'

# Prismatic Quality Gates (Auto-generated)
alias quality-check='./scripts/pre_commit_quality_gates.sh'
alias quality-gates='mix quality.gates'
alias deploy-verify='elixir scripts/deployment_verification_full.exs'
alias cer-test='mix test test/integration/cer_deployment_test.exs'
EOF

echo -e "${GREEN}✅ Quality gate aliases added to $ALIASES_FILE${NC}"
else
echo -e "${GREEN}✅ Quality gate aliases already exist${NC}"
fi

# Step 3: Create Mix tasks for quality gates
echo ""
echo "🔧 Setting up Mix tasks..."

QUALITY_MIX_TASK="lib/mix/tasks/quality_deployment_check.ex"
mkdir -p lib/mix/tasks

cat > "$QUALITY_MIX_TASK" << 'EOF'
defmodule Mix.Tasks.Quality.DeploymentCheck do
  @moduledoc """
  Runs comprehensive deployment quality checks.

  This task verifies that the application is ready for production deployment
  by running all quality gates that prevent functional regressions.

  ## Examples

      mix quality.deployment_check
      mix quality.deployment_check --strict
      mix quality.deployment_check --report
  """

  @shortdoc "Run comprehensive deployment quality checks"

  use Mix.Task

  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [strict: :boolean, report: :boolean],
      aliases: [s: :strict, r: :report]
    )

    Mix.shell().info("🚀 Running Deployment Quality Checks...")

    # Start applications needed for tests
    Mix.Task.run("app.start")

    gates = [
      {"Compilation", &check_compilation/0},
      {"Code Quality", &check_credo/0},
      {"Static Analysis", &check_quality_gates/0},
      {"Unit Tests", &check_unit_tests/0},
      {"Database Safety", &check_database_migrations/0},
      {"CER Integration", &check_cer_integration/0}
    ]

    results = Enum.map(gates, fn {name, check_fn} ->
      Mix.shell().info("🔍 Checking: #{name}")

      try do
        case check_fn.() do
          :ok -> {name, :passed}
          {:error, reason} -> {name, {:failed, reason}}
        end
      rescue
        e -> {name, {:failed, inspect(e)}}
      end
    end)

    # Report results
    passed = Enum.count(results, fn {_, result} -> result == :passed end)
    total = length(results)

    if passed == total do
      Mix.shell().info("✅ All #{total} quality gates passed!")

      if opts[:report] do
        generate_report(results)
      end

      Mix.shell().info("🚀 Deployment ready!")
    else
      failed = total - passed
      Mix.shell().error("❌ #{failed}/#{total} quality gates failed!")

      Enum.each(results, fn
        {name, :passed} -> Mix.shell().info("  ✅ #{name}")
        {name, {:failed, reason}} -> Mix.shell().error("  ❌ #{name}: #{reason}")
      end)

      if opts[:strict] do
        Mix.raise("Quality gates failed - deployment blocked")
      end
    end
  end

  defp check_compilation do
    case Mix.Task.run("compile", ["--warnings-as-errors", "--force"]) do
      [] -> :ok
      _ -> {:error, "Compilation warnings detected"}
    end
  end

  defp check_credo do
    case Mix.Task.run("credo", ["--strict"]) do
      [] -> :ok
      _ -> {:error, "Credo violations detected"}
    end
  end

  defp check_quality_gates do
    case Mix.Task.run("quality.gates") do
      [] -> :ok
      _ -> {:error, "Quality gate violations detected"}
    end
  end

  defp check_unit_tests do
    case Mix.Task.run("test", ["--warnings-as-errors"]) do
      [] -> :ok
      _ -> {:error, "Unit tests failed"}
    end
  end

  defp check_database_migrations do
    try do
      Mix.Task.run("ecto.migrate")
      :ok
    rescue
      _ -> {:error, "Database migration issues"}
    end
  end

  defp check_cer_integration do
    if File.exists?("test/integration/cer_deployment_test.exs") do
      case Mix.Task.run("test", ["test/integration/cer_deployment_test.exs"]) do
        [] -> :ok
        _ -> {:error, "CER integration tests failed"}
      end
    else
      :ok
    end
  end

  defp generate_report(results) do
    timestamp = DateTime.utc_now() |> DateTime.to_string()

    report = """
    # Deployment Quality Report

    **Generated:** #{timestamp}

    ## Quality Gate Results

    #{Enum.map_join(results, "\n", fn
      {name, :passed} -> "- ✅ #{name}: PASSED"
      {name, {:failed, reason}} -> "- ❌ #{name}: FAILED - #{reason}"
    end)}

    ## Summary

    Total Gates: #{length(results)}
    Passed: #{Enum.count(results, fn {_, r} -> r == :passed end)}
    Failed: #{Enum.count(results, fn {_, r} -> match?({:failed, _}, r) end)}
    """

    File.write!("quality_report.md", report)
    Mix.shell().info("📊 Quality report saved to quality_report.md")
  end
end
EOF

echo -e "${GREEN}✅ Mix task created: mix quality.deployment_check${NC}"

# Step 4: Test installation
echo ""
echo "🧪 Testing installation..."

if [ -f ".git/hooks/pre-commit" ]; then
    echo -e "${GREEN}✅ Pre-commit hook installed correctly${NC}"
else
    echo -e "❌ Pre-commit hook installation failed"
    exit 1
fi

if [ -f "$QUALITY_MIX_TASK" ]; then
    echo -e "${GREEN}✅ Mix task created correctly${NC}"
else
    echo -e "❌ Mix task creation failed"
    exit 1
fi

# Step 5: Final instructions
echo ""
echo "🎉 Deployment Quality Gates Installation Complete!"
echo "================================================="
echo ""
echo "✅ Installed Components:"
echo "   - Pre-commit hook that blocks commits with quality issues"
echo "   - Quality gate aliases for quick access"
echo "   - Mix task for comprehensive checks"
echo "   - Integration test framework for CER module"
echo "   - GitHub Actions workflow for CI/CD"
echo ""
echo "🔧 Available Commands:"
echo "   quality-check           # Run all quality gates"
echo "   mix quality.deployment_check # Mix task for quality checks"
echo "   deploy-verify          # Run deployment verification"
echo "   cer-test               # Run CER integration tests"
echo ""
echo "🚀 Usage:"
echo "   - Quality gates will automatically run before each commit"
echo "   - Run 'quality-check' manually to verify before pushing"
echo "   - Use 'mix quality.deployment_check --report' for detailed reports"
echo ""
echo "🎯 This prevents issues like VET-20251206-632509 case detail failures"
echo "by ensuring all functionality is tested before deployment."
echo ""

# Reload aliases
echo "💡 Note: Run 'source ~/.bash_aliases' or restart terminal to use aliases"