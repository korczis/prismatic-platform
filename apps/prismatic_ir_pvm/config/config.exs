import Config

# Configure Ecto repository for IR/PVM
config :prismatic_ir_pvm,
  ecto_repos: [PrismaticIrPvm.Repo]

# Import environment-specific config
import_config "#{config_env()}.exs"
