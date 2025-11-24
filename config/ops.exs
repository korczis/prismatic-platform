import Config

# OPS Panel Configuration
#
# Controls operational automation system behavior.
# Switch adapters: Mock (default) | GitHost (production)

# GitHost adapter configuration (when using real backend)
config :prismatic, Prismatic.Ops.API.GitHost,
  # Git hosting provider: :gitlab | :github
  provider: :gitlab,
  # Base URL for API calls
  base_url: System.get_env("GIT_HOST_URL") || "https://gitlab.com/api/v4",
  # API token for authentication (read-only sufficient)
  api_token: System.get_env("GIT_HOST_TOKEN"),
  # Project/repository ID
  project_id: System.get_env("GIT_PROJECT_ID"),
  # Timeout for API calls (ms)
  timeout: 10_000,
  # Enable request caching
  cache_enabled: true,
  # Cache TTL (seconds)
  cache_ttl: 300

# Playbook Configuration
config :prismatic, Prismatic.Ops.Orchestrator,
  # Max concurrent playbook runs
  max_concurrent_runs: 2,
  # Default timeout per playbook (ms)
  default_timeout: 600_000,
  # Artifact storage path
  artifacts_path: "ops_artifacts",
  # MR package output path
  mr_package_path: "mr_packages"

# Policy Gates Configuration
config :prismatic, Prismatic.Ops.Policies.Gates,
  # TODO(PLAT-3195): /FIXME limits - maximum allowed new technical debt per deployment [priority:low]
  max_new_todos: 5,
  max_new_fixmes: 3,
  # Linter thresholds (violations)
  max_new_warnings: 0,
  max_lint_violations_increase_percent: 10,
  # Performance thresholds
  max_ci_p95_regression_percent: 15,
  # Denylist - paths to never touch
  denylist: [
    "lib/prismatic/llm/**",
    "deps/**",
    "generated/**",
    "priv/static/**",
    "_build/**"
  ]

config :prismatic,
  # Default adapter - Mock for development, can be overridden
  ops_adapter: Prismatic.Ops.API.Mock,
  # Feature flag - disable OPS panel entirely if needed
  ops_enabled: true
