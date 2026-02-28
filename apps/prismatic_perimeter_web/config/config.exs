import Config

# Configure the Perimeter endpoint
# Port 4006 is dedicated for perimeter_web to avoid conflicts with:
# - PrismaticWeb.Endpoint (4000)
# - PrismaticHawkeyeWeb.Endpoint (4001)
# - SparklineWeb.Endpoint (4002)
# - PrismaticApi.Endpoint (4004)
# - PerimeterWeb.Endpoint (4005)
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [port: 4006],
  server: true,
  code_reloader: true,
  secret_key_base: "perimeter_secret_key_base_change_in_production_using_mix_phx_gen_secret",
  render_errors: [
    formats: [json: PrismaticPerimeterWeb.ErrorJSON],
    layout: false
  ]

# Import environment specific config
import_config "#{config_env()}.exs"
