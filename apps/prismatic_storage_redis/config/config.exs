import Config

# Redis Configuration
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: "localhost",
  port: 6379,
  database: 0,
  timeout: 5_000,
  pool_size: 10,
  max_connections: 50,
  ssl: false,
  reconnect_interval: 1_000

# Logger configuration
config :logger,
  level: :info,
  format: "[$level] $message\n"
