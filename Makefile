# Prismatic Platform - Mycelial Orchestration Makefile
# Author: Tomas Korcak (korczis)
# Purpose: Parallel Claude instance execution for analytics and orchestration

.PHONY: help clean deps test server snapshot orchestrate all-parallel status \
         release-prod release-staging release-dev release-validate release-deploy \
         release-test release-clean release-info

# Default target
help:
	@echo "🏗️  Prismatic Platform - Mycelial Orchestration + Release Engineering"
	@echo ""
	@echo "🚀 Release Management:"
	@echo "  make release-prod      - Build production release"
	@echo "  make release-staging   - Build staging release"
	@echo "  make release-dev       - Build development release"
	@echo "  make release-validate  - Validate extracted release"
	@echo "  make release-deploy    - Deploy release to /opt/prismatic"
	@echo "  make release-test      - Test release startup"
	@echo "  make release-clean     - Clean release artifacts"
	@echo "  make release-info      - Show release information"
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

# ============================================================================
# RELEASE MANAGEMENT TARGETS
# ============================================================================

# Build production release
release-prod:
	@echo "🚀 Building Prismatic Platform Production Release"
	@echo ""
	MIX_ENV=prod mix release.build --env prod
	@echo ""
	@echo "Release tarball location:"
	@find _build/prod/rel/prismatic/releases -name "*.tar.gz" -type f | head -1

# Build staging release
release-staging:
	@echo "🚀 Building Prismatic Platform Staging Release"
	@echo ""
	MIX_ENV=staging mix release.build --env staging
	@echo ""
	@echo "Release tarball location:"
	@find _build/staging/rel/prismatic/releases -name "*.tar.gz" -type f | head -1

# Build development release
release-dev:
	@echo "🚀 Building Prismatic Platform Development Release"
	@echo ""
	MIX_ENV=dev mix release.build --env dev
	@echo ""
	@echo "Release tarball location:"
	@find _build/dev/rel/prismatic/releases -name "*.tar.gz" -type f | head -1

# Validate extracted release
release-validate:
	@if [ -z "$(RELEASE_ROOT)" ]; then \
		echo "ERROR: RELEASE_ROOT not set"; \
		echo "Usage: make release-validate RELEASE_ROOT=/opt/prismatic"; \
		exit 1; \
	fi
	@echo "✓ Validating release at $(RELEASE_ROOT)"
	@PRISMATIC_HOME=$(RELEASE_ROOT) $(RELEASE_ROOT)/bin/validate

# Deploy release to production directory
release-deploy:
	@if [ -z "$(RELEASE_ROOT)" ]; then \
		echo "ERROR: RELEASE_ROOT not set"; \
		echo "Usage: make release-deploy RELEASE_ROOT=/opt/prismatic ENV=prod"; \
		exit 1; \
	fi
	@if [ -z "$(ENV)" ]; then ENV=prod; fi
	@echo "📦 Deploying $(ENV) release to $(RELEASE_ROOT)"
	@TARBALL=$$(find _build/$(ENV)/rel/prismatic/releases -name "*.tar.gz" -type f | head -1); \
	if [ -z "$$TARBALL" ]; then \
		echo "ERROR: No release tarball found. Run: make release-$(ENV)"; \
		exit 1; \
	fi; \
	echo "Extracting: $$TARBALL"; \
	mkdir -p $(RELEASE_ROOT); \
	tar xzf $$TARBALL -C $(RELEASE_ROOT); \
	chmod 755 $(RELEASE_ROOT)/bin/*; \
	mkdir -p $(RELEASE_ROOT)/logs $(RELEASE_ROOT)/var; \
	echo "✅ Release deployed to $(RELEASE_ROOT)"

# Test release startup
release-test:
	@if [ -z "$(RELEASE_ROOT)" ]; then \
		echo "ERROR: RELEASE_ROOT not set"; \
		echo "Usage: make release-test RELEASE_ROOT=/opt/prismatic"; \
		exit 1; \
	fi
	@echo "🧪 Testing release startup..."
	@echo "This will start the app for 10 seconds then stop it."
	@echo ""
	@PRISMATIC_HOME=$(RELEASE_ROOT) timeout 10 $(RELEASE_ROOT)/bin/prismatic start || true
	@echo ""
	@echo "Check above for errors. If app started and connected, test passed."

# Clean release artifacts
release-clean:
	@echo "🧹 Cleaning release artifacts..."
	@rm -rf _build/prod/rel/prismatic
	@rm -rf _build/staging/rel/prismatic
	@rm -rf _build/dev/rel/prismatic
	@echo "✓ Release artifacts removed"

# Show release information
release-info:
	@echo "📋 Prismatic Platform Release Information"
	@echo ""
	@echo "Version: $$(grep version mix.exs | head -1 | sed -E 's/.*version: \"([^\"]+)\".*/\1/')"
	@echo "Elixir: $$(elixir --version | head -1)"
	@echo "OTP: $$(erl -noshell -eval 'io:format(\"~s\", [erlang:system_info(otp_release)])' -s init stop 2>/dev/null)"
	@echo ""
	@echo "Available releases:"
	@find _build/*/rel/prismatic/releases -name "*.tar.gz" -type f 2>/dev/null | while read f; do \
		size=$$(du -h "$$f" | cut -f1); \
		env=$$(echo "$$f" | sed -E 's/_build\/([^\/]+)\/.*/\1/'); \
		echo "  [$$env] $$f ($$size)"; \
	done || echo "  No releases built yet. Run: make release-prod"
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

