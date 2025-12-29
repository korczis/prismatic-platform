.PHONY: help setup test benchmark load-test docker quality deploy clean

# Variables
DOCKER_IMAGE = sparkline:latest
DOCKER_REGISTRY = registry.sparkline.ai

# Default target
help: ## Show this help message
	@echo "Sparkline Echo Squad - Performance Testing & Deployment"
	@echo ""
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

setup: ## Initial project setup
	mix deps.get
	mix ecto.setup
	cd assets && npm install
	mix compile

test: ## Run all tests with coverage
	MIX_ENV=test mix test.all
	MIX_ENV=test mix test.coverage

test-unit: ## Run unit tests only
	MIX_ENV=test mix test --only unit

test-integration: ## Run integration tests only
	MIX_ENV=test mix test --only integration

test-performance: ## Run performance tests
	MIX_ENV=test mix test --only performance

test-watch: ## Run tests in watch mode
	MIX_ENV=test mix test.watch

benchmark: ## Run all benchmarks
	MIX_ENV=dev mix benchmark

benchmark-analysis: ## Run analysis engine benchmarks
	MIX_ENV=dev RUN_BENCHMARK=true mix run benchmarks/analysis_benchmark.exs

benchmark-api: ## Run API benchmarks
	MIX_ENV=dev RUN_BENCHMARK=true mix run benchmarks/api_benchmark.exs

benchmark-db: ## Run database benchmarks
	MIX_ENV=dev RUN_BENCHMARK=true mix run benchmarks/db_benchmark.exs

load-test: ## Run load tests
	MIX_ENV=dev RUN_LOAD_TEST=true mix run load_tests/api_load_test.exs

load-test-analysis: ## Run analysis load test
	MIX_ENV=dev RUN_LOAD_TEST=true mix run load_tests/analysis_load_test.exs

quality: ## Run all quality checks
	mix quality.full

format: ## Format code
	mix format

credo: ## Run Credo analysis
	mix credo --strict

dialyzer: ## Run Dialyzer
	mix dialyzer

sobelow: ## Run security analysis
	mix sobelow --config

docker-build: ## Build Docker image
	docker build -t $(DOCKER_IMAGE) .

docker-run: ## Run Docker container locally
	docker-compose up

docker-push: ## Push Docker image to registry
	docker tag $(DOCKER_IMAGE) $(DOCKER_REGISTRY)/$(DOCKER_IMAGE)
	docker push $(DOCKER_REGISTRY)/$(DOCKER_IMAGE)

deploy-staging: ## Deploy to staging
	./scripts/deploy.sh staging

deploy-production: ## Deploy to production
	./scripts/deploy.sh production

db-migrate: ## Run database migrations
	mix ecto.migrate

db-rollback: ## Rollback last migration
	mix ecto.rollback

db-reset: ## Reset database
	mix ecto.reset

db-seed: ## Seed database
	mix run priv/repo/seeds.exs

monitoring-start: ## Start monitoring stack
	docker-compose up -d prometheus grafana

monitoring-stop: ## Stop monitoring stack
	docker-compose stop prometheus grafana

logs: ## Tail application logs
	tail -f logs/*.log

console: ## Start IEx console
	iex -S mix

server: ## Start Phoenix server
	mix phx.server

release: ## Build production release
	MIX_ENV=prod mix release

clean: ## Clean build artifacts
	rm -rf _build deps node_modules
	rm -rf benchmarks/output benchmarks/reports
	rm -rf load_tests/reports
	mix clean

reset: clean setup ## Full reset and setup

ci: quality test benchmark ## Run CI pipeline locally

report: ## Generate comprehensive performance report
	@echo "Generating performance report..."
	@MIX_ENV=dev mix run benchmarks/run_all.exs
	@echo "Report generated in benchmarks/reports/"

# Performance validation targets
validate-lite: ## Validate Lite mode performance (<100ms p95)
	@echo "Validating Lite mode performance..."
	@MIX_ENV=dev mix run -e "Sparkline.PerformanceValidator.validate_lite()"

validate-pro: ## Validate Pro mode performance (<1500ms p95)
	@echo "Validating Pro mode performance..."
	@MIX_ENV=dev mix run -e "Sparkline.PerformanceValidator.validate_pro()"

validate-throughput: ## Validate throughput targets
	@echo "Validating throughput targets..."
	@MIX_ENV=dev mix run -e "Sparkline.PerformanceValidator.validate_throughput()"

validate-all: validate-lite validate-pro validate-throughput ## Validate all performance targets

# Development shortcuts
dev: ## Start development environment
	docker-compose up -d postgres redis
	mix phx.server

dev-stop: ## Stop development environment
	docker-compose stop

dev-logs: ## Show development logs
	docker-compose logs -f

# Echo Squad specific targets
echo-test: test benchmark load-test ## Run full Echo Squad test suite
echo-report: report validate-all ## Generate Echo Squad performance report
echo-deploy: quality echo-test docker-build docker-push deploy-production ## Full Echo Squad deployment pipeline