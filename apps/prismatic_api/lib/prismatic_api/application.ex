defmodule PrismaticApi.Application do
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    if auto_start_enabled?() do
      start_supervised()
    else
      Logger.info(
        "[PrismaticApi] Skipping auto-start (set START_PRISMATIC_API=true or " <>
          "config :prismatic_api, :auto_start, true to enable)"
      )

      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticApi.Supervisor)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_API") == "true" or
      Application.get_env(:prismatic_api, :auto_start, false) == true
  end

  defp start_supervised do
    stub_mode = System.get_env("STUB_MODE", "false") == "true"

    children =
      if stub_mode do
        [PrismaticApi.Endpoint]
      else
        [
          PrismaticApi.Telemetry,
          PrismaticApi.Discovery.Registry,
          PrismaticApi.Types.TypeCache,
          PrismaticApi.Security.APIShield,
          PrismaticApi.Security.ApiKeyManager,
          PrismaticApi.Security.JWTManager,
          PrismaticApi.Security.RateLimiter,
          PrismaticApi.Endpoint
        ]
      end

    Supervisor.start_link(children, strategy: :rest_for_one, name: PrismaticApi.Supervisor)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PrismaticApi.Endpoint.config_change(changed, removed)
    :ok
  end
end
