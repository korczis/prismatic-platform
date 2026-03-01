defmodule PrismaticApi.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Stub mode - skip heavy components in production
    stub_mode = System.get_env("STUB_MODE", "false") == "true"

    children =
      if stub_mode do
        [
          PrismaticApi.Endpoint
        ]
      else
        [
          # Core services
          PrismaticApi.Telemetry,
          PrismaticApi.Discovery.Registry,
          PrismaticApi.Types.TypeCache,

          # Security services
          PrismaticApi.Security.APIShield,
          PrismaticApi.Security.ApiKeyManager,
          PrismaticApi.Security.JWTManager,
          PrismaticApi.Security.RateLimiter,

          # HTTP endpoint
          PrismaticApi.Endpoint
        ]
      end

    opts = [strategy: :rest_for_one, name: PrismaticApi.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PrismaticApi.Endpoint.config_change(changed, removed)
    :ok
  end
end
