# This file is responsible for configuring your umbrella
# and **all applications** and their dependencies with the
# help of the Config module.
#
# Note that all applications in your umbrella share the
# same configuration and dependencies, which is why they
# all use the same configuration file. If you want different
# configurations or dependencies per app, it is best to
# move said applications out of the umbrella.
import Config

# Configure Mix tasks and generators
config :prismatic,
  ecto_repos: [Prismatic.Repo, PrismaticWeb.Repo]

# Configure Prismatic Storage adapters
config :prismatic_storage,
  adapters: [
    ets_cache: {PrismaticStorageEts, [table_name: :osint_data, options: [:named_table, :public]]},
    database: {PrismaticStorageEcto, []},
    search: {PrismaticStorageMeilisearch, []},
    graph: {PrismaticStorageKuzudb, []}
  ],
  default_adapter: :ets_cache

# Configure Prismatic Prompt Library
config :prismatic,
  prompt_storage_adapter: Prismatic.Prompts.Storage.PrismaticAdapter,
  prompt_library: [
    # Multi-backend storage configuration
    cache_adapter: :ets_cache,        # Fast in-memory cache for frequently accessed prompts
    database_adapter: :database,      # Persistent storage for all prompts
    search_adapter: :search,          # Full-text search index for prompt discovery
    graph_adapter: :graph,            # Relationship and dependency tracking

    # Storage behavior configuration
    write_targets: [:ets_cache, :database, :search],  # Backends to write to
    read_preference: [:ets_cache, :database],         # Fallback order for reads
    index_relationships: true,                         # Auto-index prompt relationships
    enable_versioning: true,                          # Track prompt version history
    enable_telemetry: true,                           # Emit performance metrics

    # Validation and processing
    validate_on_write: true,                          # Validate prompts before storage
    auto_generate_ids: true,                          # Generate IDs if not provided
    normalize_content: true,                          # Normalize whitespace and formatting

    # Cache configuration
    cache_ttl: :timer.hours(24),                      # Cache entries for 24 hours
    cache_max_size: 10_000,                           # Maximum cached prompts

    # Search configuration
    search_index_batch_size: 100,                     # Batch size for search indexing
    search_refresh_interval: :timer.seconds(30),      # Search index refresh frequency

    # Performance tuning
    async_indexing: true,                             # Index prompts asynchronously
    batch_write_size: 50,                             # Batch writes for performance
    connection_pool_size: 10                          # Database connection pool size
  ]

# Configures the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :prismatic, Prismatic.Mailer, adapter: Swoosh.Adapters.Local

config :prismatic_web,
  ecto_repos: [Prismatic.Repo, PrismaticWeb.Repo],
  generators: [context_app: :prismatic, binary_id: true]

# Configures the endpoint
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Prismatic.PubSub,
  live_view: [signing_salt: "ilo7Cqhy"]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  prismatic_web: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../apps/prismatic_web/assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "3.4.13",
  prismatic_web: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("../apps/prismatic_web", __DIR__)
  ]

# Configures Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Configure ErrorTracker for production error monitoring
config :error_tracker,
  repo: Prismatic.Repo,
  otp_app: :prismatic_web,
  store: ErrorTracker.Integrations.Ecto

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
