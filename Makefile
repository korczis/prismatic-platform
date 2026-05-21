# Prismatic Platform - Mycelial Orchestration Makefile
# Author: Tomas Korcak (korczis)
# Purpose: Parallel Claude instance execution for analytics and orchestration

.PHONY: help clean deps test server snapshot orchestrate all-parallel status

# Default target
help:
	@echo "🏗️  Prismatic Platform - Mycelial Orchestration"
	@echo ""
	@echo "📊 Analytics & Orchestration Commands:"
	@echo "  make snapshot     - Run parallel analytics snapshot (read-only)"
	@echo "  make orchestrate  - Run main orchestration plan (mutative)"
	@echo "  make all-parallel - Run both instances in parallel"
	@echo "  make status       - Check orchestration status"
	@echo ""
	@echo "🧪 Development Commands:"
	@echo "  make deps         - Install dependencies"
	@echo "  make test         - Run test suite"
	@echo "  make server       - Start Phoenix server"
	@echo "  make clean        - Clean build artifacts"
	@echo ""
	@echo "🔍 Monitor Commands:"
	@echo "  make monitor      - Monitor both processes"
	@echo "  make dashboard    - Open analytics dashboard"

# Parallel Analytics Snapshot (Read-only)
snapshot:
	@echo "📊 Starting Mycelial Analytics Snapshot..."
	@echo "Mode: Observatory (Read-only)"
	@echo "Output: .prismatic/output/mycelial_analytics_snapshot/"
	@mkdir -p .prismatic/output/mycelial_analytics_snapshot
	@claude run .claude/anssamble/mycelial_analytics_snapshot.claude > .prismatic/output/mycelial_analytics_snapshot/snapshot.md
	@echo "✅ Analytics snapshot completed: .prismatic/output/mycelial_analytics_snapshot/snapshot.md"

# Main Orchestration Plan (Mutative)
orchestrate:
	@echo "🧠 Starting Mycelial Unlock Plan..."
	@echo "Mode: Strategic Orchestration (Mutative)"
	@echo "Output: .prismatic/output/mycelial_unlock_plan/"
	@mkdir -p .prismatic/output/mycelial_unlock_plan
	@claude run .claude/anssamble/mycelial_unlock_plan.claude
	@echo "✅ Orchestration plan completed"

# Run both instances in parallel (tmux-based)
all-parallel:
	@echo "🚀 Launching parallel Claude instances..."
	@tmux new-session -d -s prismatic-analytics 'make snapshot'
	@tmux new-session -d -s prismatic-orchestration 'make orchestrate'
	@echo "✅ Both instances launched:"
	@echo "  📊 Analytics: tmux attach -t prismatic-analytics"
	@echo "  🧠 Orchestration: tmux attach -t prismatic-orchestration"
	@echo ""
	@echo "Monitor progress: make monitor"

# Monitor both processes
monitor:
	@echo "🔍 Monitoring Mycelial Processes..."
	@echo ""
	@echo "📊 Analytics Session Status:"
	@tmux list-sessions -F "#{session_name}: #{session_windows}" | grep analytics || echo "Not running"
	@echo ""
	@echo "🧠 Orchestration Session Status:"
	@tmux list-sessions -F "#{session_name}: #{session_windows}" | grep orchestration || echo "Not running"
	@echo ""
	@echo "📈 Recent Output Files:"
	@ls -la .prismatic/output/*/  2>/dev/null || echo "No output files yet"

# Check orchestration status
status:
	@echo "📋 Mycelial Orchestration Status"
	@echo ""
	@echo "🧠 Orchestration Files:"
	@ls -la .prismatic/output/mycelial_unlock_plan/ 2>/dev/null || echo "No orchestration output"
	@echo ""
	@echo "📊 Analytics Files:"
	@ls -la .prismatic/output/mycelial_analytics_snapshot/ 2>/dev/null || echo "No analytics output"
	@echo ""
	@echo "⏰ Latest Completion Reports:"
	@find .prismatic/output -name "*completion_report.md" -exec basename {} \; 2>/dev/null | sort | tail -5 || echo "No completion reports"

# Open analytics dashboard
dashboard:
	@echo "🚀 Opening Analytics Dashboard..."
	@if [ -f .prismatic/output/mycelial_analytics_snapshot/snapshot.md ]; then \
		cat .prismatic/output/mycelial_analytics_snapshot/snapshot.md; \
	else \
		echo "❌ No analytics snapshot found. Run: make snapshot"; \
	fi

# Development commands
deps:
	@echo "📦 Installing dependencies..."
	@mix deps.get

test:
	@echo "🧪 Running test suite..."
	@mix test

server:
	@echo "🚀 Starting Phoenix server..."
	@mix phx.server

clean:
	@echo "🧹 Cleaning build artifacts..."
	@mix clean
	@rm -rf _build deps
	@echo "✅ Clean completed"

# Kill tmux sessions
kill-sessions:
	@echo "🛑 Stopping all mycelial sessions..."
	@tmux kill-session -t prismatic-analytics 2>/dev/null || true
	@tmux kill-session -t prismatic-orchestration 2>/dev/null || true
	@echo "✅ All sessions stopped"

# Quick validation
validate:
	@echo "✅ Validating Mycelial Setup..."
	@echo "📁 Checking orchestration script:"
	@test -f .claude/anssamble/mycelial_unlock_plan.claude && echo "  ✅ mycelial_unlock_plan.claude exists" || echo "  ❌ missing"
	@echo "📁 Checking analytics script:"
	@test -f .claude/anssamble/mycelial_analytics_snapshot.claude && echo "  ✅ mycelial_analytics_snapshot.claude exists" || echo "  ❌ missing"
	@echo "📁 Checking output directories:"
	@mkdir -p .prismatic/output/mycelial_unlock_plan .prismatic/output/mycelial_analytics_snapshot
	@echo "  ✅ Output directories ready"
	@echo ""
	@echo "🚀 Ready for parallel execution: make all-parallel"

# Check for operational discipline violations
operational-discipline-check:
	@bash scripts/check_operational_discipline.sh