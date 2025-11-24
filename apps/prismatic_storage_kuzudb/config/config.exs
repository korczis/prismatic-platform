import Config

# KuzuDB Configuration
config :prismatic_storage_kuzudb, PrismaticStorageKuzudb,
  db_path: "priv/kuzudb",
  timeout: 15_000,
  pool_size: 10,
  max_connections: 10,
  auto_create_tables: true

# Logger configuration
config :logger,
  level: :info,
  format: "[$level] $message\n"
