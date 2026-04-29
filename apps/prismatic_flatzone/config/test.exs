import Config

config :prismatic_flatzone,
  http_client: PrismaticFlatzone.Client.HttpMock,
  api_token: "test-token",
  base_url: "https://api.flatzone.cz",
  graphql_path: "/graphql/",
  timeout_ms: 5_000,
  cache_ttl_ms: 60_000,
  refresh_interval_ms: 60_000,
  report_ids: ["test-report-001"],
  start_auth_manager: false
