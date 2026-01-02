defmodule PrismaticOsintSources.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticOsintSources.Application.start(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Application.start(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    # ARCHER SUPREME HAWKEYE_MODE: Skip OSINT sources in lightweight mode
    if System.get_env("PRISMATIC_MODE") == "hawkeye" do
      require Logger

      Logger.info(
        "HAWKEYE_MODE: Skipping PrismaticOsintSources - not needed for Visitor Intelligence"
      )

      # Return minimal supervisor instead of :ignore to keep Mix happy
      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticOsintSources.Supervisor)
    else
      # Create ETS tables for adapters
      :ets.new(:justice_sessions, [:set, :public, :named_table])
      :ets.new(:justice_cache, [:set, :public, :named_table])
      :ets.new(:isir_cache, [:set, :public, :named_table])
      :ets.new(:or_cache, [:set, :public, :named_table])

      children = [
        # Mycelial network coordinator for Czech legal adapters
        {PrismaticOsintSources.Mycelial.CzechLegalCoordinator, []}
      ]

      # See https://hexdocs.pm/elixir/Supervisor.html
      # for other strategies and supported options
      opts = [strategy: :one_for_one, name: PrismaticOsintSources.Supervisor]
      Supervisor.start_link(children, opts)
    end
  end
end
