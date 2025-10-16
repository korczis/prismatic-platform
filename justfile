# Justfile for Prismatic Platform
# Run 'just --list' to see all available commands

# Default command - show help
default:
    @just --list

# Development commands
alias dev := serve
alias start := serve

# Setup development environment
setup:
    @echo "🚀 Setting up Prismatic Platform development environment..."
    mix deps.get
    cd apps/prismatic_web/assets && npm install
    mix assets.setup
    mix assets.build
    @echo "✅ Setup complete! Run 'just serve' to start development server"

# Start development server
serve:
    @echo "🌟 Starting Prismatic Platform development server..."
    mix phx.server

# Start development server with IEx
serve-iex:
    @echo "🌟 Starting Prismatic Platform with IEx console..."
    iex -S mix phx.server

# Build assets for development
assets-build:
    @echo "🎨 Building assets..."
    mix assets.build

# Build assets for production
assets-deploy:
    @echo "🎨 Building production assets..."
    mix assets.deploy

# Watch assets for changes
assets-watch:
    @echo "👀 Watching assets for changes..."
    mix assets.watch

# Testing commands
test:
    @echo "🧪 Running tests..."
    mix test

test-watch:
    @echo "👀 Running tests in watch mode..."
    mix test.watch

# Code quality commands
lint:
    @echo "🔍 Running code quality checks..."
    mix format --check-formatted
    mix credo --strict

format:
    @echo "📝 Formatting code..."
    mix format

fix:
    @echo "🔧 Fixing code issues..."
    mix format
    mix credo --strict --format oneline

# Database commands
db-setup:
    @echo "🗄️ Setting up database..."
    mix ecto.setup

db-migrate:
    @echo "🗄️ Running database migrations..."
    mix ecto.migrate

db-rollback:
    @echo "🗄️ Rolling back database migration..."
    mix ecto.rollback

db-reset:
    @echo "🗄️ Resetting database..."
    mix ecto.reset

db-seed:
    @echo "🌱 Seeding database..."
    mix run priv/repo/seeds.exs

# Dependency management
deps-get:
    @echo "📦 Getting dependencies..."
    mix deps.get

deps-update:
    @echo "📦 Updating dependencies..."
    mix deps.update --all

deps-clean:
    @echo "🧹 Cleaning dependencies..."
    mix deps.clean --all

# Clean commands
clean:
    @echo "🧹 Cleaning build artifacts..."
    mix clean
    rm -rf _build
    rm -rf deps
    cd apps/prismatic_web/assets && rm -rf node_modules

clean-all: clean
    @echo "🧹 Deep cleaning everything..."
    rm -rf .elixir_ls
    find . -name "*.beam" -delete

# Docker commands
docker-build:
    @echo "🐳 Building Docker image..."
    docker build -t prismatic-platform:latest .

docker-run:
    @echo "🐳 Running Docker container..."
    docker run -p 4000:4000 --env-file .env.docker prismatic-platform:latest

docker-shell:
    @echo "🐳 Starting Docker shell..."
    docker run -it --rm -p 4000:4000 --env-file .env.docker prismatic-platform:latest /bin/bash

# Create .env.docker if it doesn't exist
docker-env:
    @echo "📝 Creating .env.docker file..."
    @echo "DATABASE_URL=ecto://prismatic:prismatic_password@localhost:5432/prismatic_prod" > .env.docker
    @echo "SECRET_KEY_BASE=$(mix phx.gen.secret)" >> .env.docker
    @echo "REDIS_URL=redis://localhost:6379/0" >> .env.docker
    @echo "PORT=4000" >> .env.docker
    @echo "MIX_ENV=prod" >> .env.docker
    @echo "✅ Created .env.docker file"

# Nomad deployment commands
nomad-validate:
    @echo "📋 Validating Nomad job specification..."
    nomad job validate prismatic.nomad.hcl

nomad-plan:
    @echo "📋 Planning Nomad deployment..."
    nomad job plan prismatic.nomad.hcl

nomad-deploy:
    @echo "🚀 Deploying to Nomad..."
    nomad job run prismatic.nomad.hcl

nomad-status:
    @echo "📊 Checking Nomad job status..."
    nomad job status prismatic-platform

