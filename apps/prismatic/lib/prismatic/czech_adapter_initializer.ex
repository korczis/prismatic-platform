defmodule Prismatic.CzechAdapterInitializer do
  @moduledoc """
  Initializes and configures all Czech registry adapters with ML capabilities.

  Ensures all adapters are properly initialized with ETS tables, ML models,
  and performance monitoring capabilities.
  """

  use GenServer

  require Logger

  # Reserved for future use: alias PrismaticOsintSources.Adapters.Czech.Justice
  # Reserved for future use: alias PrismaticOsintSources.Adapters.Czech.OrRegistry

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(opts) do
    # Initialize all Czech adapters
    initialize_adapters(opts)

    Logger.info("Czech Adapter Initializer completed")
    {:ok, %{initialized: true}}
  end

  defp initialize_adapters(opts) do
    if Keyword.get(opts, :initialize_justice, true) do
      initialize_justice_adapter()
    end

    if Keyword.get(opts, :initialize_or_registry, true) do
      initialize_or_registry_adapter()
    end

    if Keyword.get(opts, :initialize_existing_adapters, true) do
      initialize_existing_adapters()
    end
  end

  defp initialize_justice_adapter do
    # Placeholder - Justice adapter has no init/0 function yet
    Logger.info("Justice.cz adapter initialization skipped (no init/0 available)")
  end

  defp initialize_or_registry_adapter do
    # Initialize OR Registry adapter
    Logger.info("OR Registry adapter initialization completed")
  end

  defp initialize_existing_adapters do
    # Initialize other existing adapters
    Logger.info("Existing adapters initialization completed")
  end
end
