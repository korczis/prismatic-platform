defmodule Prismatic.Prompts.PromptExecutor do
  @moduledoc """
  GenServer worker that processes prompt runs from the queue.

  Each executor polls the queue for work, executes prompts via LLM clients,
  streams results via PubSub, and writes results to database and Blackboard.
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.LLM.Client
  alias Prismatic.Prompts.{PromptQueue, PromptRun}
  alias Prismatic.Repo

  @poll_interval :timer.seconds(1)
  @max_db_backoff_ms 60_000

  defstruct [
    :worker_id,
    :current_run,
    :task_ref,
    processed_count: 0,
    error_count: 0,
    consecutive_db_failures: 0,
    last_activity: nil
  ]

  @type t :: %__MODULE__{
          worker_id: String.t(),
          current_run: String.t() | nil,
          task_ref: reference() | nil,
          processed_count: non_neg_integer(),
          error_count: non_neg_integer(),
          consecutive_db_failures: non_neg_integer(),
          last_activity: DateTime.t() | nil
        }

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    worker_id = Keyword.get(opts, :worker_id, generate_worker_id())
    opts = Keyword.put(opts, :worker_id, worker_id)
    name = {:via, Registry, {Prismatic.Prompts.ExecutorRegistry, worker_id}}
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Get worker statistics.
  """
  @spec stats(term()) :: term()
  def stats(worker_id) do
    GenServer.call(
      {:via, Registry, {Prismatic.Prompts.ExecutorRegistry, worker_id}},
      :stats,
      15_000
    )
  rescue
    _ in [ArgumentError, ErlangError, RuntimeError] -> {:error, :not_found}
  end

  @doc """
  Get status of all running executors.
  """
  @spec list_executors() :: list()
  def list_executors do
    Registry.select(Prismatic.Prompts.ExecutorRegistry, [
      {{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}
    ])
    |> Enum.map(fn {worker_id, _pid} ->
      case stats(worker_id) do
        {:error, :not_found} -> nil
        stats -> Map.put(stats, :worker_id, worker_id)
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Create multiple executor child specs for supervision.
  """
  @spec child_specs(term()) :: term()
  def child_specs(count \\ 2) do
    1..count
    |> Enum.map(fn index ->
      worker_id = "executor-#{index}"

      %{
        id: {__MODULE__, worker_id},
        start: {__MODULE__, :start_link, [[worker_id: worker_id]]},
        restart: :permanent,
        type: :worker
      }
    end)
  end

  ## Server Callbacks

  @impl GenServer
  def init(opts) do
    worker_id = Keyword.fetch!(opts, :worker_id)

    # Start polling for work
    schedule_poll()

    state = %__MODULE__{
      worker_id: worker_id,
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("PromptExecutor #{worker_id} started")
    {:ok, state}
  end

  @impl GenServer
  def handle_info(:poll, state) do
    if state.current_run == nil do
      try do
        case PromptQueue.take() do
          {:ok, run_id} ->
            Logger.debug("Worker #{state.worker_id} picked up run #{run_id}")
            schedule_poll()
            new_state = start_execution(run_id, %{state | consecutive_db_failures: 0})
            {:noreply, new_state}

          :empty ->
            schedule_poll()
            {:noreply, %{state | consecutive_db_failures: 0}}
        end
      rescue
        e in [DBConnection.ConnectionError, DBConnection.OwnershipError] ->
          # Why: PromptQueue.take/0 → dequeue/1 wraps Repo.transaction; pool exhaustion
          # raises DBConnection.ConnectionError. Crashing here triggers supervisor restart
          # which re-attempts a transaction against the still-starved pool — death spiral.
          handle_db_failure(state, e)
      catch
        :exit, {:timeout, _} = reason ->
          handle_db_failure(state, {:exit, reason})
      end
    else
      schedule_poll()
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({ref, result}, %{task_ref: ref} = state) do
    # Task completed
    Process.demonitor(ref, [:flush])
    handle_execution_result(result, state)
  end

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _pid, reason}, %{task_ref: ref} = state) do
    # Task crashed
    handle_execution_error(reason, state)
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      worker_id: state.worker_id,
      current_run: state.current_run,
      processed_count: state.processed_count,
      error_count: state.error_count,
      last_activity: state.last_activity,
      status: if(state.current_run, do: :busy, else: :idle)
    }

    {:reply, stats, state}
  end

  ## Private Functions

  defp handle_db_failure(state, error) do
    failures = state.consecutive_db_failures + 1
    backoff_ms = compute_backoff(failures)

    Logger.warning(
      "PromptExecutor #{state.worker_id}: DB unavailable (attempt #{failures}), " <>
        "backing off #{backoff_ms}ms — #{inspect(error)}"
    )

    Process.send_after(self(), :poll, backoff_ms)
    {:noreply, %{state | consecutive_db_failures: failures}}
  end

  # 1s → 2s → 4s → 8s → 16s → 32s → 60s (capped)
  defp compute_backoff(failures) do
    @poll_interval
    |> Kernel.*(:math.pow(2, min(failures - 1, 6)))
    |> round()
    |> min(@max_db_backoff_ms)
  end

  defp schedule_poll do
    Process.send_after(self(), :poll, @poll_interval)
  end

  defp generate_worker_id do
    "executor-#{:erlang.unique_integer([:positive])}"
  end

  defp start_execution(run_id, state) do
    # Load prompt run from database
    case Repo.get(PromptRun, run_id) do
      nil ->
        Logger.error("PromptRun #{run_id} not found")
        PromptQueue.complete(run_id)
        state

      prompt_run ->
        # Start execution task
        task =
          Task.async(fn ->
            execute_prompt_run(prompt_run)
          end)

        # Broadcast start event
        broadcast_event(run_id, :start, %{
          worker_id: state.worker_id,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

        %{
          state
          | current_run: run_id,
            task_ref: task.ref,
            last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp execute_prompt_run(prompt_run) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Resolve template with variables
      resolved_prompt = resolve_template(prompt_run.template || "", prompt_run.params_used)

      # Execute via LLM client
      client = prompt_run.client_id || "local"
      model = determine_model(client)

      stream_fun = fn chunk ->
        broadcast_chunk(prompt_run.id, chunk)
      end

      case Client.run(client, resolved_prompt, model: model, stream: stream_fun) do
        {:ok, result, usage} ->
          duration = System.monotonic_time(:millisecond) - start_time

          {:ok,
           %{
             resolved_prompt: resolved_prompt,
             result: result,
             token_usage: usage,
             duration_ms: duration
           }}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error in [ArgumentError, ErlangError, RuntimeError, KeyError, MatchError] ->
        {:error, Exception.message(error)}
    end
  end

  defp resolve_template(template, variables) when is_map(variables) do
    Enum.reduce(variables, template, fn {key, value}, acc ->
      pattern = "{{#{key}}}"
      String.replace(acc, pattern, to_string(value))
    end)
  end

  defp resolve_template(template, _), do: template

  defp determine_model("claude"), do: "claude-3-5-sonnet-20241022"
  defp determine_model("openrouter"), do: "anthropic/claude-3.5-sonnet"
  defp determine_model(_), do: "llama3.1-8b"

  defp handle_execution_result(result, state) do
    run_id = state.current_run

    case result do
      {:ok, execution_data} ->
        # Update database
        case Repo.get(PromptRun, run_id) do
          nil ->
            Logger.error("PromptRun #{run_id} not found during completion")

          prompt_run ->
            changeset =
              PromptRun.complete_changeset(prompt_run, %{
                tokens_in: get_in(execution_data, [:token_usage, :input_tokens]) || 0,
                tokens_out: get_in(execution_data, [:token_usage, :output_tokens]) || 0,
                latency_ms: execution_data.duration_ms,
                params_used:
                  Map.put(
                    prompt_run.params_used,
                    "resolved_prompt",
                    execution_data.resolved_prompt
                  ),
                finished_at: DateTime.utc_now() |> DateTime.truncate(:second)
              })

            case Repo.update(changeset) do
              {:ok, updated_run} ->
                # Write to Blackboard
                write_to_blackboard(run_id, execution_data, updated_run)

                # Broadcast completion
                broadcast_event(run_id, :complete, %{
                  result: execution_data.result,
                  duration_ms: execution_data.duration_ms,
                  token_usage: execution_data.token_usage
                })

                Logger.info("Completed run #{run_id} in #{execution_data.duration_ms}ms")

              {:error, reason} ->
                Logger.error("Failed to update PromptRun #{run_id}: #{inspect(reason)}")
            end
        end

        # Mark as completed in queue
        PromptQueue.complete(run_id)

        new_state = %{
          state
          | current_run: nil,
            task_ref: nil,
            processed_count: state.processed_count + 1,
            last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:noreply, new_state}

      {:error, reason} ->
        handle_execution_error(reason, state)
    end
  end

  defp handle_execution_error(reason, state) do
    run_id = state.current_run
    error_message = to_string(reason)

    Logger.error("Execution failed for run #{run_id}: #{error_message}")

    # Update database with error
    case Repo.get(PromptRun, run_id) do
      nil ->
        Logger.error("PromptRun #{run_id} not found during error handling")

      prompt_run ->
        changeset =
          PromptRun.error_changeset(prompt_run, %{
            finished_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        Repo.update(changeset)
    end

    # Broadcast error
    broadcast_event(run_id, :error, %{
      error: error_message,
      worker_id: state.worker_id
    })

    # Handle retry logic
    case PromptQueue.fail(run_id, error_message) do
      {:retry, retry_count} ->
        Logger.info("Run #{run_id} will be retried (attempt #{retry_count})")

      :ok ->
        Logger.info("Run #{run_id} permanently failed after max retries")
    end

    new_state = %{
      state
      | current_run: nil,
        task_ref: nil,
        error_count: state.error_count + 1,
        last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:noreply, new_state}
  end

  defp broadcast_event(run_id, event_type, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prompt_run:#{run_id}",
      {event_type, data}
    )
  end

  defp broadcast_chunk(run_id, chunk) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "prompt_run:#{run_id}",
      {:chunk, %{content: chunk, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}}
    )
  end

  defp write_to_blackboard(run_id, execution_data, prompt_run) do
    blackboard_data = %{
      type: :prompt_run,
      run_id: run_id,
      prompt_name: prompt_run.agent_id || "unknown",
      client: prompt_run.client_id,
      result: execution_data.result,
      token_usage: execution_data.token_usage,
      duration_ms: execution_data.duration_ms,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    try do
      # Use post_frame instead of write_frame (correct Blackboard API)
      Blackboard.post_frame(blackboard_data)
    rescue
      error in [ArgumentError, ErlangError, RuntimeError] ->
        Logger.error("Failed to write to Blackboard for run #{run_id}: #{inspect(error)}")
    end
  end
end
