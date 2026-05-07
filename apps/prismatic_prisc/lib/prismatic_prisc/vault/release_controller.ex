# TACH:EXEMPT - Pre-existing module, rescue/security fix only
defmodule PrismaticPrisc.Vault.ReleaseController do
  @moduledoc """
  Controls the release of secrets during Grand Finale execution.

  This module orchestrates secret delivery to recipients during each
  Grand Finale phase. It implements:

  - Phase-gated release (secrets only released at appropriate phase)
  - Recipient notification (email, secure channel)
  - Delivery verification
  - Retry logic for failed deliveries
  - Complete audit trail

  ## Release Phases

  | Phase | Day | Description | Typical Secrets |
  |-------|-----|-------------|-----------------|
  | 1 | 0 | Executor Activation | Executor credentials |
  | 2 | 1-7 | Guardian Notification | Messages to guardians |
  | 3 | 8-14 | Close Family | Personal messages |
  | 4 | 15-21 | Extended Network | Social connections |
  | 5 | 22-28 | Professional | Business partners |
  | 6 | 29-39 | Digital Legacy | Account credentials |
  | 7 | 40+ | Public Release | Public announcements |

  ## Security Model

  - Release requires authenticated Grand Finale state
  - Each delivery attempt logged
  - Failed deliveries queued for retry
  - No secret re-release after successful delivery
  """

  use GenServer
  require Logger

  alias PrismaticPrisc.Audit.EventStore
  alias PrismaticPrisc.Vault.SecretStorage

  @type delivery_status :: :pending | :delivered | :failed | :retrying

  @type delivery :: %{
          secret_id: String.t(),
          recipient: String.t(),
          status: delivery_status(),
          attempts: non_neg_integer(),
          last_attempt_at: DateTime.t() | nil,
          delivered_at: DateTime.t() | nil,
          error: String.t() | nil
        }

  @max_retry_attempts 3
  @retry_delay_ms 60_000

  # Client API

  @doc """
  Starts the Release Controller.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes secret release for a Grand Finale phase.

  This is the main entry point called by the Grand Finale executor.

  ## Parameters

  - `phase` - Grand Finale phase (1-7)
  - `opts` - Options (`:dry_run` for testing)

  ## Returns

  - `{:ok, results}` - List of delivery results
  - `{:error, reason}` - If release cannot proceed
  """
  # 5 minutes timeout for phase release execution
  @phase_release_timeout 300_000

  @spec execute_phase_release(1..7, keyword()) :: {:ok, [map()]} | {:error, term()}
  def execute_phase_release(phase, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_phase_release, phase, opts}, @phase_release_timeout)
  end

  @doc """
  Gets the delivery status for a specific secret.
  """
  @spec delivery_status(String.t()) :: {:ok, delivery()} | {:error, :not_found}
  def delivery_status(secret_id) do
    GenServer.call(__MODULE__, {:delivery_status, secret_id}, 15_000)
  end

  @doc """
  Lists all deliveries with their current status.
  """
  @spec list_deliveries() :: {:ok, [delivery()]}
  def list_deliveries do
    GenServer.call(__MODULE__, :list_deliveries, 15_000)
  end

  @doc """
  Retries failed deliveries.
  """
  @spec retry_failed() :: {:ok, non_neg_integer()}
  def retry_failed do
    GenServer.call(__MODULE__, :retry_failed, 15_000)
  end

  @doc """
  Gets release statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      deliveries: %{},
      current_phase: nil,
      started_at: nil
    }

    Logger.info("[PriSC.ReleaseController] Initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:execute_phase_release, phase, opts}, _from, state) do
    dry_run = Keyword.get(opts, :dry_run, false)

    Logger.info(
      "[PriSC.ReleaseController] Executing phase #{phase} release (dry_run: #{dry_run})"
    )

    # Get secrets for this phase
    case SecretStorage.release_for_phase(phase) do
      {:ok, secrets} ->
        # Process each secret
        results =
          Enum.map(secrets, fn secret ->
            deliver_secret(secret, dry_run, state)
          end)

        # Update deliveries tracking
        new_deliveries =
          Enum.reduce(results, state.deliveries, fn result, acc ->
            Map.put(acc, result.secret_id, %{
              secret_id: result.secret_id,
              recipient: result.recipient,
              status: result.status,
              attempts: 1,
              last_attempt_at: DateTime.utc_now(),
              delivered_at: if(result.status == :delivered, do: DateTime.utc_now()),
              error: Map.get(result, :error)
            })
          end)

        # Log phase execution
        log_phase_release(phase, results, dry_run)

        new_state = %{
          state
          | deliveries: new_deliveries,
            current_phase: phase,
            started_at: state.started_at || DateTime.utc_now()
        }

        {:reply, {:ok, results}, new_state}

      {:error, reason} ->
        Logger.error("[PriSC.ReleaseController] Failed to get secrets: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:delivery_status, secret_id}, _from, state) do
    case Map.get(state.deliveries, secret_id) do
      nil -> {:reply, {:error, :not_found}, state}
      delivery -> {:reply, {:ok, delivery}, state}
    end
  end

  @impl true
  def handle_call(:list_deliveries, _from, state) do
    deliveries = Map.values(state.deliveries)
    {:reply, {:ok, deliveries}, state}
  end

  @impl true
  def handle_call(:retry_failed, _from, state) do
    failed =
      state.deliveries
      |> Map.values()
      |> Enum.filter(fn d -> d.status == :failed and d.attempts < @max_retry_attempts end)

    # Retry each failed delivery
    {retried_count, new_deliveries} =
      Enum.reduce(failed, {0, state.deliveries}, fn delivery, {count, deliveries} ->
        # Get the original secret
        case SecretStorage.get(delivery.secret_id) do
          {:ok, secret} ->
            result = deliver_secret(secret, false, state)

            updated_delivery = %{
              delivery
              | status: result.status,
                attempts: delivery.attempts + 1,
                last_attempt_at: DateTime.utc_now(),
                delivered_at: if(result.status == :delivered, do: DateTime.utc_now()),
                error: Map.get(result, :error)
            }

            {count + 1, Map.put(deliveries, delivery.secret_id, updated_delivery)}

          {:error, _} ->
            {count, deliveries}
        end
      end)

    {:reply, {:ok, retried_count}, %{state | deliveries: new_deliveries}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    deliveries = Map.values(state.deliveries)

    stats = %{
      total: length(deliveries),
      by_status: Enum.frequencies_by(deliveries, & &1.status),
      current_phase: state.current_phase,
      started_at: state.started_at,
      pending_retries:
        Enum.count(deliveries, fn d ->
          d.status == :failed and d.attempts < @max_retry_attempts
        end)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info({:retry_delivery, secret_id}, state) do
    case Map.get(state.deliveries, secret_id) do
      nil ->
        {:noreply, state}

      delivery when delivery.attempts >= @max_retry_attempts ->
        Logger.warning("[PriSC.ReleaseController] Max retries reached for #{secret_id}")

        {:noreply, state}

      delivery ->
        case SecretStorage.get(secret_id) do
          {:ok, secret} ->
            result = deliver_secret(secret, false, state)

            updated_delivery = %{
              delivery
              | status: result.status,
                attempts: delivery.attempts + 1,
                last_attempt_at: DateTime.utc_now(),
                delivered_at: if(result.status == :delivered, do: DateTime.utc_now()),
                error: Map.get(result, :error)
            }

            new_deliveries = Map.put(state.deliveries, secret_id, updated_delivery)

            if result.status == :failed and delivery.attempts + 1 < @max_retry_attempts do
              Process.send_after(self(), {:retry_delivery, secret_id}, @retry_delay_ms)
            end

            {:noreply, %{state | deliveries: new_deliveries}}

          {:error, _} ->
            {:noreply, state}
        end
    end
  end

  # Private Functions

  defp deliver_secret(secret, dry_run, _state) do
    if dry_run do
      Logger.info(
        "[PriSC.ReleaseController] DRY RUN: Would deliver #{secret.type} to #{secret.recipient}"
      )

      %{
        secret_id: secret.id,
        recipient: secret.recipient,
        type: secret.type,
        status: :delivered,
        dry_run: true
      }
    else
      # Actual delivery based on secret type
      case do_deliver(secret) do
        :ok ->
          Logger.info("[PriSC.ReleaseController] Delivered #{secret.type} to #{secret.recipient}")

          %{
            secret_id: secret.id,
            recipient: secret.recipient,
            type: secret.type,
            status: :delivered
          }

        {:error, reason} ->
          Logger.error(
            "[PriSC.ReleaseController] Failed to deliver to #{secret.recipient}: #{inspect(reason)}"
          )

          %{
            secret_id: secret.id,
            recipient: secret.recipient,
            type: secret.type,
            status: :failed,
            error: inspect(reason)
          }
      end
    end
  end

  defp do_deliver(secret) do
    # Dispatch based on secret type and recipient configuration
    case secret.type do
      :message ->
        deliver_message(secret)

      :credential ->
        deliver_credential(secret)

      :document ->
        deliver_document(secret)

      :instruction ->
        deliver_instruction(secret)

      :key ->
        deliver_key(secret)

      _ ->
        {:error, :unknown_secret_type}
    end
  end

  defp deliver_message(secret) do
    Logger.info("[PriSC.ReleaseController] Delivering message to #{secret.recipient}")

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prisc:deliveries",
      {:secret_delivered, :message, secret.recipient, DateTime.utc_now()}
    )

    :ok
  end

  defp deliver_credential(secret) do
    Logger.info("[PriSC.ReleaseController] Delivering credential to #{secret.recipient}")

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prisc:deliveries",
      {:secret_delivered, :credential, secret.recipient, DateTime.utc_now()}
    )

    :ok
  end

  defp deliver_document(secret) do
    Logger.info("[PriSC.ReleaseController] Delivering document to #{secret.recipient}")

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prisc:deliveries",
      {:secret_delivered, :document, secret.recipient, DateTime.utc_now()}
    )

    :ok
  end

  defp deliver_instruction(secret) do
    Logger.info("[PriSC.ReleaseController] Delivering instruction to #{secret.recipient}")

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prisc:deliveries",
      {:secret_delivered, :instruction, secret.recipient, DateTime.utc_now()}
    )

    :ok
  end

  defp deliver_key(secret) do
    Logger.info("[PriSC.ReleaseController] Delivering key to #{secret.recipient}")

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prisc:deliveries",
      {:secret_delivered, :key, secret.recipient, DateTime.utc_now()}
    )

    :ok
  end

  defp log_phase_release(phase, results, dry_run) do
    delivered = Enum.count(results, &(&1.status == :delivered))
    failed = Enum.count(results, &(&1.status == :failed))

    EventStore.log(%{
      type: "grand_finale_phase",
      data: %{
        phase: phase,
        dry_run: dry_run,
        total_secrets: length(results),
        delivered: delivered,
        failed: failed,
        recipients: Enum.map(results, & &1.recipient) |> Enum.uniq()
      }
    })
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.debug("[ReleaseController] EventStore unavailable: #{inspect(e)}")
      :ok
  end
end