# =============================================================================
# RELEASE BUILD & DEPLOYMENT TARGETS (Version 0.6.0)
# =============================================================================

.PHONY: release-build-prod release-build-staging release-build-dev \
        release-tar release-docker release-checksum \
        release-verify release-install release-info \
        release-validate-env release-pre-flight \
        release-list release-clean

# Build production release (tar.gz artifact)
release-build-prod:
	@echo "🔨 Building Prismatic Platform Production Release (0.6.0)..."
	@MIX_ENV=prod mix release prismatic
	@echo "✅ Production release built successfully"

# Build staging release (tar.gz artifact)
release-build-staging:
	@echo "🔨 Building Prismatic Platform Staging Release (0.6.0)..."
	@MIX_ENV=prod mix release prismatic
	@echo "✅ Staging release built successfully (uses same build, different config)"

# Build development release (for local testing)
release-build-dev:
	@echo "🔨 Building Prismatic Platform Development Release (0.6.0)..."
	@MIX_ENV=dev mix release prismatic --overwrite
	@echo "✅ Development release built successfully"

# Create tar.gz artifact from built release
release-tar:
	@echo "📦 Creating release tarball..."
	@RELEASE_NAME=prismatic; \
	RELEASE_VERSION=0.6.0; \
	if [ -d "_build/prod/rel/prismatic" ]; then \
		cd _build/prod/rel && tar -czf "prismatic-$$RELEASE_VERSION-$(shell date +%Y%m%d).tar.gz" prismatic/ && \
		mv *.tar.gz ../../.. && \
		echo "✅ Release tarball created: prismatic-0.6.0-$(shell date +%Y%m%d).tar.gz"; \
	else \
		echo "❌ Release directory not found. Run 'make release-build-prod' first"; \
		exit 1; \
	fi

# Build Docker image from release
release-docker:
	@echo "🐳 Building Docker image from release..."
	@if [ ! -f "Dockerfile.release" ]; then \
		echo "❌ Dockerfile.release not found"; \
		exit 1; \
	fi
	@docker build -f Dockerfile.release -t prismatic:0.6.0 -t prismatic:latest .
	@echo "✅ Docker image built: prismatic:0.6.0"

# Generate checksums for release artifacts
release-checksum:
	@echo "🔐 Generating checksums for release artifacts..."
	@cd _build/prod/rel && \
	if [ -f "prismatic-0.6.0.tar.gz" ]; then \
		sha256sum prismatic-0.6.0.tar.gz > prismatic-0.6.0.tar.gz.sha256 && \
		echo "✅ SHA256: $$(cat prismatic-0.6.0.tar.gz.sha256)"; \
	else \
		echo "❌ Release tarball not found"; \
		exit 1; \
	fi

