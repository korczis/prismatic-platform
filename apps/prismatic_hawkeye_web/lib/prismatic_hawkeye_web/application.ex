defmodule PrismaticHawkeyeWeb.Application do
  @moduledoc false

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children =
      cond do
        auto_start_enabled?() ->
          port = System.get_env("PORT", "4001") |> String.to_integer()
          Logger.info("[hawkeye-web] endpoint started port=#{port}")
          [PrismaticHawkeyeWeb.Endpoint]

        System.get_env("PRISMATIC_MODE") == "hawkeye" ->
          port = System.get_env("PORT", "4001") |> String.to_integer()
          Logger.info("[hawkeye-web] endpoint started (PRISMATIC_MODE=hawkeye) port=#{port}")
          [PrismaticHawkeyeWeb.Endpoint]

        true ->
          Logger.info(
            "[PrismaticHawkeyeWeb] Skipping auto-start (set START_PRISMATIC_HAWKEYE_WEB=true, " <>
              "PRISMATIC_MODE=hawkeye, or config :prismatic_hawkeye_web, :auto_start, true)"
          )

          []
      end

    Supervisor.start_link(children, strategy: :one_for_one, name: PrismaticHawkeyeWeb.Supervisor)
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_HAWKEYE_WEB") == "true" or
      Application.get_env(:prismatic_hawkeye_web, :auto_start, false) == true
  end
end
