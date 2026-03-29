defmodule Sparkline.Jobs.UsageAggregator do
  @moduledoc """
  Background job to aggregate usage events for billing.
  Runs periodically to compute usage summaries.
  """

  use GenServer
  require Logger

  import Ecto.Query

  @interval :timer.hours(1)
  @initial_delay :timer.seconds(30)

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def trigger_aggregation do
    GenServer.cast(__MODULE__, :aggregate)
  end

  @impl true
  def init(_opts) do
    # Schedule initial aggregation
    Process.send_after(self(), :aggregate, @initial_delay)
    {:ok, %{last_run: nil}}
  end

  @impl true
  def handle_info(:aggregate, state) do
    Logger.info("Starting usage aggregation...")

    try do
      aggregate_usage()
      new_state = %{state | last_run: DateTime.utc_now()}

      # Schedule next run
      Process.send_after(self(), :aggregate, @interval)

      {:noreply, new_state}
    rescue
      e ->
        Logger.error("Usage aggregation failed: #{inspect(e)}")
        # Retry in 5 minutes
        Process.send_after(self(), :aggregate, :timer.minutes(5))
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:aggregate, state) do
    send(self(), :aggregate)
    {:noreply, state}
  end

  defp aggregate_usage do
    # Check if usage aggregation is enabled (disabled in dev by default)
    if Application.get_env(:sparkline, :usage_aggregation_enabled, true) != true do
      Logger.info("Usage aggregation is disabled")
      :ok
    else
      today = Date.utc_today()
      start_of_month = Date.beginning_of_month(today)

      # Get all workspaces that need aggregation
      workspaces = get_active_workspaces()

      Enum.each(workspaces, fn workspace ->
        aggregate_workspace_usage(workspace, start_of_month)
      end)

      Logger.info("Usage aggregation completed for #{Enum.count(workspaces)} workspaces")
    end
  end

  defp get_active_workspaces do
    from(w in "workspaces",
      where: is_nil(w.archived_at),
      select: %{id: w.id},
      limit: 10_000
    )
    |> Sparkline.Repo.all()
  rescue
    e in Postgrex.Error ->
      if Map.get(e.postgres || %{}, :code) == :undefined_table do
        Logger.warning("[UsageAggregator] workspaces table does not exist, skipping")
        []
      else
        reraise e, __STACKTRACE__
      end
  end

  defp aggregate_workspace_usage(workspace, billing_period) do
    # Group events by type
    event_types = get_event_types()

    Enum.each(event_types, fn event_type ->
      aggregate_event_type(workspace.id, event_type, billing_period)
    end)
  end

  defp get_event_types do
    # Common event types
    [
      "analysis.completed",
      "api.request",
      "enrichment.performed",
      "export.generated",
      "webhook.sent"
    ]
  end

  defp aggregate_event_type(workspace_id, event_type, billing_period) do
    query =
      from(e in "usage_events",
        where: e.workspace_id == ^workspace_id,
        where: e.event_type == ^event_type,
        where: fragment("DATE(?)", e.inserted_at) >= ^billing_period,
        # Fix Postgres operator error: cast billing_period to date before adding interval
        where:
          fragment("?", e.inserted_at) <
            fragment("(?::date + interval '1 month')", ^billing_period),
        select: %{
          total_quantity: sum(e.quantity),
          event_count: count(e.id),
          first_event: min(e.inserted_at),
          last_event: max(e.inserted_at),
          total_cost: sum(coalesce(e.total_price, 0))
        }
      )

    case Sparkline.Repo.one(query) do
      nil ->
        # No events for this type
        :ok

      %{total_quantity: nil} ->
        # No events for this type
        :ok

      aggregate ->
        upsert_usage_summary(workspace_id, event_type, billing_period, aggregate)
    end
  end

  defp upsert_usage_summary(workspace_id, event_type, billing_period, aggregate) do
    now = DateTime.utc_now()

    Sparkline.Repo.insert_all(
      "usage_summaries",
      [
        %{
          id: Ecto.UUID.generate(),
          workspace_id: workspace_id,
          billing_period: billing_period,
          event_type: event_type,
          total_quantity: aggregate.total_quantity || Decimal.new(0),
          total_cost: aggregate.total_cost || Decimal.new(0),
          event_count: aggregate.event_count || 0,
          first_event_at: aggregate.first_event,
          last_event_at: aggregate.last_event,
          inserted_at: now,
          updated_at: now
        }
      ],
      on_conflict: {:replace_all_except, [:id, :inserted_at]},
      conflict_target: [:workspace_id, :billing_period, :event_type]
    )
  end
end