nomad-logs:
    @echo "📄 Showing Nomad job logs..."
    nomad alloc logs -stderr -f $(nomad job status -short prismatic-platform | grep running | head -1 | awk '{print $1}')

nomad-stop:
    @echo "⏹️ Stopping Nomad job..."
    nomad job stop prismatic-platform

nomad-purge:
    @echo "🗑️ Purging Nomad job..."
    nomad job stop -purge prismatic-platform

nomad-validate-all:
    @echo "📋 Validating all Nomad job specifications..."
    ./scripts/nomad-services.sh validate

# Individual service management
nomad-setup:
    @echo "🏗️ Setting up Nomad services environment..."
    ./scripts/nomad-services.sh setup

nomad-stop-launchctl:
    @echo "⏹️ Stopping launchctl services..."
    ./scripts/nomad-services.sh stop-launchctl

nomad-deploy-postgresql:
    @echo "🐘 Deploying PostgreSQL..."
    ./scripts/nomad-services.sh deploy postgresql

nomad-deploy-meilisearch:
    @echo "🔍 Deploying Meilisearch..."
    ./scripts/nomad-services.sh deploy meilisearch

nomad-deploy-services:
    @echo "🚀 Deploying all services..."
    ./scripts/nomad-services.sh deploy-all

nomad-stop-services:
    @echo "⏹️ Stopping all services..."
    ./scripts/nomad-services.sh stop-all

nomad-services-status:
    @echo "📊 Checking services status..."
    ./scripts/nomad-services.sh status

nomad-logs-postgresql:
    @echo "📄 Showing PostgreSQL logs..."
    ./scripts/nomad-services.sh logs postgresql

nomad-logs-meilisearch:
    @echo "📄 Showing Meilisearch logs..."
    ./scripts/nomad-services.sh logs meilisearch

# Release commands
release-build:
    @echo "📦 Building production release..."
    export MIX_ENV=prod
    mix deps.get --only prod
    mix assets.deploy
    mix phx.digest
    mix release

release-run:
    @echo "🚀 Running production release..."
    _build/prod/rel/prismatic/bin/prismatic start

# Fly.io deployment commands
deploy-canary:
    @echo "🚀 Deploying canary to Fly.io..."
    @echo "📋 Step 1/5: Validating fly.toml..."
    @flyctl config validate || (echo "❌ fly.toml validation failed" && exit 1)
    @echo "📋 Step 2/5: Building Docker image..."
    @flyctl deploy --build-only --remote-only
    @echo "📋 Step 3/5: Deploying canary instance..."
    @flyctl deploy --remote-only --ha=false --strategy immediate --wait-timeout 300s
    @echo "📋 Step 4/5: Scaling to 1 instance in fra region..."
    @flyctl scale count 1 --region fra
    @echo "📋 Step 5/5: Running health checks..."
    @sleep 10
    @flyctl checks list
    @curl -f https://prismatic.fly.dev/health && echo "✅ Canary health check passed" || (echo "❌ Canary health check failed" && exit 1)
    @echo "✅ Canary deployment complete!"
    @echo "💡 Monitor metrics for 10 minutes before promoting"
    @echo "💡 Run 'just promote-canary' to complete rollout"
    @echo "💡 Run 'just rollback' if issues detected"

promote-canary:
    @echo "🚀 Promoting canary to full deployment..."
    @echo "📋 Step 1/3: Checking canary health..."
    @flyctl checks list
    @curl -f https://prismatic.fly.dev/health && echo "✅ Canary healthy" || (echo "❌ Canary unhealthy, aborting promotion" && exit 1)
    @echo "📋 Step 2/3: Scaling to full capacity..."
    @flyctl scale count 2 --region fra
    @echo "📋 Step 3/3: Verifying all instances..."
    @sleep 15
    @flyctl checks list
    @flyctl status
    @echo "✅ Canary promoted to full deployment!"

