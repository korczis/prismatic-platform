defmodule PrismaticHawkeye.Application do
  @moduledoc false

  use Application

  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    if auto_start_enabled?() do
      start_supervised()
    else
      Logger.info(
        "[PrismaticHawkeye] Skipping auto-start (set START_PRISMATIC_HAWKEYE=true or " <>
          "config :prismatic_hawkeye, :auto_start, true to enable)"
      )

      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticHawkeye.Supervisor)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_HAWKEYE") == "true" or
      Application.get_env(:prismatic_hawkeye, :auto_start, false) == true
  end

  defp start_supervised do
    Logger.info("[PrismaticHawkeye] Starting Hawkeye domain application")

    base_children = [
      {Registry, keys: :unique, name: PrismaticHawkeye.Registry},
      {Hawkeye.Billing.EnrichmentUsage, []},
      {PrismaticHawkeye.Enrichment.IPInfoServer, []},
      {PrismaticHawkeye.Enrichment.Monitor, [interval: 5000]}
    ]

    children =
      if hawkeye_repo_configured?() do
        [PrismaticHawkeye.Repo | base_children]
      else
        Logger.warning("[PrismaticHawkeye] No HAWKEYE_DATABASE_URL - starting without Repo")
        base_children
      end

    Supervisor.start_link(children, strategy: :one_for_one, name: PrismaticHawkeye.Supervisor)
  end

  @spec hawkeye_repo_configured?() :: boolean()
  defp hawkeye_repo_configured? do
    config = Application.get_env(:prismatic_hawkeye, PrismaticHawkeye.Repo, [])

    cond do
      Keyword.has_key?(config, :hostname) ->
        true

      Keyword.has_key?(config, :url) ->
        url = Keyword.get(config, :url, "")
        not String.contains?(url, "localhost")

      true ->
        false
    end
  end
end
