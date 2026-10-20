defmodule PrismaticDd.Bulk.GroupProcessor do
  @moduledoc """
  Per-entity processing pipeline for bulk DD operations.

  Processes entities from a seed list through the full DD pipeline:

      fetch_from_source -> create_dd_entity -> create_power_graph_entity
        -> run_osint_investigation -> sanctions_screening -> update_checkpoint

  Each entity flows through sequential stages with checkpoint persistence for
  resumability. Failed entities are logged and skipped without crashing the batch.

  ## Usage

      # Process a Forbes seed list
      {:ok, result} = GroupProcessor.process_group(:forbes, seed_entities,
        max_concurrency: 5,
        resume: true,
        progress_callback: fn processed, total, entity ->
          IO.puts("[\#{processed}/\#{total}] \#{entity.name}")
          :ok
        end
      )

      result.processed   # => 47
      result.skipped     # => 3  (already processed, resume: true)
      result.failed      # => 0
      result.case_id     # => "2026-02-17-bulk-dd-forbes-2026-02-17"

  ## Pipeline Stages

  1. **Check checkpoint** - skip if already processed (when `resume: true`)
  2. **Create DD Entity** - `PrismaticDd.create_person/2` or `PrismaticDd.create_company/2`
  3. **Add identifiers** - ICO, source URLs, etc. via `PrismaticDd.add_identifier/3`
  4. **Create PowerGraph entity** - `PrismaticPowerGraph.create_czech_person/3` or `create_czech_company/3`
  5. **Set checkpoint to `:loaded`**
  6. **Run OSINT** (unless `skip_osint`) - `PrismaticDd.investigate_entity/3`
  7. **Set checkpoint to `:investigated`**
  8. **Sanctions screening** (unless `skip_sanctions`) - EU/OFAC/UN, stored on the
     DD entity as its `"sanctions_screening"` analysis
  9. **Set checkpoint to `:scored`** - only once that analysis is stored

  ## Sanctions that could not be screened (GitLab #2120)

  A screening in which no list answered (an error, a raise or an exit) is stored as
  `"complete" => false`, `"risk_level" => "not_assessed"` with the error, never as
  `:minimal`, and the entity is reported as failed (`{:sanctions_not_screened, reason}`):
  its checkpoint is not set to `:scored`, so the run counts it under `failed` and a
  resumed run does not skip it as already processed. A partly failed screen
  (`complete: false`) is stored too - as `"not_assessed"` when the answering lists
  measured only `:minimal`, with its level when they measured more - and the entity is
  reported as failed (`{:sanctions_incomplete, failed_sources}`) for the same reason: the
  lists that did not answer must be screened again. When storing the analysis fails, the
  entity is reported as failed (`{:sanctions_store_failed, reason}`) and its checkpoint is
  not set to `:scored` either.

  A resumed run starts such an entity from the beginning of the pipeline, so it creates a
  new DD entity for it (the checkpoint does not record the entity id); the earlier one
  stays in the case with its `"not_assessed"` analysis.

  ## Options

  - `:max_concurrency` - parallel workers (default 3)
  - `:skip_osint` - skip OSINT investigation (default false)
  - `:skip_sanctions` - skip sanctions screening (default false)
  - `:dry_run` - preview only, no side effects (default false)
  - `:limit` - process only first N entities
  - `:resume` - resume from checkpoint (default false)
  - `:progress_callback` - `fn(processed, total, entity) -> :ok end`
  - `:sanctions_screen` - `fn(type, name, screening_opts) -> {:ok, map()} | {:error, term()} end`
    used for the sanctions stage (default: `PrismaticOsintSources.Domains.Sanctions`
    `screen_individual/2` for `:person`, `screen_entity/2` for `:company`); a seam for
    offline tests
  """

  alias PrismaticDd.Bulk.CheckpointStore
  alias PrismaticOsintSources.Domains.Sanctions

  require Logger

  @type seed_entity :: %{
          required(:name) => String.t(),
          required(:type) => :person | :company,
          optional(:ico) => String.t(),
          optional(:rank) => non_neg_integer(),
          optional(:party) => String.t(),
          optional(:source_url) => String.t(),
          optional(:wealth_czk) => number()
        }

  @type process_result :: %{
          case_id: String.t(),
          group: atom(),
          processed: non_neg_integer(),
          skipped: non_neg_integer(),
          failed: non_neg_integer(),
          total: non_neg_integer(),
          elapsed_ms: non_neg_integer(),
          entity_results: [entity_result()]
        }

  @type entity_result :: %{
          name: String.t(),
          entity_id: String.t() | nil,
          status: :ok | :skipped | :error,
          error: term() | nil
        }

  @default_max_concurrency 3
  @task_timeout 120_000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Processes a group of seed entities through the full DD pipeline.

  Creates a DD case for the group, then processes each entity through creation,
  OSINT investigation, and sanctions screening with parallel execution.

  ## Parameters

  - `group` - Group identifier (e.g., `:forbes`, `:parliament`, `:senate`)
  - `seed_entities` - List of seed entity maps with at minimum `%{name: ..., type: ...}`
  - `opts` - Processing options (see module docs)

  ## Returns

  - `{:ok, process_result()}` - Processing summary with per-entity results
  - `{:error, term()}` - Fatal error preventing any processing
  """
  @spec process_group(atom(), [map()], keyword()) :: {:ok, process_result()} | {:error, term()}
  def process_group(group, seed_entities, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    max_concurrency = Keyword.get(opts, :max_concurrency, @default_max_concurrency)
    limit = Keyword.get(opts, :limit)
    dry_run = Keyword.get(opts, :dry_run, false)
    progress_callback = Keyword.get(opts, :progress_callback)

    entities_to_process =
      if is_integer(limit) and limit > 0 do
        Enum.take(seed_entities, limit)
      else
        seed_entities
      end

    total = length(entities_to_process)
    date_str = Date.utc_today() |> Date.to_iso8601()
    case_name = "Bulk DD: #{format_group_name(group)} #{date_str}"

    Logger.info(
      "Starting bulk DD processing: group=#{group}, entities=#{total}, " <>
        "concurrency=#{max_concurrency}, dry_run=#{dry_run}"
    )

    if dry_run do
      build_dry_run_result(group, entities_to_process, start_time)
    else
      execute_group_processing(
        group,
        entities_to_process,
        case_name,
        max_concurrency,
        total,
        progress_callback,
        opts,
        start_time
      )
    end
  end

  @doc """
  Processes a single entity through the full DD pipeline.

  Executes all pipeline stages for one entity within an existing case context.

  ## Parameters

  - `group` - Group identifier for checkpoint tracking
  - `seed_entity` - Entity map with at minimum `%{name: ..., type: ...}`
  - `case_id` - Existing DD case ID to associate the entity with
  - `opts` - Processing options

  ## Returns

  - `{:ok, map()}` - Entity processing result with `entity_id` and `dd_entity`
  - `{:error, term()}` - Processing error
  """
  @spec process_single_entity(atom(), map(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def process_single_entity(group, seed_entity, case_id, opts \\ []) do
    seed_entity = sanitize_seed_entity(seed_entity)
    resume = Keyword.get(opts, :resume, false)
    skip_osint = Keyword.get(opts, :skip_osint, false)
    skip_sanctions = Keyword.get(opts, :skip_sanctions, false)
    entity_key = entity_checkpoint_key(seed_entity)

    with :ok <- check_not_already_processed(group, entity_key, resume),
         {:ok, dd_entity} <- create_dd_entity(group, seed_entity),
         {:ok, dd_entity} <- add_entity_identifiers(dd_entity, seed_entity),
         {:ok, _pg_result} <- create_power_graph_entity(seed_entity),
         :ok <- link_entity_to_case(case_id, dd_entity.id),
         :ok <- set_checkpoint(group, entity_key, :loaded),
         {:ok, osint_result} <- maybe_run_osint(dd_entity, skip_osint),
         :ok <- set_checkpoint_if_investigated(group, entity_key, skip_osint),
         {:ok, sanctions_result} <- maybe_run_sanctions(seed_entity, skip_sanctions, opts),
         :ok <- store_sanctions_on_entity(dd_entity.id, sanctions_result, skip_sanctions),
         :ok <- require_screened(sanctions_result),
         :ok <- set_checkpoint_if_scored(group, entity_key, skip_sanctions) do
      {:ok,
       %{
         entity_id: dd_entity.id,
         dd_entity: dd_entity,
         osint_result: osint_result,
         sanctions_result: sanctions_result
       }}
    end
  end

  @doc """
  Maps seed entity fields to DD entity attributes based on group type.

  Transforms raw seed data (e.g., Forbes list fields, parliament member fields)
  into the normalized DD entity attribute format.

  ## Parameters

  - `group` - Group identifier determining field mapping rules
  - `seed_entity` - Raw seed entity map

  ## Returns

  Map of DD entity attributes suitable for `PrismaticDd.create_person/2` or
  `PrismaticDd.create_company/2`.
  """
  @spec build_dd_entity_attrs(atom(), map()) :: map()
  def build_dd_entity_attrs(group, seed_entity) do
    base_attrs = %{
      attributes: build_attributes(group, seed_entity),
      identifiers: build_identifiers(seed_entity),
      metadata: build_metadata(group, seed_entity)
    }

    base_attrs
  end

  # ============================================================================
  # Private - Group Processing Orchestration
  # ============================================================================

  @spec execute_group_processing(
          atom(),
          [map()],
          String.t(),
          pos_integer(),
          non_neg_integer(),
          (non_neg_integer(), non_neg_integer(), map() -> :ok) | nil,
          keyword(),
          integer()
        ) :: {:ok, process_result()} | {:error, term()}
  defp execute_group_processing(group, entities, case_name, max_concurrency, total, progress_callback, opts, start_time) do
    case PrismaticDd.create_case(case_name, %{
           tags: ["bulk-dd", Atom.to_string(group)],
           metadata: %{
             "group" => Atom.to_string(group),
             "total_entities" => total,
             "started_at" => DateTime.utc_now() |> DateTime.to_iso8601()
           }
         }) do
      {:ok, dd_case} ->
        results = run_parallel_processing(group, entities, dd_case.id, max_concurrency, total, progress_callback, opts)
        elapsed_ms = System.monotonic_time(:millisecond) - start_time

        {processed, skipped, failed} = count_results(results)

        Logger.info(
          "Bulk DD complete: group=#{group}, processed=#{processed}, " <>
            "skipped=#{skipped}, failed=#{failed}, elapsed=#{elapsed_ms}ms"
        )

        {:ok,
         %{
           case_id: dd_case.id,
           group: group,
           processed: processed,
           skipped: skipped,
           failed: failed,
           total: total,
           elapsed_ms: elapsed_ms,
           entity_results: results
         }}

      {:error, reason} ->
        Logger.error("Failed to create DD case for group #{group}: #{inspect(reason)}")
        {:error, {:case_creation_failed, reason}}
    end
  end

  @spec run_parallel_processing(
          atom(),
          [map()],
          String.t(),
          pos_integer(),
          non_neg_integer(),
          (non_neg_integer(), non_neg_integer(), map() -> :ok) | nil,
          keyword()
        ) :: [entity_result()]
  defp run_parallel_processing(group, entities, case_id, max_concurrency, total, progress_callback, opts) do
    counter = :counters.new(1, [:atomics])

    entities
    |> Task.async_stream(
      fn seed_entity ->
        result = process_entity_safely(group, seed_entity, case_id, opts)
        processed_count = :counters.add(counter, 1, 1) || :counters.get(counter, 1)

        if is_function(progress_callback, 3) do
          progress_callback.(processed_count, total, seed_entity)
        end

        result
      end,
      max_concurrency: max_concurrency,
      timeout: @task_timeout,
      on_timeout: :kill_task,
      ordered: false
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, :timeout} ->
        %{name: "unknown", entity_id: nil, status: :error, error: :timeout}
    end)
  end

  @spec process_entity_safely(atom(), map(), String.t(), keyword()) :: entity_result()
  defp process_entity_safely(group, seed_entity, case_id, opts) do
    name = seed_entity |> Map.get(:name, "unknown") |> ensure_printable()

    case process_single_entity(group, seed_entity, case_id, opts) do
      {:ok, result} ->
        %{name: name, entity_id: result.entity_id, status: :ok, error: nil}

      {:error, :already_processed} ->
        %{name: name, entity_id: nil, status: :skipped, error: nil}

      {:error, reason} ->
        Logger.warning("Failed to process entity #{name} in group #{group}: #{inspect(reason, limit: 200)}")
        %{name: name, entity_id: nil, status: :error, error: reason}
    end
  rescue
    error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, KeyError, UndefinedFunctionError] ->
      name = seed_entity |> Map.get(:name, "unknown") |> ensure_printable()

      Logger.error(
        "Unexpected error processing entity #{name} in group #{group}: " <>
          "#{Exception.format(:error, error, __STACKTRACE__)}"
      )

      %{name: name, entity_id: nil, status: :error, error: {:unexpected, Exception.message(error)}}
  catch
    :exit, reason ->
      name = seed_entity |> Map.get(:name, "unknown") |> ensure_printable()

      Logger.warning("[GroupProcessor] Process exit for #{name} in group #{group}: #{inspect(reason, limit: 200)}")

      %{name: name, entity_id: nil, status: :error, error: {:exit, inspect(reason, limit: 200)}}
  end

  # ============================================================================
  # Private - Pipeline Stages
  # ============================================================================

  @spec check_not_already_processed(atom(), String.t(), boolean()) ::
          :ok | {:error, :already_processed}
  defp check_not_already_processed(group, entity_key, resume) do
    if resume do
      case CheckpointStore.get_status(group, entity_key) do
        {:ok, :scored} -> {:error, :already_processed}
        {:ok, :failed} -> :ok
        {:ok, _other} -> :ok
        {:error, :not_found} -> :ok
      end
    else
      :ok
    end
  end

  @spec create_dd_entity(atom(), map()) :: {:ok, PrismaticDd.Entity.t()} | {:error, term()}
  defp create_dd_entity(group, seed_entity) do
    name = Map.fetch!(seed_entity, :name)
    type = Map.fetch!(seed_entity, :type)
    attrs = build_dd_entity_attrs(group, seed_entity)

    case type do
      :person -> PrismaticDd.create_person(name, attrs)
      :company -> PrismaticDd.create_company(name, attrs)
    end
  end

  @spec add_entity_identifiers(PrismaticDd.Entity.t(), map()) ::
          {:ok, PrismaticDd.Entity.t()} | {:error, term()}
  defp add_entity_identifiers(dd_entity, seed_entity) do
    identifiers = build_identifier_pairs(seed_entity)

    Enum.reduce_while(identifiers, {:ok, dd_entity}, fn {key, value}, {:ok, current_entity} ->
      case PrismaticDd.add_identifier(current_entity.id, key, value) do
        {:ok, updated_entity} -> {:cont, {:ok, updated_entity}}
        {:error, reason} -> {:halt, {:error, {:identifier_failed, key, reason}}}
      end
    end)
  end

  @spec build_identifier_pairs(map()) :: [{String.t(), String.t()}]
  defp build_identifier_pairs(seed_entity) do
    pairs = []

    pairs =
      case Map.get(seed_entity, :ico) do
        nil -> pairs
        ico -> [{"ico", to_string(ico)} | pairs]
      end

    pairs =
      case Map.get(seed_entity, :source_url) do
        nil -> pairs
        url -> [{"source_url", to_string(url)} | pairs]
      end

    pairs
  end

  @spec create_power_graph_entity(map()) :: {:ok, term()} | {:error, term()}
  defp create_power_graph_entity(seed_entity) do
    name = Map.fetch!(seed_entity, :name)
    type = Map.fetch!(seed_entity, :type)

    pg_data = %{
      source: "bulk_dd",
      imported_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    pg_data =
      case Map.get(seed_entity, :ico) do
        nil -> pg_data
        ico -> Map.put(pg_data, :ico, to_string(ico))
      end

    try do
      case type do
        :person ->
          person_data =
            pg_data
            |> Map.put(:jmeno, name)
            |> Map.put(:prijmeni, Map.get(seed_entity, :surname, ""))

          PrismaticPowerGraph.create_czech_person(name, person_data)

        :company ->
          ico = Map.get(seed_entity, :ico, name)

          company_data =
            pg_data
            |> Map.put(:nazev, name)
            |> Map.put(:dic, Map.get(seed_entity, :dic, ""))

          PrismaticPowerGraph.create_czech_company(to_string(ico), company_data)
      end
    catch
      :exit, reason ->
        Logger.warning("[GroupProcessor] PowerGraph unavailable for #{name}: #{inspect(reason)}")
        {:ok, :power_graph_unavailable}
    end
  end

  @spec link_entity_to_case(String.t(), String.t()) :: :ok | {:error, term()}
  defp link_entity_to_case(case_id, entity_id) do
    case PrismaticDd.add_entity_to_case(case_id, entity_id) do
      {:ok, _case} -> :ok
      {:error, reason} -> {:error, {:case_link_failed, reason}}
    end
  end

  @spec set_checkpoint(atom(), String.t(), CheckpointStore.entity_status()) :: :ok
  defp set_checkpoint(group, entity_key, status) do
    case CheckpointStore.set_status(group, entity_key, status) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to set checkpoint #{status} for #{entity_key} in #{group}: #{inspect(reason)}")

        :ok
    end
  catch
    :exit, reason ->
      Logger.warning("[GroupProcessor] CheckpointStore unavailable for #{entity_key}: #{inspect(reason)}")

      :ok
  end

  @spec set_checkpoint_if_investigated(atom(), String.t(), boolean()) :: :ok
  defp set_checkpoint_if_investigated(group, entity_key, skip_osint) do
    if skip_osint do
      :ok
    else
      set_checkpoint(group, entity_key, :investigated)
    end
  end

  @spec set_checkpoint_if_scored(atom(), String.t(), boolean()) :: :ok
  defp set_checkpoint_if_scored(group, entity_key, skip_sanctions) do
    if skip_sanctions do
      set_checkpoint(group, entity_key, :investigated)
    else
      set_checkpoint(group, entity_key, :scored)
    end
  end

  @spec maybe_run_osint(PrismaticDd.Entity.t(), boolean()) ::
          {:ok, map() | nil} | {:error, term()}
  defp maybe_run_osint(_dd_entity, true), do: {:ok, nil}

  defp maybe_run_osint(dd_entity, false) do
    sources = PrismaticDd.Investigation.available_sources(dd_entity.type)

    case PrismaticDd.investigate_entity(dd_entity.id, sources) do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} ->
        Logger.warning("OSINT investigation failed for #{dd_entity.name} (#{dd_entity.id}): #{inspect(reason)}")

        {:ok, %{status: :failed, error: reason, findings: []}}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, UndefinedFunctionError, ErlangError] ->
      Logger.warning("[GroupProcessor] OSINT exception for #{dd_entity.name}: #{Exception.message(e)}")

      {:ok, %{status: :error, error: Exception.message(e), findings: []}}
  catch
    :exit, reason ->
      Logger.warning("[GroupProcessor] OSINT exit for #{dd_entity.name}: #{inspect(reason)}")

      {:ok, %{status: :error, error: reason, findings: []}}
  end

  @spec maybe_run_sanctions(map(), boolean(), keyword()) :: {:ok, map() | nil} | {:error, term()}
  defp maybe_run_sanctions(_seed_entity, true, _opts), do: {:ok, nil}

  defp maybe_run_sanctions(seed_entity, false, opts) do
    name = Map.fetch!(seed_entity, :name)
    type = Map.fetch!(seed_entity, :type)
    screen = Keyword.get(opts, :sanctions_screen, &screen_sanctions/3)

    screening_opts =
      case Map.get(seed_entity, :ico) do
        nil -> []
        ico -> [registration_id: to_string(ico)]
      end

    case screen.(type, name, screening_opts) do
      {:ok, screening_result} ->
        {:ok, screening_result}

      {:error, reason} ->
        Logger.warning("Sanctions screening failed for #{name}: #{inspect(reason)}")
        {:ok, unscreened_sanctions_result(reason)}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, UndefinedFunctionError, ErlangError] ->
      name = Map.get(seed_entity, :name, "unknown")
      Logger.warning("[GroupProcessor] Sanctions exception for #{name}: #{Exception.message(e)}")
      {:ok, unscreened_sanctions_result(Exception.message(e))}
  catch
    :exit, reason ->
      name = Map.get(seed_entity, :name, "unknown")
      Logger.warning("[GroupProcessor] Sanctions exit for #{name}: #{inspect(reason)}")
      {:ok, unscreened_sanctions_result(reason)}
  end

  # A screening that produced no answer, or that not every list answered, is recorded
  # (`store_sanctions_on_entity/3` ran first) but is not a processed entity (GitLab #2120):
  # the entity is reported as failed and its checkpoint is not set to `:scored`, so a resumed
  # run screens it again. A skipped stage (`nil`) and a complete screen pass.
  @doc false
  @spec require_screened(map() | nil) ::
          :ok | {:error, {:sanctions_not_screened, term()} | {:sanctions_incomplete, [atom()]}}
  def require_screened(%{screened: false, error: reason}), do: {:error, {:sanctions_not_screened, reason}}
  def require_screened(nil), do: :ok
  def require_screened(%{complete: true}), do: :ok

  def require_screened(%{} = incomplete),
    do: {:error, {:sanctions_incomplete, Map.get(incomplete, :failed_sources, [])}}

  defp screen_sanctions(:person, name, screening_opts), do: Sanctions.screen_individual(name, screening_opts)

  defp screen_sanctions(:company, name, screening_opts), do: Sanctions.screen_entity(name, screening_opts)

  # The lists `PrismaticOsintSources.Domains.Sanctions` screens by default.
  @sanctions_lists [:eu, :ofac, :un]

  @doc """
  The sanctions result recorded for an entity whose screening produced no answer
  (the domain returned an error, raised or exited), with `reason` as its `:error`.

  Nothing was screened, so nothing is graded (GitLab #2120): `risk_level` is
  `:not_assessed` (never `:minimal`), `complete` is false, every default list is in
  `failed_sources`, and `screened: false` makes `process_single_entity/4` report the
  entity as failed after storing this result.

  ## Examples

      iex> result = PrismaticDd.Bulk.GroupProcessor.unscreened_sanctions_result(:all_sources_failed)
      iex> {result.hit, result.complete, result.risk_level, result.failed_sources}
      {false, false, :not_assessed, [:eu, :ofac, :un]}
  """
  @spec unscreened_sanctions_result(term()) :: map()
  def unscreened_sanctions_result(reason) do
    %{
      hit: false,
      screened: false,
      complete: false,
      failed_sources: @sanctions_lists,
      error: reason,
      risk_level: :not_assessed,
      matches: []
    }
  end

  @doc """
  Builds the `"sanctions_screening"` analysis map stored on a DD entity from a
  `PrismaticOsintSources.Domains.Sanctions` screening result (or from the
  error-shaped map this module records when screening failed).

  `"hit"` is an adapter-graded `:match` only. Review-band and near-miss
  candidates are stored as `"hit" => false` with `"review_required" => true`,
  and a screen where any list failed is stored with `"complete" => false`.
  `"complete"` defaults to `false` when the result does not carry it (the
  error-shaped maps), so an unscreened entity is never recorded as complete.
  `"risk_level"` is `"not_assessed"` when the result has no level, or when an
  incomplete screen measured only `:minimal` (the lists that did not answer could
  hold the hit; GitLab #2120); a level above `:minimal` is kept.
  When the result carries an `:error` (screening failed as a whole), its
  reason is stored under `"error"` so the cause survives in the record.

  ## Examples

      iex> data = PrismaticDd.Bulk.GroupProcessor.sanctions_analysis_data(%{
      ...>   hit: false, review_required: true, complete: true, candidates: 3,
      ...>   failed_sources: [], risk_level: :low, sources_matched: [], matches: [%{}]
      ...> })
      iex> {data["hit"], data["review_required"], data["complete"], data["candidate_count"]}
      {false, true, true, 3}
  """
  @spec sanctions_analysis_data(map()) :: map()
  def sanctions_analysis_data(sanctions_result) when is_map(sanctions_result) do
    matches = Map.get(sanctions_result, :matches, [])

    sanctions_result
    |> base_sanctions_data(matches)
    |> put_sanctions_error(Map.fetch(sanctions_result, :error))
  end

  defp put_sanctions_error(data, {:ok, reason}) when is_binary(reason), do: Map.put(data, "error", reason)

  defp put_sanctions_error(data, {:ok, reason}), do: Map.put(data, "error", inspect(reason))
  defp put_sanctions_error(data, :error), do: data

  defp base_sanctions_data(sanctions_result, matches) do
    %{
      "hit" => Map.get(sanctions_result, :hit, false),
      "review_required" => Map.get(sanctions_result, :review_required, false),
      "complete" => Map.get(sanctions_result, :complete, false),
      "failed_sources" => sanctions_result |> Map.get(:failed_sources, []) |> Enum.map(&to_string/1),
      "risk_level" => sanctions_result |> stored_risk_level() |> to_string(),
      "sources_matched" => sanctions_result |> Map.get(:sources_matched, []) |> Enum.map(&to_string/1),
      "match_count" => length(matches),
      "candidate_count" => Map.get(sanctions_result, :candidates, length(matches)),
      "screened_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  # A screen that did not hear from every list cannot vouch for a :minimal reading,
  # and a result without a level was never graded (GitLab #2120).
  # DECISION:LOCAL_OK stores the adapter's level; unread is not_assessed — #2120 — 2026-10-20
  defp stored_risk_level(sanctions_result) do
    complete = Map.get(sanctions_result, :complete, false) == true

    case Map.get(sanctions_result, :risk_level) do
      nil -> :not_assessed
      :minimal when not complete -> :not_assessed
      level -> level
    end
  end

  @spec store_sanctions_on_entity(String.t(), map() | nil, boolean()) ::
          :ok | {:error, {:sanctions_store_failed, term()}}
  defp store_sanctions_on_entity(_entity_id, _result, true), do: :ok
  defp store_sanctions_on_entity(_entity_id, nil, _skip), do: :ok

  defp store_sanctions_on_entity(entity_id, sanctions_result, false) do
    store_sanctions_result(entity_id, sanctions_result)
  end

  @doc """
  Stores `sanctions_result` on the DD entity `entity_id` as its
  `"sanctions_screening"` analysis (`sanctions_analysis_data/1`).

  A failed store is an error, `{:error, {:sanctions_store_failed, reason}}`, never
  `:ok` (GitLab #2120): `process_single_entity/4` then stops before the `:scored`
  checkpoint, so an entity whose screening was not recorded is neither reported as
  processed nor skipped by a resumed run.
  """
  @spec store_sanctions_result(String.t(), map()) ::
          :ok | {:error, {:sanctions_store_failed, term()}}
  def store_sanctions_result(entity_id, sanctions_result) when is_map(sanctions_result) do
    analysis_data = sanctions_analysis_data(sanctions_result)

    case PrismaticDd.add_analysis(entity_id, "sanctions_screening", analysis_data) do
      {:ok, _entity} ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to store sanctions result for #{entity_id}: #{inspect(reason)}")
        {:error, {:sanctions_store_failed, reason}}
    end
  end

  # ============================================================================
  # Private - Attribute Building
  # ============================================================================

  @spec build_attributes(atom(), map()) :: map()
  defp build_attributes(group, seed_entity) do
    base = %{
      "group" => Atom.to_string(group),
      "bulk_imported" => true,
      "imported_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    base
    |> maybe_put("rank", Map.get(seed_entity, :rank))
    |> maybe_put("party", Map.get(seed_entity, :party))
    |> maybe_put("wealth_czk", Map.get(seed_entity, :wealth_czk))
    |> maybe_put("source_url", Map.get(seed_entity, :source_url))
    |> maybe_put("ico", Map.get(seed_entity, :ico))
    |> add_group_specific_attributes(group, seed_entity)
  end

  @spec add_group_specific_attributes(map(), atom(), map()) :: map()
  defp add_group_specific_attributes(attrs, :forbes, seed_entity) do
    attrs
    |> maybe_put("forbes_rank", Map.get(seed_entity, :rank))
    |> maybe_put("net_worth_czk", Map.get(seed_entity, :wealth_czk))
  end

  defp add_group_specific_attributes(attrs, :parliament, seed_entity) do
    attrs
    |> maybe_put("political_party", Map.get(seed_entity, :party))
    |> maybe_put("chamber", "parliament")
  end

  defp add_group_specific_attributes(attrs, :senate, seed_entity) do
    attrs
    |> maybe_put("political_party", Map.get(seed_entity, :party))
    |> maybe_put("chamber", "senate")
  end

  defp add_group_specific_attributes(attrs, _group, _seed_entity), do: attrs

  @spec build_identifiers(map()) :: map()
  defp build_identifiers(seed_entity) do
    %{}
    |> maybe_put("ico", seed_entity |> Map.get(:ico) |> maybe_to_string())
    |> maybe_put("source_url", seed_entity |> Map.get(:source_url) |> maybe_to_string())
  end

  @spec build_metadata(atom(), map()) :: map()
  defp build_metadata(group, seed_entity) do
    %{
      "source_group" => Atom.to_string(group),
      "seed_data" => seed_entity |> Map.drop([:name, :type]) |> stringify_keys()
    }
  end

  # ============================================================================
  # Private - Helpers
  # ============================================================================

  @spec sanitize_seed_entity(map()) :: map()
  defp sanitize_seed_entity(entity) do
    Map.new(entity, fn {key, value} ->
      {key, sanitize_value(value)}
    end)
  end

  @spec sanitize_value(term()) :: term()
  defp sanitize_value(value) when is_binary(value) do
    if String.valid?(value) do
      value
    else
      case :unicode.characters_to_binary(value, :latin1) do
        result when is_binary(result) -> result
        _ -> inspect(value)
      end
    end
  end

  defp sanitize_value(%Date{} = date), do: date
  defp sanitize_value(%DateTime{} = dt), do: dt
  defp sanitize_value(%NaiveDateTime{} = ndt), do: ndt
  defp sanitize_value(%{__struct__: _} = struct), do: struct
  defp sanitize_value(value) when is_list(value), do: Enum.map(value, &sanitize_value/1)
  defp sanitize_value(value) when is_map(value), do: sanitize_seed_entity(value)
  defp sanitize_value(value), do: value

  @spec entity_checkpoint_key(map()) :: String.t()
  defp entity_checkpoint_key(seed_entity) do
    name = Map.get(seed_entity, :name, "unknown")
    type = Map.get(seed_entity, :type, :unknown)

    key_base =
      case Map.get(seed_entity, :ico) do
        nil -> "#{type}:#{name}"
        ico -> "#{type}:#{ico}:#{name}"
      end

    key_base
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9:]+/, "_")
    |> String.trim("_")
  end

  @spec format_group_name(atom()) :: String.t()
  defp format_group_name(group) do
    group
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @spec count_results([entity_result()]) ::
          {non_neg_integer(), non_neg_integer(), non_neg_integer()}
  defp count_results(results) do
    Enum.reduce(results, {0, 0, 0}, fn result, {processed, skipped, failed} ->
      case result.status do
        :ok -> {processed + 1, skipped, failed}
        :skipped -> {processed, skipped + 1, failed}
        :error -> {processed, skipped, failed + 1}
      end
    end)
  end

  @spec build_dry_run_result(atom(), [map()], integer()) :: {:ok, process_result()}
  defp build_dry_run_result(group, entities, start_time) do
    elapsed_ms = System.monotonic_time(:millisecond) - start_time

    entity_results =
      Enum.map(entities, fn seed_entity ->
        %{
          name: Map.get(seed_entity, :name, "unknown"),
          entity_id: nil,
          status: :skipped,
          error: nil
        }
      end)

    {:ok,
     %{
       case_id: "dry-run-#{group}",
       group: group,
       processed: 0,
       skipped: length(entities),
       failed: 0,
       total: length(entities),
       elapsed_ms: elapsed_ms,
       entity_results: entity_results
     }}
  end

  @spec maybe_put(map(), String.t(), term()) :: map()
  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  @spec maybe_to_string(term()) :: String.t() | nil
  defp maybe_to_string(nil), do: nil
  defp maybe_to_string(value), do: to_string(value)

  @spec ensure_printable(term()) :: String.t()
  defp ensure_printable(value) when is_binary(value) do
    if String.valid?(value) do
      value
    else
      # Try Windows-1250 to UTF-8 conversion (common for Czech sources)
      case :unicode.characters_to_binary(value, :latin1) do
        result when is_binary(result) -> result
        _ -> inspect(value)
      end
    end
  end

  defp ensure_printable(value), do: inspect(value)

  @spec stringify_keys(map()) :: map()
  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), stringify_value(value)}
      {key, value} -> {key, stringify_value(value)}
    end)
  end

  @spec stringify_value(term()) :: term()
  defp stringify_value(%Date{} = date), do: Date.to_iso8601(date)
  defp stringify_value(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp stringify_value(%NaiveDateTime{} = ndt), do: NaiveDateTime.to_iso8601(ndt)
  defp stringify_value(%{__struct__: _} = struct), do: inspect(struct)
  defp stringify_value(value) when is_map(value), do: stringify_keys(value)
  defp stringify_value(value) when is_list(value), do: Enum.map(value, &stringify_value/1)

  defp stringify_value(value) when is_atom(value) and not is_nil(value) and not is_boolean(value),
    do: Atom.to_string(value)

  defp stringify_value(value), do: value
end
