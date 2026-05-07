defmodule Sparkline.Billing.ProductMappingSeederWorker do
  @moduledoc """
  GenServer worker that seeds product mappings after the database is ready.

  This worker is added to the supervision tree AFTER Sparkline.Repo to ensure
  the database is available when seeding occurs. It performs seeding once on
  startup and then remains idle.
  """

  use GenServer
  require Logger

  # Small delay to ensure Repo is fully ready
  @startup_delay 500

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Schedule the seeding to run after a brief delay
    Process.send_after(self(), :perform_seed, @startup_delay)
    {:ok, %{seeded: false}}
  end

  @impl true
  def handle_info(:perform_seed, state) do
    if state.seeded do
      Logger.debug("ProductMappingSeederWorker: Already seeded, skipping")
      {:noreply, state}
    else
      Logger.info("🌱 SEED_START provider=#{get_provider()} env=#{get_environment()}")

      try do
        case Sparkline.Billing.ProductMappingSeeder.seed() do
          :ok ->
            # Query the database to get total mappings count
            total_mappings = get_total_mappings()
            Logger.info("🌱 SEED_DONE upserted=success total_mappings=#{total_mappings}")
            {:noreply, %{state | seeded: true}}

          {:error, :no_mappings_configured} ->
            # ARCHER SUPREME FIX: Not an error in dev/test - just log and mark as seeded
            Logger.info("🌱 SEED_SKIP reason=no_billing_config_in_dev_test")
            {:noreply, %{state | seeded: true}}

          {:error, reason} ->
            Logger.error("🌱 SEED_ERROR reason=#{inspect(reason)}")
            # Retry after 5 seconds on error
            Process.send_after(self(), :perform_seed, 5_000)
            {:noreply, state}
        end
      rescue
        e in BadMapError ->
          # ARCHER SUPREME FIX: Handle specific BadMapError from empty mapping lists
          Logger.warning("🌱 SEED_WARNING empty_mappings error=#{inspect(e)} - marking as seeded")
          {:noreply, %{state | seeded: true}}

        e ->
          Logger.error("🌱 SEED_EXCEPTION error=#{inspect(e)}")
          # Retry after 10 seconds on exception
          Process.send_after(self(), :perform_seed, 10_000)
          {:noreply, state}
      end
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Helper functions

  defp get_provider do
    Application.get_env(:sparkline, :billing_provider_name) ||
      System.get_env("BILLING_PROVIDER") ||
      "dodo"
  end

  defp get_environment do
    # CRITICAL: Check Dodo config FIRST, not last
    # Otherwise config_env() == :prod always returns "production" and ignores DODO_ENVIRONMENT
    config = Application.get_env(:sparkline, :dodo, [])

    case config[:environment] do
      :production ->
        "production"

      :sandbox ->
        "sandbox"

      :test ->
        "test"

      nil ->
        # Fallback to system env vars if :dodo config not set
        cond do
          config_env() == :prod -> "production"
          System.get_env("FLY_APP_NAME") != nil -> "production"
          System.get_env("RAILWAY_ENVIRONMENT") != nil -> System.get_env("RAILWAY_ENVIRONMENT")
          System.get_env("ENVIRONMENT") != nil -> System.get_env("ENVIRONMENT")
          true -> "test"
        end
    end
  end

  defp config_env do
    cond do
      env = Application.get_env(:sparkline, :env) -> env
      System.get_env("MIX_ENV") == "test" -> :test
      true -> :prod
    end
  end

  defp get_total_mappings do
    try do
      import Ecto.Query
      alias Sparkline.Billing.ProviderProductMapping
      alias Sparkline.Repo

      query = from m in ProviderProductMapping, select: count(m.id)
      Repo.one(query) || 0
    rescue
      _ -> 0
    end
  end
end
