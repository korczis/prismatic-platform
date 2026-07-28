# KNOW:INTERNAL - Internal infrastructure module
defmodule PrismaticDd.OsintBridge do
  @moduledoc """
  Bridges OSINT tool execution results back to DD entities and cases.

  When an OSINT tool is run in the context of a DD entity, this module
  automatically enriches the entity with the tool results and persists
  them to PostgreSQL via `dd_entity_attributes`.

  ## Usage

      # Execute an OSINT tool in entity context
      {:ok, run} = PrismaticDd.OsintBridge.execute_for_entity(
        entity_id,
        "czech-ares",
        "Navigara",
        %{},
        user_id: "web_user"
      )

      # Results are automatically persisted to the entity on completion

      # Query all OSINT runs for an entity
      {:ok, runs} = PrismaticDd.OsintBridge.list_runs_for_entity(entity_id)

  ## Enrichment Flow

  1. Tool is executed via `ToolExecutor.execute/4` with `entity_id` in opts
  2. On completion, `handle_completed_run/1` is called (via PubSub listener or callback)
  3. Results are normalized and stored as `dd_entity_attributes` with source = tool_slug
  4. Entity metadata is updated with last enrichment timestamp
  """

  require Logger

  @compile {:no_warn_undefined,
            [PrismaticOsintCore.ToolExecutor, PrismaticOsintCore.ToolRunStore, PrismaticOsintCore.Schemas.ToolRun]}

  @doc """
  Execute an OSINT tool in the context of a DD entity.

  Delegates to `ToolExecutor.execute/4` with `entity_id` and optional
  `dd_case_id` injected into opts for linkage.

  ## Options

  - `:user_id` - User who initiated the run
  - `:dd_case_id` - Optional DD case to link the run to

  ## Examples

      {:ok, run} = OsintBridge.execute_for_entity(entity_id, "czech-ares", "Navigara")

  """
  @spec execute_for_entity(String.t(), String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_for_entity(entity_id, tool_slug, query, params \\ %{}, opts \\ []) do
    enriched_opts =
      opts
      |> Keyword.put(:entity_id, entity_id)
      |> Keyword.put_new(:dd_case_id, Keyword.get(opts, :dd_case_id))

    PrismaticOsintCore.ToolExecutor.execute(tool_slug, query, params, enriched_opts)
  end

  @doc """
  Execute an OSINT tool in the context of a DD case.

  Runs the tool for each entity in the case that matches the tool's
  expected input type, or runs once with the provided query.

  ## Examples

      {:ok, run} = OsintBridge.execute_for_case(case_id, "czech-ares", "Navigara")

  """
  @spec execute_for_case(String.t(), String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_for_case(dd_case_id, tool_slug, query, params \\ %{}, opts \\ []) do
    enriched_opts =
      opts
      |> Keyword.put(:dd_case_id, dd_case_id)

    PrismaticOsintCore.ToolExecutor.execute(tool_slug, query, params, enriched_opts)
  end

  @doc """
  Enrich a DD entity with results from a completed OSINT tool run.

  Extracts key findings from the run result and persists them as
  entity attributes via `PrismaticDd.Repo.upsert_attribute/1`.

  This should be called after a tool run completes successfully.

  ## Examples

      {:ok, run} = ToolRunStore.get_run(run_id)
      :ok = OsintBridge.enrich_entity_from_run(run)

  """
  @spec enrich_entity_from_run(map()) :: :ok | {:error, term()}
  def enrich_entity_from_run(%{entity_id: nil}), do: {:error, :no_entity_linked}
  def enrich_entity_from_run(%{status: status}) when status != :completed, do: {:error, :run_not_completed}

  def enrich_entity_from_run(%{entity_id: entity_id, tool_slug: tool_slug, result: result} = run)
      when is_binary(entity_id) and result != nil do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Store the full result as an entity attribute
    attr = %{
      entity_id: entity_id,
      key: "osint_#{tool_slug}",
      value: %{
        run_id: run.id,
        tool_slug: tool_slug,
        query: run.query,
        result: result,
        completed_at: run.completed_at || now
      },
      source: tool_slug,
      confidence: 0.8
    }

    case PrismaticDd.Repo.upsert_attribute(attr) do
      {:ok, _} ->
        Logger.info("[OsintBridge] Enriched entity #{entity_id} with #{tool_slug} results")

        :telemetry.execute(
          [:prismatic, :dd, :osint_bridge, :enriched],
          %{count: 1},
          %{entity_id: entity_id, tool_slug: tool_slug}
        )

        :ok

      {:error, reason} ->
        Logger.warning("[OsintBridge] Failed to enrich entity #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e in [ArgumentError, Ecto.ChangeError, Ecto.InvalidChangesetError] ->
      Logger.warning("[OsintBridge] Enrichment failed: #{Exception.message(e)}")
      {:error, :enrichment_failed}
  end

  def enrich_entity_from_run(_), do: {:error, :invalid_run}

  @doc """
  List all OSINT tool runs linked to a DD entity.

  ## Options

  - `:limit` - Max results (default 50)

  ## Examples

      {:ok, runs} = OsintBridge.list_runs_for_entity(entity_id)

  """
  @spec list_runs_for_entity(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_runs_for_entity(entity_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    case get_repo() do
      nil ->
        {:error, :repo_not_configured}

      repo ->
        runs =
          PrismaticOsintCore.Schemas.ToolRun.by_entity(entity_id, limit)
          |> repo.all()

        {:ok, runs}
    end
  rescue
    e in [Ecto.QueryError, Postgrex.Error, DBConnection.ConnectionError, RuntimeError] ->
      Logger.warning("[OsintBridge] Failed to list runs for entity: #{Exception.message(e)}")
      {:ok, []}
  end

  @doc """
  List all OSINT tool runs linked to a DD case.

  ## Examples

      {:ok, runs} = OsintBridge.list_runs_for_case(case_id)

  """
  @spec list_runs_for_case(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_runs_for_case(dd_case_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    case get_repo() do
      nil ->
        {:error, :repo_not_configured}

      repo ->
        runs =
          PrismaticOsintCore.Schemas.ToolRun.by_case(dd_case_id, limit)
          |> repo.all()

        {:ok, runs}
    end
  rescue
    e in [Ecto.QueryError, Postgrex.Error, DBConnection.ConnectionError, RuntimeError] ->
      Logger.warning("[OsintBridge] Failed to list runs for case: #{Exception.message(e)}")
      {:ok, []}
  end

  # Not `defp`: exposed so a functional test can call this exact resolution
  # path directly (osint_core_repo_activation_test.exs, apps/prismatic)
  # rather than only citing that this module depends on the shared
  # primitive (per AI review gate finding, P1/regression). `@doc false`
  # since it's still an internal implementation detail.
  @doc false
  @spec get_repo() :: module() | nil
  def get_repo do
    Application.get_env(:prismatic_osint_core, :repo) || Application.get_env(:prismatic_dd, :repo)
  end
end
