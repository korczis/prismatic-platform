defmodule PrismaticOsintCore.ToolRunStore do
  @moduledoc """
  Dual-layer store for OSINT tool execution history.

  Uses ETS for real-time in-memory access and PostgreSQL (via Ecto)
  for persistent audit trail. Every tool execution is recorded with:
  - Tool slug, user ID, query, parameters
  - Execution status transitions
  - Full result or error
  - Timestamps
  - Provenance artifact linkage (ADR-028 Provenance Spine)

  ## Provenance (ADR-028 Workstreams 1 + 4)

  When a run transitions to `:completed` with a result, the raw response is
  persisted as an append-only `provenance_artifacts` row and the tool run row
  is upserted with `artifact_id` + `content_hash` in a single Ecto.Multi
  transaction with bounded retry. The ETS hot path stays synchronous and
  fast; only the PostgreSQL write is transactional.

  Failure semantics are explicit, never silent:
  - transaction fails after all retries -> `{:error, :provenance_write_failed}`
    and the ETS record is flagged `persistence: :failed`
  - repo not configured/started -> run is kept ETS-only, flagged
    `persistence: {:degraded, reason}`, and a
    `[:prismatic_osint_core, :provenance, :degraded]` telemetry event fires

  ## Usage

      {:ok, run} = ToolRunStore.create_run("czech-ares", TestModule, "Navigara", %{}, user_id: "user123")
      {:ok, updated} = ToolRunStore.update_run(run.id, %{status: :running})
      {:ok, updated} = ToolRunStore.update_run(run.id, %{status: :completed, result: results})
      {:ok, run} = ToolRunStore.get_run(run.id)
      {:ok, runs} = ToolRunStore.list_runs(tool_slug: "czech-ares")
  """

  use GenServer
  require Logger

  alias PrismaticOsintCore.ProvenanceArtifacts
  alias PrismaticOsintCore.ProvenanceAssertions
  alias PrismaticOsintCore.Schemas.ToolRun

  @runs_table :osint_runs
  @max_ets_runs_per_tool 100
  @valid_statuses [:pending, :running, :completed, :failed]

  @provenance_max_attempts 3
  @provenance_backoffs_ms [50, 150]

  @type run_status :: :pending | :running | :completed | :failed

  @typedoc """
  Provenance persistence state of a run:

  - `nil` - not yet at a completion checkpoint
  - `:persisted` - artifact + tool run row committed transactionally
  - `{:degraded, reason}` - repo unavailable; run is ETS-only (explicit, not silent)
  - `:failed` - transaction failed after all retries
  """
  @type persistence_state :: nil | :persisted | {:degraded, atom()} | :failed

  @type tool_run :: %{
          id: String.t(),
          tool_slug: String.t(),
          tool_module: String.t(),
          user_id: String.t() | nil,
          query: String.t(),
          params: map(),
          status: run_status(),
          result: term() | nil,
          error: term() | nil,
          artifact_id: String.t() | nil,
          content_hash: String.t() | nil,
          persistence: persistence_state(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil
        }

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new run record for a tool execution.

  Options:
  - `:user_id` - The user who initiated the run
  """
  @spec create_run(String.t(), module(), String.t(), map(), keyword()) :: {:ok, tool_run()}
  def create_run(tool_slug, tool_module, query, params \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:create_run, tool_slug, tool_module, query, params, opts}, 15_000)
  end

  @doc """
  Update an existing run record.

  The ETS record is always updated synchronously (hot path). When the update
  completes a run with a result, the raw response is additionally persisted
  as a provenance artifact together with the tool run row in one transaction
  with bounded retry (see module doc).

  Returns `{:ok, updated_run}` on success, `{:error, reason}` on failure.
  `{:error, :provenance_write_failed}` means the run result could not be
  durably recorded - callers MUST NOT report such a run as successful.
  """
  @spec update_run(String.t(), map()) ::
          {:ok, tool_run()}
          | {:error, :not_found | :invalid_update | :provenance_write_failed}
  def update_run(run_id, updates) do
    case GenServer.call(__MODULE__, {:update_run, run_id, updates}, 15_000) do
      {:ok, %{status: :completed, result: result} = run} when not is_nil(result) ->
        persist_completion(run)

      other ->
        other
    end
  end

  @doc """
  Get a specific run by ID.
  """
  @spec get_run(String.t() | nil) :: {:ok, tool_run()} | {:error, :not_found}
  def get_run(nil), do: {:error, :not_found}

  def get_run(run_id) do
    GenServer.call(__MODULE__, {:get_run, run_id}, 15_000)
  end

  @doc """
  List runs with optional filtering.

  Options:
  - `:tool_slug` - Filter by tool slug
  - `:user_id` - Filter by user ID
  - `:status` - Filter by run status
  - `:limit` - Maximum number of results (default: 20)
  """
  @spec list_runs(keyword()) :: {:ok, [tool_run()]}
  def list_runs(opts \\ []) do
    GenServer.call(__MODULE__, {:list_runs, opts}, 15_000)
  end

  @doc """
  Get run history for a tool, filtered by user_id.

  Options:
  - `:limit` - Maximum number of results
  """
  @spec get_history(String.t(), String.t(), keyword()) :: {:ok, [tool_run()]}
  def get_history(tool_slug, user_id, opts \\ []) when is_binary(user_id) do
    GenServer.call(__MODULE__, {:get_history, tool_slug, user_id, opts}, 15_000)
  end

  @doc """
  List runs from PostgreSQL for a specific tool and user.
  """
  @spec list_persistent_runs(String.t(), String.t() | nil, pos_integer()) :: {:ok, [ToolRun.t()]}
  def list_persistent_runs(tool_slug, user_id \\ nil, limit \\ 20) do
    GenServer.call(__MODULE__, {:list_persistent_runs, tool_slug, user_id, limit}, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    :ets.new(@runs_table, [:named_table, :public, :set, {:read_concurrency, true}])
    Logger.info("ToolRunStore started (ETS + PostgreSQL dual-layer)")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:create_run, tool_slug, tool_module, query, params, opts}, _from, state) do
    user_id = Keyword.get(opts, :user_id)
    entity_id = Keyword.get(opts, :entity_id)
    dd_case_id = Keyword.get(opts, :dd_case_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    run = %{
      id: Ecto.UUID.generate(),
      tool_slug: tool_slug,
      tool_module: Atom.to_string(tool_module),
      user_id: user_id,
      entity_id: entity_id,
      dd_case_id: dd_case_id,
      query: query,
      params: params,
      status: :pending,
      result: nil,
      error: nil,
      artifact_id: nil,
      content_hash: nil,
      persistence: nil,
      started_at: now,
      completed_at: nil
    }

    :ets.insert(@runs_table, {run.id, run})
    cleanup_old_ets_runs(tool_slug)

    persist_run_async(run)

    {:reply, {:ok, run}, state}
  end

  @impl true
  def handle_call({:update_run, run_id, updates}, _from, state) do
    case validate_updates(updates) do
      :ok ->
        case :ets.lookup(@runs_table, run_id) do
          [{^run_id, run}] ->
            # Filter out immutable fields that should not be changed after
            # creation, plus provenance fields owned by the transactional
            # completion path (attach_provenance).
            mutable_updates =
              Map.drop(updates, [
                :id,
                :tool_slug,
                :tool_module,
                :query,
                :started_at,
                :artifact_id,
                :content_hash,
                :persistence
              ])

            updated =
              run
              |> Map.merge(mutable_updates)
              |> maybe_set_completed_at(updates)

            :ets.insert(@runs_table, {run_id, updated})

            # Completions with a result are persisted transactionally by the
            # caller (persist_completion/1); everything else keeps the legacy
            # async best-effort persistence.
            if not completion_with_result?(updated) do
              persist_update_async(run_id, updated)
            end

            {:reply, {:ok, updated}, state}

          [] ->
            {:reply, {:error, :not_found}, state}
        end

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_run, run_id}, _from, state) do
    case :ets.lookup(@runs_table, run_id) do
      [{^run_id, run}] ->
        {:reply, {:ok, run}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_runs, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 20)
    tool_slug = Keyword.get(opts, :tool_slug)
    user_id = Keyword.get(opts, :user_id)
    status = Keyword.get(opts, :status)

    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> maybe_filter(:tool_slug, tool_slug)
      |> maybe_filter(:user_id, user_id)
      |> maybe_filter(:status, status)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:get_history, tool_slug, user_id, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 1000)

    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug and run.user_id == user_id end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:list_persistent_runs, tool_slug, user_id, limit}, _from, state) do
    result = fetch_persistent_runs(tool_slug, user_id, limit)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:attach_provenance, run_id, fields}, _from, state) do
    case :ets.lookup(@runs_table, run_id) do
      [{^run_id, run}] ->
        updated = Map.merge(run, fields)
        :ets.insert(@runs_table, {run_id, updated})
        {:reply, {:ok, updated}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  ## Private Functions - Filtering

  defp maybe_filter(runs, _field, nil), do: runs

  defp maybe_filter(runs, field, value) do
    Enum.filter(runs, fn run -> Map.get(run, field) == value end)
  end

  ## Private Functions - Validation

  defp validate_updates(%{status: status}) when status not in @valid_statuses do
    {:error, :invalid_update}
  end

  defp validate_updates(_updates), do: :ok

  defp completion_with_result?(%{status: :completed, result: result}) when not is_nil(result),
    do: true

  defp completion_with_result?(_run), do: false

  ## Private Functions - Transactional Completion Persistence (ADR-028 W4)

  defp persist_completion(run) do
    case get_repo() do
      nil ->
        degrade_persistence(run, :repo_not_configured)

      repo ->
        if ProvenanceArtifacts.repo_running?(repo) do
          transact_completion(repo, run, 1)
        else
          degrade_persistence(run, :repo_not_started)
        end
    end
  end

  # Repo-less environments are legitimate (ETS-only mode), but the
  # degradation is made explicit in both the run record and telemetry -
  # never silent.
  defp degrade_persistence(run, reason) do
    :telemetry.execute(
      [:prismatic_osint_core, :provenance, :degraded],
      %{count: 1},
      %{run_id: run.id, tool_slug: run.tool_slug, reason: reason}
    )

    Logger.warning(
      "Provenance persistence degraded (#{reason}) for run #{run.id} " <>
        "(#{run.tool_slug}) - run recorded in ETS only"
    )

    attach_provenance(run, %{persistence: {:degraded, reason}})
  end

  defp transact_completion(repo, run, attempt) do
    case run_completion_transaction(repo, run) do
      {:ok, %{artifact: artifact}} ->
        :telemetry.execute(
          [:prismatic_osint_core, :provenance, :persisted],
          %{attempts: attempt},
          %{run_id: run.id, tool_slug: run.tool_slug, artifact_id: artifact.id}
        )

        {:ok, linked} =
          attach_provenance(run, %{
            artifact_id: artifact.id,
            content_hash: artifact.content_hash,
            persistence: :persisted
          })

        emit_assertions_best_effort(linked, artifact)

        {:ok, linked}

      {:error, step, reason, _changes} when attempt < @provenance_max_attempts ->
        :telemetry.execute(
          [:prismatic_osint_core, :provenance, :retry],
          %{attempt: attempt},
          %{run_id: run.id, tool_slug: run.tool_slug, step: step}
        )

        Logger.warning(
          "Provenance write attempt #{attempt}/#{@provenance_max_attempts} failed " <>
            "for run #{run.id} at step #{inspect(step)}: #{inspect(reason)}"
        )

        backoff_wait(Enum.at(@provenance_backoffs_ms, attempt - 1, 150))
        transact_completion(repo, run, attempt + 1)

      {:error, step, reason, _changes} ->
        :telemetry.execute(
          [:prismatic_osint_core, :provenance, :write_failed],
          %{attempts: attempt},
          %{run_id: run.id, tool_slug: run.tool_slug, step: step}
        )

        Logger.error(
          "Provenance write FAILED after #{attempt} attempts for run #{run.id} " <>
            "(#{run.tool_slug}) at step #{inspect(step)}: #{inspect(reason)}"
        )

        {:ok, _flagged} = attach_provenance(run, %{persistence: :failed})
        {:error, :provenance_write_failed}
    end
  end

  # Artifact insert + tool run upsert in ONE transaction: either the raw
  # response and its run linkage are both durable, or neither is.
  defp run_completion_transaction(repo, run) do
    multi =
      Ecto.Multi.new()
      |> Ecto.Multi.run(:artifact, fn multi_repo, _changes ->
        ProvenanceArtifacts.insert_or_get(multi_repo, artifact_attrs(run))
      end)
      |> Ecto.Multi.run(:tool_run, fn multi_repo, %{artifact: artifact} ->
        upsert_completed_run(multi_repo, run, artifact)
      end)

    repo.transaction(multi)
  rescue
    # ZERO:BARE_RESCUE_OK - typed rescue (list on next lines); line-based scanner false positive
    # Connection/ownership/constraint failures (pool exhaustion, network
    # partition, PostgreSQL down, sandbox ownership, untranslated
    # constraints) surface as raises rather than error tuples.
    exception in [
      DBConnection.ConnectionError,
      DBConnection.OwnershipError,
      Postgrex.Error,
      Ecto.ConstraintError
    ] ->
      {:error, :transaction, exception, %{}}
  end

  defp upsert_completed_run(repo, run, artifact) do
    attrs = %{
      tool_slug: run.tool_slug,
      tool_module: run.tool_module,
      user_id: run.user_id,
      entity_id: run.entity_id,
      dd_case_id: run.dd_case_id,
      query: run.query,
      params: run.params,
      status: to_string(run.status),
      result: run.result,
      error: run.error,
      artifact_id: artifact.id,
      content_hash: artifact.content_hash,
      started_at: run.started_at,
      completed_at: run.completed_at
    }

    %ToolRun{id: run.id}
    |> ToolRun.changeset(attrs)
    |> repo.insert(
      on_conflict:
        {:replace,
         [:status, :result, :error, :artifact_id, :content_hash, :completed_at, :updated_at]},
      conflict_target: :id
    )
  end

  defp artifact_attrs(run) do
    %{
      raw_data: run.result,
      source_id: run.tool_slug,
      entity_ref: run.entity_id && to_string(run.entity_id),
      request_fingerprint:
        ProvenanceArtifacts.compute_request_fingerprint(run.tool_slug, run.query, run.params),
      fetched_at: run.completed_at || DateTime.utc_now()
    }
  end

  # ADR-028 W2: assertions are DERIVED data - the artifact row is the custody
  # anchor. Emission failures are surfaced explicitly by emit_from_tool_run
  # itself (assertion_emission_failed telemetry + warning log) but must never
  # fail the already-persisted run, so the error tuple is intentionally not
  # propagated here.
  defp emit_assertions_best_effort(run, artifact) do
    case ProvenanceAssertions.emit_from_tool_run(run, artifact) do
      {:ok, _assertions} -> :ok
      {:error, _reason} -> :ok
    end
  end

  defp attach_provenance(run, fields) do
    case GenServer.call(__MODULE__, {:attach_provenance, run.id, fields}, 15_000) do
      {:ok, updated} ->
        {:ok, updated}

      {:error, :not_found} ->
        # Run was evicted from the bounded ETS cache; persistence outcome is
        # still reflected in the returned record.
        {:ok, Map.merge(run, fields)}
    end
  end

  # Bounded blocking wait in the CALLER process (never inside this
  # GenServer). Implemented via `receive after` - no messages are matched,
  # the clause-less receive simply elapses.
  defp backoff_wait(ms) do
    receive do
    after
      ms -> :ok
    end
  end

  ## Private Functions - Persistence
  #
  # Uses runtime Repo resolution via Application.get_env to avoid compile-time
  # circular dependencies between prismatic_osint_core and prismatic_web.

  # Not `defp`: exposed so a functional test can call this exact resolution
  # path directly (osint_core_repo_activation_test.exs, apps/prismatic),
  # rather than only asserting the shared underlying primitive elsewhere and
  # citing that this module depends on it (per AI review gate finding,
  # P1/regression). `@doc false` since it's still an internal implementation
  # detail, not part of this module's public GenServer API.
  @doc false
  def get_repo do
    Application.get_env(:prismatic_osint_core, :repo)
  end

  # Resolves the repo only when it is configured AND started; the legacy
  # async paths previously spawned tasks that crashed on a stopped repo.
  defp get_running_repo do
    case get_repo() do
      nil ->
        nil

      repo ->
        if ProvenanceArtifacts.repo_running?(repo), do: repo, else: nil
    end
  end

  defp persist_run_async(run) do
    case get_running_repo() do
      nil ->
        :ok

      repo ->
        case Process.whereis(PrismaticOsintCore.TaskSupervisor) do
          nil ->
            :ok

          _pid ->
            Task.Supervisor.start_child(
              PrismaticOsintCore.TaskSupervisor,
              fn ->
                attrs = %{
                  tool_slug: run.tool_slug,
                  tool_module: run.tool_module,
                  user_id: run.user_id,
                  entity_id: run.entity_id,
                  dd_case_id: run.dd_case_id,
                  query: run.query,
                  params: run.params,
                  status: to_string(run.status),
                  result: run.result,
                  error: run.error,
                  started_at: run.started_at,
                  completed_at: run.completed_at
                }

                # Set the id on the struct: the changeset does not cast :id,
                # so relying on attrs would silently insert a fresh UUID and
                # orphan the row from its ETS run (ADR-028 root-cause fix).
                %ToolRun{id: run.id}
                |> ToolRun.changeset(attrs)
                |> repo.insert(on_conflict: :nothing)
                |> case do
                  {:ok, _} ->
                    :ok

                  {:error, reason} ->
                    Logger.warning("Failed to persist OSINT run: #{inspect(reason)}")
                end
              end
            )
        end

        :ok
    end
  end

  defp persist_update_async(run_id, run) do
    case get_running_repo() do
      nil ->
        :ok

      repo ->
        case Process.whereis(PrismaticOsintCore.TaskSupervisor) do
          nil ->
            :ok

          _pid ->
            Task.Supervisor.start_child(
              PrismaticOsintCore.TaskSupervisor,
              fn ->
                case repo.get(ToolRun, run_id) do
                  nil ->
                    :ok

                  existing ->
                    attrs = %{
                      status: to_string(run.status),
                      result: run.result,
                      error: run.error,
                      completed_at: run.completed_at
                    }

                    existing
                    |> ToolRun.changeset(attrs)
                    |> repo.update()
                    |> case do
                      {:ok, _} ->
                        :ok

                      {:error, reason} ->
                        Logger.warning("Failed to update OSINT run: #{inspect(reason)}")
                    end
                end
              end
            )
        end

        :ok
    end
  end

  defp fetch_persistent_runs(tool_slug, nil, limit) do
    case get_repo() do
      nil ->
        {:ok, []}

      repo ->
        import Ecto.Query

        query =
          from(r in ToolRun,
            where: r.tool_slug == ^tool_slug,
            order_by: [desc: r.started_at],
            limit: ^limit
          )

        {:ok, repo.all(query)}
    end
  end

  defp fetch_persistent_runs(tool_slug, user_id, limit) do
    case get_repo() do
      nil ->
        {:ok, []}

      repo ->
        query = ToolRun.recent_for_tool_and_user(tool_slug, user_id, limit)
        {:ok, repo.all(query)}
    end
  end

  ## Private Functions - ETS Management

  defp maybe_set_completed_at(run, %{status: status} = updates)
       when status in [:completed, :failed] do
    if Map.has_key?(updates, :completed_at) do
      run
    else
      Map.put(run, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
    end
  end

  defp maybe_set_completed_at(run, _updates), do: run

  defp cleanup_old_ets_runs(tool_slug) do
    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})

    if length(runs) > @max_ets_runs_per_tool do
      runs
      |> Enum.drop(@max_ets_runs_per_tool)
      |> Enum.each(fn run -> :ets.delete(@runs_table, run.id) end)
    end
  end
end
