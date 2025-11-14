import Config

# Database configuration for IR/PVM (test)
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_ir_pvm_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10,
  log: false
