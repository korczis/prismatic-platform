defmodule Sparkline.Jobs.SubscriptionSync do
  @moduledoc """
  Background job to sync subscription data with Dodo billing system.
  """

  use GenServer
  require Logger

  import Ecto.Query

  @sync_interval :timer.hours(6)
  @initial_delay :timer.minutes(1)

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def sync_now do
    GenServer.cast(__MODULE__, :sync)
  end

  def sync_workspace(workspace_id) do
    GenServer.call(__MODULE__, {:sync_workspace, workspace_id}, 15_000)
  end

  @impl true
  def init(_opts) do
    # Schedule initial sync
    Process.send_after(self(), :sync, @initial_delay)
    {:ok, %{last_sync: nil, errors: []}}
  end

  @impl true
  def handle_info(:sync, state) do
    Logger.debug("Starting subscription sync...")

    try do
      errors = perform_sync()

      new_state = %{
        state
        | last_sync: DateTime.utc_now(),
          errors: errors
      }

      Process.send_after(self(), :sync, @sync_interval)
      {:noreply, new_state}
    rescue
      e in [DBConnection.ConnectionError, Postgrex.Error, RuntimeError] ->
        Logger.warning(
          "[SubscriptionSync] Database unavailable, retrying in 5 minutes: #{Exception.message(e)}"
        )

        Process.send_after(self(), :sync, :timer.minutes(5))
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:sync, state) do
    send(self(), :sync)
    {:noreply, state}
  end

  @impl true
  def handle_call({:sync_workspace, workspace_id}, _from, state) do
    result = sync_single_workspace(workspace_id)
    {:reply, result, state}
  end

  defp perform_sync do
    workspaces = get_workspaces_to_sync()

    errors =
      workspaces
      |> Enum.map(&sync_single_workspace/1)
      |> Enum.filter(fn
        {:error, _} -> true
        _ -> false
      end)

    Logger.debug(
      "Subscription sync completed. Synced #{Enum.count(workspaces)} workspaces, #{Enum.count(errors)} errors"
    )

    errors
  end

  defp get_workspaces_to_sync do
    # Get all workspaces with active subscriptions
    from(w in "workspaces",
      where: w.subscription_status in ["active", "trialing", "past_due"],
      where: is_nil(w.archived_at),
      select: %{
        id: w.id,
        subscription_status: w.subscription_status,
        subscription_plan: w.subscription_plan
      },
      limit: 10_000
    )
    |> Sparkline.Repo.all()
  rescue
    e in [DBConnection.ConnectionError, Postgrex.Error, RuntimeError] ->
      case e do
        %Postgrex.Error{postgres: %{code: :undefined_table}} ->
          Logger.debug("[SubscriptionSync] workspaces table does not exist, skipping")

        _ ->
          Logger.warning("[SubscriptionSync] Database unavailable: #{Exception.message(e)}")
      end

      []
  end

  defp sync_single_workspace(workspace) do
    workspace_id = if is_map(workspace), do: workspace.id, else: workspace

    try do
      # Check for existing subscription
      subscription = get_subscription(workspace_id)

      cond do
        is_nil(subscription) ->
          # No subscription yet - check if we should create one
          maybe_create_subscription(workspace_id)

        subscription.status == "cancelled" ->
          # Cancelled subscription - update workspace status
          update_workspace_subscription_status(workspace_id, "cancelled")

        true ->
          # Active subscription - sync with Dodo
          sync_with_dodo(subscription)
      end

      :ok
    rescue
      e in [DBConnection.ConnectionError, Postgrex.Error, Ecto.QueryError, RuntimeError] ->
        Logger.error("Failed to sync workspace #{workspace_id}: #{Exception.message(e)}")
        {:error, e}
    end
  end

  defp get_subscription(workspace_id) do
    from(s in "subscriptions",
      where: s.workspace_id == ^workspace_id,
      limit: 1
    )
    |> Sparkline.Repo.one()
  rescue
    e in [DBConnection.ConnectionError, Postgrex.Error, RuntimeError] ->
      case e do
        %Postgrex.Error{postgres: %{code: :undefined_table}} ->
          Logger.debug("[SubscriptionSync] subscriptions table does not exist, skipping")

        _ ->
          Logger.warning("[SubscriptionSync] Database unavailable: #{Exception.message(e)}")
      end

      nil
  end

  defp maybe_create_subscription(workspace_id) do
    workspace =
      from(w in "workspaces",
        where: w.id == ^workspace_id,
        select: %{
          subscription_plan: w.subscription_plan,
          trial_expires_at: w.trial_expires_at
        }
      )
      |> Sparkline.Repo.one()

    case workspace do
      nil ->
        {:error, :workspace_not_found}

      %{subscription_plan: "free"} ->
        # Free plan doesn't need subscription
        :ok

      %{trial_expires_at: trial_end} when not is_nil(trial_end) ->
        # Still in trial period
        if DateTime.compare(trial_end, DateTime.utc_now()) == :gt do
          :ok
        else
          # Trial expired - need to create subscription or downgrade
          create_or_downgrade_subscription(workspace_id)
        end

      _ ->
        # Need subscription
        create_or_downgrade_subscription(workspace_id)
    end
  end

  defp create_or_downgrade_subscription(workspace_id) do
    # Dodo subscription creation: awaiting DodoClient.create_subscription integration
    # Currently logs the need for subscription creation
    Logger.info("Need to create subscription for workspace #{workspace_id}")
    :ok
  end

  defp sync_with_dodo(subscription) do
    # Dodo API sync: awaiting DodoClient integration for subscription state sync
    Logger.debug("Syncing subscription #{subscription.id} with Dodo...")

    # Check if subscription period needs updating
    if should_update_period?(subscription) do
      update_subscription_period(subscription)
    end

    :ok
  end

  defp should_update_period?(subscription) do
    case subscription.current_period_end do
      nil ->
        true

      period_end ->
        DateTime.compare(DateTime.utc_now(), period_end) == :gt
    end
  end

  defp update_subscription_period(subscription) do
    # Calculate new period based on interval
    new_period_start = DateTime.utc_now()

    interval_days =
      case {subscription.interval, subscription.interval_count} do
        {"month", count} -> count * 30
        {"year", count} -> count * 365
        {"week", count} -> count * 7
        {"day", count} -> count
        _ -> 30
      end

    new_period_end = DateTime.add(new_period_start, interval_days, :day)

    from(s in "subscriptions",
      where: s.id == ^subscription.id
    )
    |> Sparkline.Repo.update_all(
      set: [
        current_period_start: new_period_start,
        current_period_end: new_period_end,
        updated_at: DateTime.utc_now()
      ]
    )
  end

  defp update_workspace_subscription_status(workspace_id, status) do
    from(w in "workspaces",
      where: w.id == ^workspace_id
    )
    |> Sparkline.Repo.update_all(
      set: [
        subscription_status: status,
        updated_at: DateTime.utc_now()
      ]
    )
  end
end
