import Config

# Database configuration for IR/PVM (development)
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_ir_pvm_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  log: :debug,
  pool_size: 10,
  queue_target: 500,
  queue_interval: 5000,
  timeout: 30_000,
  ownership_timeout: 60_000,
  prepare: :named,
  parameters: [
    application_name: "prismatic_ir_pvm_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    tcp_keepalives_count: "3"
  ]