rollback:
    @echo "⏪ Rolling back Fly.io deployment..."
    @echo "📋 Step 1/4: Listing recent releases..."
    @flyctl releases
    @echo ""
    @read -p "Enter release version to rollback to (e.g., v42): " version; \
    [ -n "$$version" ] || (echo "❌ No version specified" && exit 1); \
    echo "📋 Step 2/4: Rolling back to $$version..."; \
    flyctl releases rollback $$version --yes
    @echo "📋 Step 3/4: Waiting for rollback to complete..."
    @sleep 20
    @echo "📋 Step 4/4: Verifying rollback..."
    @flyctl status
    @flyctl checks list
    @curl -f https://prismatic.fly.dev/health && echo "✅ Rollback successful" || echo "❌ Rollback health check failed"

fly-status:
    @echo "📊 Checking Fly.io deployment status..."
    @flyctl status
    @echo ""
    @flyctl checks list
    @echo ""
    @flyctl releases | head -10

fly-logs:
    @echo "📄 Streaming Fly.io logs..."
    @flyctl logs

fly-ssh:
    @echo "🔧 Opening SSH console to Fly.io..."
    @flyctl ssh console

fly-scale instances:
    @echo "📊 Scaling to {{instances}} instances..."
    @flyctl scale count {{instances}}

fly-regions:
    @echo "🌍 Current regions:"
    @flyctl regions list

# Health and monitoring
health:
    @echo "❤️ Checking application health..."
    curl -f http://localhost:4000/health || echo "❌ Health check failed"

metrics:
    @echo "📊 Showing application metrics..."
    curl -s http://localhost:4000/metrics | jq '.' || echo "❌ Metrics endpoint unavailable"

# Development tools
console:
    @echo "💻 Starting Elixir console..."
    iex -S mix

remote-console:
    @echo "💻 Connecting to remote console..."
    _build/prod/rel/prismatic/bin/prismatic remote

observer:
    @echo "🔍 Starting Observer..."
    iex -S mix run -e ":observer.start()"

# DX quality-of-life commands
doctor:
    @echo "🩺 Running development environment health check..."
    @echo "Checking Elixir/OTP versions..."
    @elixir --version | head -1
    @echo "Checking Mix environment..."
    @echo "MIX_ENV: ${MIX_ENV:-dev}"
    @echo "Checking asdf toolchain..."
    @if command -v asdf >/dev/null 2>&1; then \
        echo "✅ asdf found"; \
        asdf current; \
    else \
        echo "⚠️  asdf not found"; \
    fi
    @echo "Checking database connectivity..."
    @if mix ecto.create --quiet 2>/dev/null; then \
        echo "✅ Database accessible"; \
    else \
        echo "⚠️  Database connection issues"; \
    fi
    @echo "Checking required ports..."
    @if lsof -i :4000 >/dev/null 2>&1; then \
        echo "⚠️  Port 4000 already in use"; \
    else \
        echo "✅ Port 4000 available"; \
    fi
    @if lsof -i :5432 >/dev/null 2>&1; then \
        echo "✅ PostgreSQL running on 5432"; \
    else \
        echo "⚠️  PostgreSQL not running on 5432"; \
    fi
    @echo "Checking dependencies..."
    @if mix deps.get --only dev >/dev/null 2>&1; then \
        echo "✅ Dependencies resolved"; \
    else \
        echo "⚠️  Dependency issues"; \
    fi
    @echo "🏥 Health check complete!"

ci-local:
    @echo "🏭 Running full CI pipeline locally..."
    @echo "Step 1: Dependencies and compilation..."
    mix deps.get
    mix deps.compile
    @echo "Step 2: Code formatting check..."
    mix format --check-formatted
    @echo "Step 3: Static analysis..."
    mix credo --strict
    @echo "Step 4: Compilation warnings check..."
    mix compile --warnings-as-errors
    @echo "Step 5: Dialyzer type checking..."
    mix dialyzer --quiet
    @echo "Step 6: Security audit..."
    mix deps.audit
    @echo "Step 7: Running test suite..."
    MIX_ENV=test mix test --cover
    @echo "Step 8: Building production assets..."
    mix assets.deploy
    @echo "Step 9: Production release build..."
    MIX_ENV=prod mix release --overwrite
    @echo "✅ Local CI pipeline completed successfully!"