# Validate release integrity
release-verify:
	@echo "✅ Verifying release integrity..."
	@if [ -d "_build/prod/rel/prismatic" ]; then \
		echo "📋 Release structure:"; \
		ls -lh _build/prod/rel/prismatic/ | head -20; \
		echo ""; \
		echo "✅ Release appears valid"; \
	else \
		echo "❌ Release directory not found"; \
		exit 1; \
	fi

# Installation simulation (dry-run)
release-install:
	@echo "📋 Release installation guide (dry-run):"
	@echo ""
	@echo "1. Extract release tarball:"
	@echo "   tar -xzf prismatic-0.6.0-$(shell date +%Y%m%d).tar.gz -C /opt/prismatic"
	@echo ""
	@echo "2. Set environment variables (create /opt/prismatic/.env):"
	@echo "   export DB_HOST=your-db-host"
	@echo "   export DB_USER=your-db-user"
	@echo "   export DB_PASSWORD=your-db-password"
	@echo "   export DB_NAME=prismatic_prod"
	@echo "   export SECRET_KEY_BASE=$$(openssl rand -base64 32)"
	@echo "   export LIVE_VIEW_SIGNING_SALT=$$(openssl rand -base64 16)"
	@echo ""
	@echo "3. Run migrations:"
	@echo "   /opt/prismatic/bin/prismatic eval 'Prismatic.Release.migrate()'"
	@echo ""
	@echo "4. Start the application:"
	@echo "   /opt/prismatic/bin/prismatic start"
	@echo ""

# Show release info
release-info:
	@echo "📊 Release Information:"
	@echo "  Release Name:    prismatic"
	@echo "  Release Version: 0.6.0"
	@echo "  MIX_ENV:         prod"
	@echo ""
	@echo "📁 Build artifacts:"
	@ls -lh _build/prod/rel/prismatic/releases/0.6.0/ 2>/dev/null | head -10 || echo "  (not yet built)"
	@echo ""
	@echo "🔨 Build commands:"
	@echo "  make release-build-prod      Build production release"
	@echo "  make release-tar             Create tarball"
	@echo "  make release-docker          Build Docker image"
	@echo "  make release-checksum        Generate SHA256 checksums"
	@echo "  make release-verify          Verify release integrity"
	@echo "  make release-validate-env    Validate environment setup"
	@echo ""

# Validate environment variables
release-validate-env:
	@echo "🔍 Validating environment configuration..."
	@echo ""
	@MISSING=false; \
	for var in DB_HOST DB_USER DB_PASSWORD DB_NAME SECRET_KEY_BASE; do \
		if [ -z "$${!var:-}" ]; then \
			echo "❌ Missing: $$var"; \
			MISSING=true; \
		else \
			echo "✅ $$var is set"; \
		fi; \
	done; \
	if [ "$$MISSING" = "false" ]; then \
		echo ""; \
		echo "✅ All required environment variables are set"; \
	else \
		echo ""; \
		echo "❌ Some environment variables are missing"; \
		exit 1; \
	fi

# Pre-flight checks before deployment
release-pre-flight:
	@echo "🛫 Running pre-flight deployment checks..."
	@echo ""
	@echo "1. Validating environment..."
	@make release-validate-env
	@echo ""
	@echo "2. Checking release artifacts..."
	@if [ -d "_build/prod/rel/prismatic" ]; then \
		echo "✅ Release directory exists"; \
	else \
		echo "❌ Release directory not found - run 'make release-build-prod' first"; \
		exit 1; \
	fi
	@echo ""
	@echo "3. Verifying release structure..."
	@if [ -f "_build/prod/rel/prismatic/bin/prismatic" ]; then \
		echo "✅ Release executable found"; \
	else \
		echo "❌ Release executable not found"; \
		exit 1; \
	fi
	@echo ""
	@echo "✅ Pre-flight checks passed - ready for deployment"

# List available releases
release-list:
	@echo "📋 Available releases:"
	@find _build -name "*.tar.gz" -type f -exec basename {} \; 2>/dev/null | sort || echo "  (no releases found)"

# Clean release artifacts
release-clean:
	@echo "🧹 Cleaning release artifacts..."
	@rm -rf _build/prod/rel/prismatic
	@rm -f prismatic-*.tar.gz prismatic-*.tar.gz.sha256
	@echo "✅ Release artifacts cleaned"