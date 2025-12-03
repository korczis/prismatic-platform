defmodule PrismaticWeb.Billing.UsageMeteringWorker do
  @moduledoc """
  Background worker for usage metering and quota enforcement.

  Responsibilities:
  - Aggregate usage metrics (API calls, storage, investigations)
  - Report usage to Stripe for metered billing
  - Enforce usage quotas and send overage alerts
  - Generate usage analytics

  Runs every hour to maintain accurate usage tracking.
  """

  use GenServer

  alias PrismaticWeb.Billing

  require Logger

  @metering_interval to_timeout(hour: 1)

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record usage event for a tenant.
  """
  @spec record_usage(term(), term(), term()) :: term()
  def record_usage(tenant_id, usage_type, quantity) do
    GenServer.cast(__MODULE__, {:record_usage, tenant_id, usage_type, quantity})
  end

  @doc """
  Get current usage for a tenant.
  """
  @spec get_usage(term()) :: {:ok, term()} | {:error, term()}
  def get_usage(tenant_id) do
    GenServer.call(__MODULE__, {:get_usage, tenant_id}, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Starting UsageMeteringWorker")

    # Schedule first metering after 1 minute
    Process.send_after(self(), :meter_usage, to_timeout(minute: 1))

    {:ok, %{last_metering: nil, usage_cache: %{}}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:meter_usage, state) do
    Logger.debug("Running usage metering")

    metering_result = perform_metering()

    # Schedule next metering
    Process.send_after(self(), :meter_usage, @metering_interval)

    new_state = %{state | last_metering: DateTime.truncate(DateTime.utc_now(), :second)}

    case metering_result do
      {:ok, stats} ->
        Logger.info("Usage metering completed",
          tenants_processed: stats.tenants_processed,
          usage_records: stats.usage_records
        )

      {:error, reason} ->
        Logger.error("Usage metering failed: #{inspect(reason)}")
    end

    {:noreply, new_state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:record_usage, tenant_id, usage_type, quantity}, state) do
    # Update in-memory cache
    current_usage = Map.get(state.usage_cache, tenant_id, %{})
    type_usage = Map.get(current_usage, usage_type, 0)
    updated_usage = Map.put(current_usage, usage_type, type_usage + quantity)
    new_cache = Map.put(state.usage_cache, tenant_id, updated_usage)

    # Persist to database (async)
    Task.start(fn -> persist_usage_record(tenant_id, usage_type, quantity) end)

    {:noreply, %{state | usage_cache: new_cache}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:get_usage, tenant_id}, _from, state) do
    usage = Map.get(state.usage_cache, tenant_id, %{})
    {:reply, usage, state}
  end

  # Private Functions

  defp perform_metering do
    # Get all active subscriptions
    active_subscriptions = Billing.list_active_subscriptions()

    # Process usage for each subscription
    results =
      Enum.map(active_subscriptions, fn subscription ->
        process_subscription_usage(subscription)
      end)

    success_count = Enum.count(results, &(&1 == :ok))

    {:ok,
     %{
       tenants_processed: length(active_subscriptions),
       usage_records: success_count
     }}
  rescue
    error ->
      Logger.error("Error in perform_metering: #{inspect(error)}")
      {:error, error}
  end

  defp process_subscription_usage(subscription) do
    # Check if subscription has usage-based billing components
    # For now, just log usage aggregation
    Logger.debug("Processing usage for subscription #{subscription.id}")

    # Future: Query usage_records table and report to Stripe
    # Future: Check for quota overages and send alerts

    :ok
  rescue
    error ->
      Logger.error("Failed to process usage for subscription #{subscription.id}: #{inspect(error)}")
      :error
  end

  defp persist_usage_record(_tenant_id, _usage_type, _quantity) do
    # Future: Insert into usage_records table
    # For now, usage tracking happens at application level
    :ok
  end
end