deploy-canary:
    @echo "🚀 Deploying canary to Fly.io..."
    @echo "Building and pushing Docker image..."
    fly deploy --remote-only --ha=false --strategy immediate
    @echo "Scaling canary to single instance..."
    fly scale count 1
    @echo "⏳ Waiting for deployment health check..."
    sleep 30
    @fly status
    @echo "🧪 Canary deployment complete! Monitor at: https://prismatic.fly.dev"
    @echo "Run 'just promote-canary' after validating or 'just rollback' to revert"

promote-canary:
    @echo "📈 Promoting canary to full production..."
    fly scale count 3
    @echo "✅ Canary promoted to full production"

rollback:
    @echo "🔄 Rolling back to previous deployment..."
    @PREVIOUS_VERSION=$$(fly releases list --json | jq -r '.[1].version'); \
    echo "Rolling back to version: $$PREVIOUS_VERSION"; \
    fly releases rollback $$PREVIOUS_VERSION --yes
    @echo "⏳ Waiting for rollback to complete..."
    sleep 20
    @fly status
    @echo "✅ Rollback completed successfully"

# Documentation
docs:
    @echo "📚 Generating documentation..."
    mix docs

docs-serve:
    @echo "📚 Serving documentation..."
    mix docs.serve

# Precommit hook
precommit:
    @echo "🔄 Running precommit checks..."
    mix compile --warnings-as-errors
    mix format --check-formatted
    mix credo --strict
    mix test

# CI/CD helpers
ci-test:
    @echo "🏭 Running CI test suite..."
    export MIX_ENV=test
    mix deps.get
    mix compile --warnings-as-errors
    mix format --check-formatted
    mix credo --strict
    mix test --cover

ci-build:
    @echo "🏭 Running CI build..."
    export MIX_ENV=prod
    mix deps.get --only prod
    mix compile --warnings-as-errors
    mix assets.deploy
    mix phx.digest
    mix release

ci-local:
    @echo "🏭 Running CI pipeline locally..."
    @echo "📋 Step 1/6: Checking format..."
    mix format --check-formatted
    @echo "📋 Step 2/6: Running Credo..."
    mix credo --strict
    @echo "📋 Step 3/6: Compiling with warnings as errors..."
    env MIX_ENV=test mix compile --warnings-as-errors
    @echo "📋 Step 4/6: Running unit tests..."
    env MIX_ENV=test mix test --only unit --cover
    @echo "📋 Step 5/6: Running integration tests..."
    env MIX_ENV=test mix test --only integration --cover
    @echo "📋 Step 6/6: Building production release..."
    env MIX_ENV=prod mix release
    @echo "✅ CI pipeline completed successfully!"

# Environment health check
doctor:
    @echo "🏥 Running Prismatic Platform health diagnostics..."
    @echo ""
    @echo "=== Toolchain Versions ==="
    @elixir --version 2>/dev/null || echo "❌ Elixir not found"
    @echo "Node.js: $(node --version 2>/dev/null || echo '❌ Not found')"
    @echo "npm: $(npm --version 2>/dev/null || echo '❌ Not found')"
    @echo "Docker: $(docker --version 2>/dev/null || echo '❌ Not found')"
    @echo "flyctl: $(flyctl version 2>/dev/null || echo '❌ Not found')"
    @echo ""
    @echo "=== Environment Variables ==="
    @echo "MIX_ENV: ${MIX_ENV:-not set (defaulting to dev)}"
    @echo "DATABASE_URL: $([ -n \"$$DATABASE_URL\" ] && echo '✅ Set' || echo '⚠️  Not set')"
    @echo "SECRET_KEY_BASE: $([ -n \"$$SECRET_KEY_BASE\" ] && echo '✅ Set' || echo '⚠️  Not set')"
    @echo "REDIS_URL: $([ -n \"$$REDIS_URL\" ] && echo '✅ Set' || echo '⚠️  Not set')"
    @echo ""
    @echo "=== Port Availability ==="
    @lsof -i :4000 >/dev/null 2>&1 && echo "Port 4000: ⚠️  In use" || echo "Port 4000: ✅ Available"
    @lsof -i :5432 >/dev/null 2>&1 && echo "Port 5432 (PostgreSQL): ✅ In use" || echo "Port 5432 (PostgreSQL): ⚠️  Not running"
    @lsof -i :6379 >/dev/null 2>&1 && echo "Port 6379 (Redis): ✅ In use" || echo "Port 6379 (Redis): ⚠️  Not running"
    @lsof -i :7700 >/dev/null 2>&1 && echo "Port 7700 (Meilisearch): ✅ In use" || echo "Port 7700 (Meilisearch): ⚠️  Not running"
    @echo ""
    @echo "=== Database Connectivity ==="
    @psql $$DATABASE_URL -c "SELECT version();" >/dev/null 2>&1 && echo "PostgreSQL: ✅ Connected" || echo "PostgreSQL: ❌ Connection failed"
    @echo ""
    @echo "=== Mix Dependencies ==="
    @[ -d "deps" ] && echo "deps/: ✅ Present" || echo "deps/: ⚠️  Missing (run 'just deps-get')"
    @[ -d "_build" ] && echo "_build/: ✅ Present" || echo "_build/: ⚠️  Missing (run 'mix compile')"
    @echo ""
    @echo "=== Asset Dependencies ==="
    @[ -d "apps/prismatic_web/assets/node_modules" ] && echo "node_modules/: ✅ Present" || echo "node_modules/: ⚠️  Missing (run 'just setup')"
    @echo ""
    @echo "💡 Tip: If any checks failed, run the suggested commands to fix them"

