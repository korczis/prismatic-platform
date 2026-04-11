defmodule AppIde.Claude.Relay do
  @moduledoc """
  Main Claude Code relay -- bridges browser IDE sessions to the local
  Claude Code CLI subscription.

  The Relay orchestrates the full lifecycle of Claude Code interactions:

  1. Accepts job requests from LiveView or the job executor
  2. Validates parameters and builds a typed job spec
  3. Spawns an isolated Claude Code CLI process via ProcessManager
  4. Streams stdout/stderr through the StreamParser in real time
  5. Broadcasts parsed events and artifacts to the session via PubSub
  6. Records completion status and artifacts for later retrieval

  ## Subscription Preservation

  This relay invokes the `claude` CLI binary directly, which authenticates
  through the local Claude Pro/Max subscription (OAuth token stored in
  `~/.claude/`). No API key is used. The environment variable
  `ANTHROPIC_API_KEY` is explicitly stripped from spawned processes to
  prevent any accidental API billing.

  ## Architecture

  ```
  LiveView  --(submit_job)--> Relay GenServer
                                 |
                        JobTypes.build/1
                                 |
                       ProcessManager.spawn_process/4
                                 |
                          claude CLI (Port)
                                 |
                     StreamParser.feed/2 (per chunk)
                                 |
                   PubSub.broadcast (per event)
                                 |
                      LiveView handle_info
  ```

  ## PubSub Topics

  - `"claude:session:<session_id>"` - All events for a session
  - Messages: `{:claude_stream, job_id, event}`, `{:claude_complete, job_id, result}`,
              `{:claude_artifacts, job_id, [artifact]}`
  """

  use GenServer

  require Logger

  alias AppIde.Claude.{JobTypes, ProcessManager, StreamParser}

  @type relay_job :: %{
          job_id: String.t(),
          session_id: String.t(),
          process_id: String.t() | nil,
          spec: JobTypes.job_spec(),
          parser: StreamParser.parser_state(),
          status: :pending | :running | :completed | :failed,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          artifacts: [StreamParser.artifact()],
          error: term() | nil
        }

  @table_name :app_ide_claude_relay_jobs
  @max_concurrent_relay_jobs 3

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Submits a Claude Code relay job for execution.

  Validates parameters, builds the job spec, and spawns the CLI process.
  Streams output to the session via PubSub in real time.

  Returns `{:ok, job_id}` on successful submission, or `{:error, reason}`.

  ## Parameters

  - `session_id` - The IDE session that owns this job
  - `params` - Job parameters (must include `:type` and `:workspace`)

  ## Examples

      {:ok, job_id} = Relay.submit_job("ses_abc123", %{
        type: :analyze,
        workspace: "/path/to/project",
        file_path: "lib/app.ex"
      })
  """
  @spec submit_job(String.t(), JobTypes.job_params()) ::
          {:ok, String.t()} | {:error, term()}
  def submit_job(session_id, params) do
    GenServer.call(__MODULE__, {:submit, session_id, params}, 15_000)
  end

  @doc """
  Cancels a running relay job, killing the underlying CLI process.
  """
  @spec cancel_job(String.t()) :: :ok | {:error, term()}
  def cancel_job(job_id) do
    GenServer.call(__MODULE__, {:cancel, job_id}, 15_000)
  end

  @doc """
  Returns the current state of a relay job.
  """
  @spec get_job(String.t()) :: {:ok, relay_job()} | {:error, :not_found}
  def get_job(job_id) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all relay jobs for a session.
  """
  @spec list_jobs(String.t()) :: [relay_job()]
  def list_jobs(session_id) do
    :ets.tab2list(@table_name)
    |> Enum.filter(fn {_id, entry} -> entry.session_id == session_id end)
    |> Enum.map(fn {_id, entry} -> entry end)
    |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
  end

  @doc """
  Returns artifacts extracted from a completed job.
  """
  @spec get_artifacts(String.t()) :: {:ok, [StreamParser.artifact()]} | {:error, :not_found}
  def get_artifacts(job_id) do
    case get_job(job_id) do
      {:ok, job} -> {:ok, job.artifacts}
      error -> error
    end
  end

  # Server callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [
            :public,
            :named_table,
            :set,
            {:read_concurrency, true}
          ])

        ref ->
          ref
      end

    Logger.info("[AppIde.Claude.Relay] Initialized with ETS table #{inspect(table)}")
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:submit, session_id, params}, _from, state) do
    with :ok <- check_concurrency(session_id),
         :ok <- validate_workspace(params),
         {:ok, spec} <- JobTypes.build(params) do
      job_id = generate_job_id()
      relay_pid = self()

      on_output = fn data ->
        send(relay_pid, {:process_output, job_id, data})
      end

      on_complete = fn result ->
        send(relay_pid, {:process_complete, job_id, result})
      end

      case ProcessManager.spawn_process(job_id, session_id, spec,
             on_output: on_output,
             on_complete: on_complete
           ) do
        {:ok, process_id} ->
          entry = %{
            job_id: job_id,
            session_id: session_id,
            process_id: process_id,
            spec: spec,
            parser: StreamParser.new(),
            status: :running,
            started_at: DateTime.utc_now(),
            completed_at: nil,
            artifacts: [],
            error: nil
          }

          :ets.insert(@table_name, {job_id, entry})

          broadcast(session_id, {:claude_stream, job_id, {:status, :running}})

          :telemetry.execute(
            [:app_ide, :claude, :relay, :submitted],
            %{count: 1},
            %{job_id: job_id, session_id: session_id, type: spec.type}
          )

          {:reply, {:ok, job_id}, state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    else
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:cancel, job_id}, _from, state) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] when entry.status == :running ->
        if entry.process_id do
          ProcessManager.kill_process(entry.process_id)
        end

        updated = %{entry | status: :failed, completed_at: DateTime.utc_now(), error: :cancelled}
        :ets.insert(@table_name, {job_id, updated})
        broadcast(entry.session_id, {:claude_complete, job_id, {:error, :cancelled}})
        {:reply, :ok, state}

      [{^job_id, _entry}] ->
        {:reply, {:error, :not_running}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_info({:process_output, job_id, {:stdout, data}}, state) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] ->
        {events, updated_parser} = StreamParser.feed(entry.parser, data)

        Enum.each(events, fn event ->
          broadcast(entry.session_id, {:claude_stream, job_id, event})
        end)

        updated = %{entry | parser: updated_parser}
        :ets.insert(@table_name, {job_id, updated})

      [] ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:process_complete, job_id, result}, state) do
    case :ets.lookup(@table_name, job_id) do
      [{^job_id, entry}] ->
        # Finalize the parser to flush any buffered data
        {final_events, final_parser} = StreamParser.finalize(entry.parser)

        Enum.each(final_events, fn event ->
          broadcast(entry.session_id, {:claude_stream, job_id, event})
        end)

        # Extract artifacts from the accumulated text
        artifacts = StreamParser.extract_artifacts(final_parser)

        {status, error} =
          case result do
            {:ok, 0} -> {:completed, nil}
            {:ok, code} -> {:failed, {:exit_code, code}}
            {:error, reason} -> {:failed, reason}
          end

        updated = %{
          entry
          | parser: final_parser,
            status: status,
            completed_at: DateTime.utc_now(),
            artifacts: artifacts,
            error: error
        }

        :ets.insert(@table_name, {job_id, updated})

        broadcast(entry.session_id, {:claude_complete, job_id, result})

        if artifacts != [] do
          broadcast(entry.session_id, {:claude_artifacts, job_id, artifacts})
        end

        :telemetry.execute(
          [:app_ide, :claude, :relay, :completed],
          %{count: 1, artifact_count: length(artifacts)},
          %{job_id: job_id, session_id: entry.session_id, status: status}
        )

      [] ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private helpers

  defp check_concurrency(session_id) do
    max = Application.get_env(:app_ide, :max_concurrent_relay_jobs, @max_concurrent_relay_jobs)

    current =
      :ets.tab2list(@table_name)
      |> Enum.count(fn {_id, entry} ->
        entry.session_id == session_id and entry.status == :running
      end)

    if current < max do
      :ok
    else
      {:error, :max_concurrent_relay_jobs}
    end
  end

  defp validate_workspace(%{workspace: workspace}) when is_binary(workspace) do
    if AppIde.workspace_allowed?(workspace) do
      :ok
    else
      {:error, :workspace_not_allowed}
    end
  end

  defp validate_workspace(_), do: {:error, :workspace_required}

  defp broadcast(session_id, message) do
    Phoenix.PubSub.broadcast(
      AppIde.PubSub,
      "claude:session:#{session_id}",
      message
    )
  end

  defp generate_job_id do
    "claude_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
