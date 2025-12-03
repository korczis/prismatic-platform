defmodule PrismaticWeb.Billing.SubscriptionSyncWorker do
  @moduledoc """
  Background worker for syncing subscription state with Stripe.

  Responsibilities:
  - Check for trial expirations and send reminder emails
  - Detect payment failures and update subscription status
  - Sync subscription metadata from Stripe
  - Monitor subscription health

  Runs every 15 minutes to maintain subscription state consistency.
  """

  use GenServer

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Notifier

  require Logger

  @sync_interval to_timeout(minute: 15)
  @trial_warning_days 3

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Trigger immediate sync (for testing or manual operations).
  """
  @spec sync_now() :: term()
  def sync_now do
    GenServer.call(__MODULE__, :sync_now, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Starting SubscriptionSyncWorker")

    # Schedule first sync after 30 seconds (give system time to fully boot)
    Process.send_after(self(), :sync, to_timeout(second: 30))

    {:ok, %{last_sync: nil, sync_count: 0}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:sync, state) do
    Logger.debug("Running subscription sync")

    sync_result = perform_sync()

    # Schedule next sync
    Process.send_after(self(), :sync, @sync_interval)

    new_state = %{
      state
      | last_sync: DateTime.truncate(DateTime.utc_now(), :second),
        sync_count: state.sync_count + 1
    }

    case sync_result do
      {:ok, stats} ->
        Logger.info("Subscription sync completed",
          trial_reminders: stats.trial_reminders,
          payment_failures: stats.payment_failures,
          synced: stats.synced
        )

      {:error, reason} ->
        Logger.error("Subscription sync failed: #{inspect(reason)}")
    end

    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:sync_now, _from, state) do
    Logger.info("Manual subscription sync triggered")

    result = perform_sync()

    new_state = %{
      state
      | last_sync: DateTime.truncate(DateTime.utc_now(), :second),
        sync_count: state.sync_count + 1
    }

    {:reply, result, new_state}
  end

  # Private Functions

  defp perform_sync do
    with {:ok, trial_reminders} <- send_trial_reminders(),
         {:ok, payment_failures} <- check_payment_failures(),
         {:ok, synced} <- sync_active_subscriptions() do
      {:ok,
       %{
         trial_reminders: trial_reminders,
         payment_failures: payment_failures,
         synced: synced
       }}
    else
      {:error, reason} = error ->
        Logger.error("Sync operation failed: #{inspect(reason)}")
        error
    end
  end

  defp send_trial_reminders do
    expiring_trials = Billing.list_expiring_trials(@trial_warning_days)

    results =
      Enum.map(expiring_trials, fn subscription ->
        case Notifier.trial_ending_email(subscription) do
          {:ok, _email} ->
            Logger.info("Trial reminder sent for subscription #{subscription.id}")
            :ok

          {:error, reason} ->
            Logger.warning("Failed to send trial reminder for subscription #{subscription.id}: #{inspect(reason)}")
            :error
        end
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    {:ok, success_count}
  rescue
    error ->
      Logger.error("Error in send_trial_reminders: #{inspect(error)}")
      {:error, error}
  end

  defp check_payment_failures do
    subscriptions_with_issues = Billing.list_subscriptions_with_payment_issues()

    # Send payment failure notifications
    results =
      Enum.map(subscriptions_with_issues, fn subscription ->
        case Notifier.payment_failed_email(subscription) do
          {:ok, _email} ->
            Logger.info("Payment failure notification sent for subscription #{subscription.id}")
            :ok

          {:error, reason} ->
            Logger.warning(
              "Failed to send payment failure notification for subscription #{subscription.id}: #{inspect(reason)}"
            )

            :error
        end
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    {:ok, success_count}
  rescue
    error ->
      Logger.error("Error in check_payment_failures: #{inspect(error)}")
      {:error, error}
  end

  defp sync_active_subscriptions do
    # For now, just count active subscriptions
    # Future: Sync metadata from Stripe for active subscriptions
    active_subscriptions = Billing.list_active_subscriptions()
    {:ok, length(active_subscriptions)}
  rescue
    error ->
      Logger.error("Error in sync_active_subscriptions: #{inspect(error)}")
      {:error, error}
  end
end
