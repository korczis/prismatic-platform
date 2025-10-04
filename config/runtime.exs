import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.
if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  # Configure Error Tracker for production
  config :error_tracker,
    enabled: System.get_env("ERROR_TRACKER_ENABLED", "true") == "true",
    store: ErrorTracker.Integrations.Ecto,
    repo: Prismatic.Repo

  config :prismatic, Prismatic.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  config :prismatic_web, PrismaticWeb.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

  config :prismatic, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  # Configure libcluster for Fly.io DNS-based clustering
  # See: https://fly.io/docs/elixir/the-basics/clustering/
  if dns_cluster_query = System.get_env("DNS_CLUSTER_QUERY") do
    config :libcluster,
      debug: true,
      topologies: [
        fly6pn: [
          strategy: Cluster.Strategy.DNSPoll,
          config: [
            polling_interval: 5_000,
            query: dns_cluster_query,
            node_basename: "prismatic"
          ]
        ]
      ]
  end

  # Configure Meilisearch connection
  meilisearch_url = System.get_env("MEILISEARCH_URL") || "http://localhost:7700"
  meilisearch_api_key = System.get_env("MEILISEARCH_API_KEY")

  config :prismatic_storage_meilisearch,
    url: meilisearch_url,
    api_key: meilisearch_api_key

  # Configure MCP with environment variable overrides
  config :prismatic, :mcp,
    enabled: System.get_env("PRISMATIC_MCP_ENABLED", "false") == "true",
    require_auth: System.get_env("PRISMATIC_MCP_REQUIRE_AUTH", "true") == "true",
    max_exec_concurrency: String.to_integer(System.get_env("PRISMATIC_MCP_MAX_EXEC_CONCURRENCY") || "4"),
    rate_limit: %{
      window_ms: String.to_integer(System.get_env("PRISMATIC_MCP_RATE_WINDOW_MS") || "60000"),
      max: String.to_integer(System.get_env("PRISMATIC_MCP_RATE_MAX") || "120")
    }

  config :prismatic_web, PrismaticWeb.Endpoint,
    server: true,  # Enable Phoenix server in production releases
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: String.to_integer(System.get_env("PORT") || "8080")
    ],
    secret_key_base: secret_key_base,
    url: [
      host: System.get_env("PHX_HOST") || "prismatic.fly.dev",
      port: 443,
      scheme: "https"
    ]

  # ## Using releases
  #
  # If you are doing OTP releases, you need to instruct Phoenix
  # to start each relevant endpoint:
  #
  #     config :prismatic_web, PrismaticWeb.Endpoint, server: true
  #
  # Then you can assemble a release by calling `mix release`.
  # See `mix help release` for more information.

  # ## SSL Support

  # Enable Phoenix server in production releases
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :prismatic_web, PrismaticWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :prismatic_web, PrismaticWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # In production you need to configure the mailer to use a different adapter.
  # Here is an example configuration for Mailgun:
  #
  #     config :prismatic, Prismatic.Mailer,
  #       adapter: Swoosh.Adapters.Mailgun,
  #       api_key: System.get_env("MAILGUN_API_KEY"),
  #       domain: System.get_env("MAILGUN_DOMAIN")
  #
  # Most non-SMTP adapters require an API client. Swoosh supports Req, Hackney,
  # and Finch out-of-the-box. This configuration is typically done at
  # compile-time in your config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://hexdocs.pm/swoosh/Swoosh.html#module-installation for details.
end