# Performance testing
perf-test:
    @echo "⚡ Running performance tests..."
    mix run priv/repo/performance_seeds.exs
    # Add your performance testing tools here

# Load testing with wrk (if installed)
load-test:
    @echo "🏋️ Running load test..."
    wrk -t12 -c400 -d30s http://localhost:4000/

# Development shortcuts
up: setup serve
rebuild: clean setup serve
quick-test: format test
full-check: precommit

# Infrastructure helpers
infra-up:
    @echo "🏗️ Starting development infrastructure..."
    docker-compose -f docker-compose.dev.yml up -d

infra-down:
    @echo "🏗️ Stopping development infrastructure..."
    docker-compose -f docker-compose.dev.yml down

infra-logs:
    @echo "📄 Showing infrastructure logs..."
    docker-compose -f docker-compose.dev.yml logs -f

# Backup and restore
backup-db:
    @echo "💾 Backing up database..."
    pg_dump $DATABASE_URL > backup_$(date +%Y%m%d_%H%M%S).sql

restore-db file:
    @echo "🔄 Restoring database from {{file}}..."
    psql $DATABASE_URL < {{file}}

# Show application info
info:
    @echo "ℹ️ Prismatic Platform Information"
    @echo "=================================="
    @echo "Elixir version: $(elixir --version | head -1)"
    @echo "Mix environment: $MIX_ENV"
    @echo "Application version: $(mix app.version 2>/dev/null || echo 'unknown')"
    @echo "Phoenix version: $(mix deps | grep phoenix | head -1 | awk '{print $2}' || echo 'unknown')"
    @echo "Node.js version: $(node --version 2>/dev/null || echo 'not installed')"
    @echo "Docker version: $(docker --version 2>/dev/null || echo 'not installed')"
    @echo "Nomad version: $(nomad version 2>/dev/null || echo 'not installed')"

# Help for specific commands
help-nomad:
    @echo "📋 Nomad Deployment Help"
    @echo "========================"
    @echo "1. Validate job:     just nomad-validate"
    @echo "2. Plan deployment:  just nomad-plan"
    @echo "3. Deploy:           just nomad-deploy"
    @echo "4. Check status:     just nomad-status"
    @echo "5. View logs:        just nomad-logs"
    @echo "6. Stop job:         just nomad-stop"

help-docker:
    @echo "🐳 Docker Help"
    @echo "=============="
    @echo "1. Build image:      just docker-build"
    @echo "2. Create env file:  just docker-env"
    @echo "3. Run container:    just docker-run"
    @echo "4. Debug shell:      just docker-shell"

help-dev:
    @echo "💻 Development Help"
    @echo "==================="
    @echo "1. First setup:      just setup"
    @echo "2. Start server:     just serve"
    @echo "3. Run tests:        just test"
    @echo "4. Code quality:     just lint"
    @echo "5. Format code:      just format"
    @echo "6. Full rebuild:     just rebuild"