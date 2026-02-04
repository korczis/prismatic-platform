import Config

# Configure the Perimeter endpoint
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [port: 4001],
  server: true,
  code_reloader: true,
  secret_key_base: "perimeter_secret_key_base_change_in_production_using_mix_phx_gen_secret",
  render_errors: [
    formats: [json: PrismaticPerimeterWeb.ErrorJSON],
    layout: false
  ]

# Configure Geolix for MaxMind GeoIP databases
config :geolix,
  databases: [
    %{
      id: :city,
      adapter: Geolix.Adapter.MMDB2,
      source: "priv/geoip/GeoLite2-City.mmdb"
    },
    %{
      id: :asn,
      adapter: Geolix.Adapter.MMDB2,
      source: "priv/geoip/GeoLite2-ASN.mmdb"
    }
  ]

# Import environment specific config
import_config "#{config_env()}.exs"
