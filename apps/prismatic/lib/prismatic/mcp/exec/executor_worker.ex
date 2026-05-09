defmodule Prismatic.MCP.Exec.ExecutorWorker do
  @moduledoc """
  GenServer pro zpracování durable prompt queue.

  Zodpovědnosti:
  - Polling durable queue pro nové položky
  - Vykonání LLM požadavků přes klienty
  - Aktualizace stavu v queue (succeeded/failed)
  - Integrace s Blackboard pro tracking

  ## Konfigurace

      config :prismatic, :executor_worker,
        poll_interval_ms: 1000,
        max_retries: 3
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  alias Prismatic.Prompts.PromptQueue

  @type worker_id :: String.t()

  @type state :: %{
          worker_id: worker_id(),
          poll_interval: pos_integer(),
          max_retries: pos_integer(),
          running: boolean(),
          consecutive_db_failures: non_neg_integer()
        }

  @default_poll_interval 1000
  @default_max_retries 3
  # Why: when DB pool is exhausted, dequeue raises DBConnection.ConnectionError.
  # Crashing+restarting in tight loop only worsens pool starvation. Back off
  # exponentially up to @max_backoff_ms so the GenServer survives and gives
  # the pool room to recover. Reset on first successful poll.
  @max_backoff_ms 60_000

  ## Public API

  @doc """
  Start ExecutorWorker GenServer.

  ## Options
    - `:worker_id` - Unique worker identifier (default: auto-generated)
    - `:poll_interval` - Polling interval in ms (default: 1000)
    - `:max_retries` - Maximum retry attempts (default: 3)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    worker_id = Keyword.get(opts, :worker_id, generate_worker_id())
    GenServer.start_link(__MODULE__, opts, name: via_tuple(worker_id))
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    worker_id = Keyword.get(opts, :worker_id, generate_worker_id())
    poll_interval = Keyword.get(opts, :poll_interval, @default_poll_interval)
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)

    state = %{
      worker_id: worker_id,
      poll_interval: poll_interval,
      max_retries: max_retries,
      running: false,
      consecutive_db_failures: 0
    }

    Logger.info("ExecutorWorker starting: #{worker_id}")

    # Scheduled první poll
    schedule_poll(poll_interval)

    {:ok, state}
  end

  @impl GenServer
  def handle_info(:poll, %{running: true} = state) do
    # Pokud už běží execution, přeskoč a naplánuj další
    schedule_poll(state.poll_interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:poll, %{running: false} = state) do
    try do
      case PromptQueue.dequeue(state.worker_id) do
        {:ok, nil} ->
          schedule_poll(state.poll_interval)
          {:noreply, %{state | consecutive_db_failures: 0}}

        {:ok, item} ->
          Logger.debug("ExecutorWorker #{state.worker_id}: dequeued #{item.uuid}")
          new_state = %{state | running: true, consecutive_db_failures: 0}
          Task.start(fn -> execute_item(item, state) end)
          schedule_poll(state.poll_interval)
          {:noreply, new_state}

        {:error, reason} ->
          Logger.error("ExecutorWorker #{state.worker_id}: dequeue error: #{inspect(reason)}")
          schedule_poll(state.poll_interval)
          {:noreply, %{state | consecutive_db_failures: 0}}
      end
    rescue
      e in [DBConnection.ConnectionError, DBConnection.OwnershipError] ->
        # Why: DBConnection.ConnectionError fires when pool is exhausted (queue_timeout).
        # Crashing here triggers supervisor restart, which fires another transaction,
        # which queues behind the same starved pool — death spiral. Back off instead.
        handle_db_failure(state, e)
    catch
      :exit, {:timeout, _} = reason ->
        handle_db_failure(state, {:exit, reason})
    end
  end

  defp handle_db_failure(state, error) do
    failures = state.consecutive_db_failures + 1
    backoff_ms = compute_backoff(failures, state.poll_interval)

    Logger.warning(
      "ExecutorWorker #{state.worker_id}: DB unavailable (attempt #{failures}), " <>
        "backing off #{backoff_ms}ms — #{inspect(error)}"
    )

    schedule_poll(backoff_ms)
    {:noreply, %{state | consecutive_db_failures: failures}}
  end

  # 1s → 2s → 4s → 8s → 16s → 32s → 60s (capped)
  defp compute_backoff(failures, base_interval) do
    base_interval
    |> Kernel.*(:math.pow(2, min(failures - 1, 6)))
    |> round()
    |> min(@max_backoff_ms)
  end

  ## Private Functions

  defp generate_worker_id do
    "executor-#{:erlang.phash2(self())}-#{System.system_time(:millisecond)}"
  end

  defp via_tuple(worker_id) do
    {:via, Registry, {Prismatic.MCP.Exec.WorkerRegistry, worker_id}}
  end

  defp schedule_poll(interval) do
    Process.send_after(self(), :poll, interval)
  end

  defp execute_item(item, state) do
    do_execute_item(item, state)
  rescue
    exception in [ArgumentError, ErlangError, RuntimeError, KeyError, MatchError] ->
      Logger.error(
        "ExecutorWorker #{state.worker_id}: crashed #{item.uuid} - #{inspect(exception)}"
      )

      error_map = %{
        reason: "exception",
        exception: Exception.message(exception),
        stacktrace: Exception.format_stacktrace(__STACKTRACE__),
        worker_id: state.worker_id
      }

      PromptQueue.mark_failed(item.uuid, error_map, %{crashed: true})
  after
    # Reset running state after execution
    GenServer.cast(self(), :reset_running)
  end

  @impl GenServer
  def handle_cast(:reset_running, state) do
    {:noreply, %{state | running: false}}
  end

  defp do_execute_item(item, state) do
    Logger.info("ExecutorWorker #{state.worker_id}: executing #{item.uuid}")
    start_time = System.monotonic_time(:millisecond)

    # Prepare prompt and client
    {prompt_text, client_name} = prepare_prompt(item)
    client_module = resolve_client(client_name)

    # Build prompt map for new execute/2 interface
    prompt_map = %{
      prompt: prompt_text,
      context: Map.get(item.payload, "context", %{})
    }

    opts_map = %{
      timeout: Map.get(item.payload, "timeout", 30_000)
    }

    # Execute LLM call
    case client_module.execute(prompt_map, opts_map) do
      {:ok, result} ->
        elapsed_ms = System.monotonic_time(:millisecond) - start_time
        metrics = %{elapsed_ms: elapsed_ms, worker_id: state.worker_id}

        PromptQueue.mark_succeeded(item.uuid, result, metrics)
        Logger.info("ExecutorWorker #{state.worker_id}: succeeded #{item.uuid} (#{elapsed_ms}ms)")

      {:error, reason} ->
        elapsed_ms = System.monotonic_time(:millisecond) - start_time
        error_map = %{reason: inspect(reason), worker_id: state.worker_id}
        metrics = %{elapsed_ms: elapsed_ms, failed: true}

        PromptQueue.mark_failed(item.uuid, error_map, metrics)

        Logger.error(
          "ExecutorWorker #{state.worker_id}: failed #{item.uuid} - #{inspect(reason)}"
        )
    end
  end

  defp prepare_prompt(item) do
    prompt_text = Map.get(item.payload, "prompt") || Map.get(item.payload, :prompt, "")
    client_name = Map.get(item.payload, "client") || Map.get(item.payload, :client, "default")

    {prompt_text, client_name}
  end

  defp resolve_client("default"), do: Prismatic.LLM.Clients.Default
  defp resolve_client("claude"), do: Prismatic.LLM.Clients.Claude
  defp resolve_client("openrouter"), do: Prismatic.LLM.Clients.OpenRouter
  defp resolve_client("local"), do: Prismatic.LLM.Clients.Local
  defp resolve_client(_unknown), do: Prismatic.LLM.Clients.Default
end
