defmodule PrismaticOsintCore.ProvenanceAssertions do
  @moduledoc """
  Append-only context for provenance assertions (ADR-028 Provenance Spine, W2).

  Assertions are derived claims linked to raw evidence by `artifact_hash`
  (lowercase 64-hex SHA-256), mirroring the semantics of
  `PrismaticStorageCore.Contracts.AssertionContract` (which cannot be a
  compile-time dependency of this app):

  - `create/1` - validate and insert a single assertion
  - `create_many/1` - all-or-nothing batch insert (validation first, then
    one transaction; a single invalid element rejects the whole batch)
  - `list_by_artifact_hash/1` / `list_by_subject/1` - read APIs
  - `emit_from_tool_run/2` - derive assertions from a completed OSINT tool
    run's normalized findings (best-effort-explicit producer wiring)

  ## Append-Only Doctrine

  This context intentionally exposes NO update and NO delete functions.
  Assertions are immutable derived evidence; corrections are made by
  emitting new assertions, never by rewriting history.

  ## Object Canonicalization

  The `object` payload is normalized through a JSON round-trip (reusing
  `PrismaticOsintCore.ProvenanceArtifacts.normalize_raw_data/1`) so it is
  guaranteed JSONB-safe and stable across atom/string key representations.
  Non-map objects are wrapped as `%{"value" => object}`.

  ## Repo Resolution

  The Ecto repo is resolved at runtime via
  `Application.get_env(:prismatic_osint_core, :repo)` (same convention as
  `PrismaticOsintCore.ProvenanceArtifacts`). When the repo is not configured
  or not started, functions return `{:error, :repo_unavailable}` - never a
  silent no-op.
  """

  import Ecto.Query, only: [from: 2]

  require Logger

  alias PrismaticOsintCore.ProvenanceArtifacts
  alias PrismaticOsintCore.Schemas.ProvenanceArtifact
  alias PrismaticOsintCore.Schemas.ProvenanceAssertion

  @extractor_version "1.0.0"
  @tool_run_extractor "PrismaticOsintCore.ProvenanceAssertions.emit_from_tool_run/#{@extractor_version}"
  @tool_run_predicate "osint.search_result"
  @default_confidence 0.5

  @type create_error ::
          :repo_unavailable
          | :invalid_object
          | :unencodable_object
          | Ecto.Changeset.t()

  @type batch_error ::
          :repo_unavailable
          | {:invalid_assertion, non_neg_integer(),
             Ecto.Changeset.t() | :invalid_object | :unencodable_object}
          | {:batch_insert_failed, term(), term()}

  ## Public API - Writes (append-only)

  @doc """
  Creates a single provenance assertion.

  Required attrs: `:artifact_hash`, `:subject_entity_ref`, `:predicate`,
  `:object`, `:confidence`, `:extractor`. `:extracted_at` defaults to now.

  The `:object` payload is normalized to a JSON-safe, string-keyed map;
  non-map objects are wrapped as `%{"value" => object}`.

  Returns `{:ok, assertion}` or `{:error, reason}` where reason is a
  changeset (validation failure), `:invalid_object` /
  `:unencodable_object` (payload cannot be canonicalized), or
  `:repo_unavailable`.
  """
  @spec create(map()) :: {:ok, ProvenanceAssertion.t()} | {:error, create_error()}
  def create(attrs) when is_map(attrs) do
    case available_repo() do
      {:ok, repo} -> insert_one(repo, attrs)
      {:error, :repo_unavailable} -> {:error, :repo_unavailable}
    end
  end

  @doc """
  Same as `create/1` but against an explicit repo.

  Intended for composition inside `Ecto.Multi.run/3` steps where the
  transaction supplies the repo.
  """
  @spec insert_one(module(), map()) :: {:ok, ProvenanceAssertion.t()} | {:error, create_error()}
  def insert_one(repo, attrs) when is_atom(repo) and is_map(attrs) do
    case build_changeset(attrs) do
      {:ok, changeset} -> repo.insert(changeset)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates a batch of assertions atomically (all-or-nothing).

  Every element is validated BEFORE any insert; the first invalid element
  rejects the whole batch with `{:error, {:invalid_assertion, index, reason}}`
  and nothing is written. Valid batches are inserted inside a single
  transaction - a mid-batch insert failure rolls back every row.

  Returns `{:ok, assertions}` (in input order) or `{:error, reason}`.
  `create_many([])` is a no-op returning `{:ok, []}`.
  """
  @spec create_many([map()]) :: {:ok, [ProvenanceAssertion.t()]} | {:error, batch_error()}
  def create_many([]), do: {:ok, []}

  def create_many(attrs_list) when is_list(attrs_list) do
    with {:ok, changesets} <- build_all_changesets(attrs_list),
         {:ok, repo} <- available_repo() do
      run_batch_insert(repo, changesets)
    end
  end

  ## Public API - Reads

  @doc """
  Lists assertions linked to a raw artifact by its content hash.

  Returns `{:ok, assertions}` (insertion order),
  `{:error, :invalid_hash}` for malformed input, or
  `{:error, :repo_unavailable}`.
  """
  @spec list_by_artifact_hash(String.t()) ::
          {:ok, [ProvenanceAssertion.t()]} | {:error, :invalid_hash | :repo_unavailable}
  def list_by_artifact_hash(artifact_hash) when is_binary(artifact_hash) do
    if Regex.match?(ProvenanceAssertion.artifact_hash_format(), artifact_hash) do
      with {:ok, repo} <- available_repo() do
        query =
          from(a in ProvenanceAssertion,
            where: a.artifact_hash == ^artifact_hash,
            order_by: [asc: a.inserted_at]
          )

        {:ok, repo.all(query)}
      end
    else
      {:error, :invalid_hash}
    end
  end

  def list_by_artifact_hash(_other), do: {:error, :invalid_hash}

  @doc """
  Lists assertions about a subject entity reference.

  Returns `{:ok, assertions}` (insertion order),
  `{:error, :invalid_subject}` for blank/non-binary input, or
  `{:error, :repo_unavailable}`.
  """
  @spec list_by_subject(String.t()) ::
          {:ok, [ProvenanceAssertion.t()]} | {:error, :invalid_subject | :repo_unavailable}
  def list_by_subject(subject_entity_ref)
      when is_binary(subject_entity_ref) and subject_entity_ref != "" do
    with {:ok, repo} <- available_repo() do
      query =
        from(a in ProvenanceAssertion,
          where: a.subject_entity_ref == ^subject_entity_ref,
          order_by: [asc: a.inserted_at]
        )

      {:ok, repo.all(query)}
    end
  end

  def list_by_subject(_other), do: {:error, :invalid_subject}

  ## Public API - Producers (ADR-028 W2 wiring)

  @doc """
  Derives assertions from a completed OSINT tool run and its artifact.

  Recognizable findings are the standardized `search_result` maps of
  `PrismaticOsintCore.Behaviours.Source` (carrying `source` + `title`,
  optionally `url`/`data`/`confidence`), found either directly in the run
  `result` list/map or under a `results` key.

  Emission is best-effort-explicit: assertions are DERIVED data and the
  artifact is the custody anchor, so failures return `{:error, reason}` and
  fire a `[:prismatic_osint_core, :provenance, :assertion_emission_failed]`
  telemetry event, but callers MUST NOT fail the already-persisted run.

  Returns:
  - `{:ok, assertions}` - one assertion per finding, each carrying the
    artifact's `content_hash` as `artifact_hash`
  - `{:ok, []}` - the result contains no recognizable findings
  - `{:error, reason}` - validation/persistence failure or repo unavailable
    (telemetry event fired, never a crash)
  """
  @spec emit_from_tool_run(map(), ProvenanceArtifact.t()) ::
          {:ok, [ProvenanceAssertion.t()]} | {:error, batch_error()}
  def emit_from_tool_run(tool_run, %ProvenanceArtifact{} = artifact) when is_map(tool_run) do
    case extract_findings(Map.get(tool_run, :result)) do
      [] ->
        {:ok, []}

      findings ->
        findings
        |> Enum.map(&tool_run_assertion_attrs(&1, tool_run, artifact))
        |> create_many()
        |> report_emission(tool_run, artifact, length(findings))
    end
  end

  ## Private Functions - Emission

  defp report_emission({:ok, assertions}, tool_run, artifact, _finding_count) do
    :telemetry.execute(
      [:prismatic_osint_core, :provenance, :assertions_emitted],
      %{count: length(assertions)},
      %{
        run_id: Map.get(tool_run, :id),
        tool_slug: Map.get(tool_run, :tool_slug),
        artifact_hash: artifact.content_hash
      }
    )

    {:ok, assertions}
  end

  defp report_emission({:error, reason}, tool_run, artifact, finding_count) do
    :telemetry.execute(
      [:prismatic_osint_core, :provenance, :assertion_emission_failed],
      %{count: finding_count},
      %{
        run_id: Map.get(tool_run, :id),
        tool_slug: Map.get(tool_run, :tool_slug),
        artifact_hash: artifact.content_hash,
        reason: summarize_reason(reason)
      }
    )

    Logger.warning(
      "Provenance assertion emission failed for run #{inspect(Map.get(tool_run, :id))} " <>
        "(#{inspect(Map.get(tool_run, :tool_slug))}): #{inspect(reason)}"
    )

    {:error, reason}
  end

  defp summarize_reason(:repo_unavailable), do: :repo_unavailable
  defp summarize_reason({:invalid_assertion, _index, _detail}), do: :invalid_assertion
  defp summarize_reason({:batch_insert_failed, _step, _detail}), do: :batch_insert_failed
  defp summarize_reason(%Ecto.Changeset{}), do: :invalid_assertion
  defp summarize_reason(_other), do: :unknown

  defp tool_run_assertion_attrs(finding, tool_run, artifact) do
    %{
      artifact_hash: artifact.content_hash,
      subject_entity_ref: tool_run_subject(tool_run),
      predicate: @tool_run_predicate,
      object: finding,
      confidence: clamp_confidence(get_any(finding, [:confidence, "confidence"])),
      extractor: @tool_run_extractor,
      extracted_at: DateTime.utc_now()
    }
  end

  defp tool_run_subject(tool_run) do
    case Map.get(tool_run, :entity_id) do
      nil -> "query:" <> to_string(Map.get(tool_run, :query, ""))
      entity_id -> to_string(entity_id)
    end
  end

  defp clamp_confidence(value) when is_number(value) do
    value |> max(0.0) |> min(1.0) |> Kernel.*(1.0)
  end

  defp clamp_confidence(_other), do: @default_confidence

  defp extract_findings(result) when is_list(result), do: Enum.filter(result, &finding?/1)

  defp extract_findings(result) when is_map(result) and not is_struct(result) do
    cond do
      finding?(result) -> [result]
      is_list(Map.get(result, :results)) -> extract_findings(Map.get(result, :results))
      is_list(Map.get(result, "results")) -> extract_findings(Map.get(result, "results"))
      true -> []
    end
  end

  defp extract_findings(_other), do: []

  defp finding?(candidate) when is_map(candidate) and not is_struct(candidate) do
    has_any_key?(candidate, [:source, "source"]) and has_any_key?(candidate, [:title, "title"])
  end

  defp finding?(_other), do: false

  defp has_any_key?(map, keys), do: Enum.any?(keys, &Map.has_key?(map, &1))

  defp get_any(map, keys) do
    Enum.find_value(keys, fn key ->
      case Map.fetch(map, key) do
        {:ok, value} -> value
        :error -> nil
      end
    end)
  end

  ## Private Functions - Validation & Persistence

  defp build_all_changesets(attrs_list) do
    attrs_list
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {attrs, index}, {:ok, acc} ->
      case build_changeset(attrs) do
        {:ok, changeset} -> {:cont, {:ok, [changeset | acc]}}
        {:error, reason} -> {:halt, {:error, {:invalid_assertion, index, reason}}}
      end
    end)
    |> case do
      {:ok, reversed} -> {:ok, Enum.reverse(reversed)}
      {:error, _reason} = error -> error
    end
  end

  defp build_changeset(attrs) when is_map(attrs) do
    with {:ok, normalized} <- normalize_attrs(attrs) do
      changeset = ProvenanceAssertion.changeset(%ProvenanceAssertion{}, normalized)

      if changeset.valid? do
        {:ok, changeset}
      else
        {:error, changeset}
      end
    end
  end

  defp normalize_attrs(attrs) do
    attrs = Map.put_new_lazy(attrs, :extracted_at, &DateTime.utc_now/0)

    case Map.fetch(attrs, :object) do
      {:ok, object} ->
        with {:ok, normalized_object} <- normalize_object(object) do
          {:ok, Map.put(attrs, :object, normalized_object)}
        end

      :error ->
        # Let validate_required(:object) report the missing field.
        {:ok, attrs}
    end
  end

  defp normalize_object(nil), do: {:error, :invalid_object}

  defp normalize_object(object) when is_map(object) and not is_struct(object) do
    object |> ProvenanceArtifacts.normalize_raw_data() |> map_object_errors()
  end

  defp normalize_object(object) do
    %{"value" => object} |> ProvenanceArtifacts.normalize_raw_data() |> map_object_errors()
  end

  defp map_object_errors({:ok, normalized}), do: {:ok, normalized}
  defp map_object_errors({:error, :invalid_raw_data}), do: {:error, :invalid_object}
  defp map_object_errors({:error, :unencodable_raw_data}), do: {:error, :unencodable_object}

  defp run_batch_insert(repo, changesets) do
    multi =
      changesets
      |> Enum.with_index()
      |> Enum.reduce(Ecto.Multi.new(), fn {changeset, index}, multi ->
        Ecto.Multi.run(multi, {:assertion, index}, fn multi_repo, _changes ->
          multi_repo.insert(changeset)
        end)
      end)

    case repo.transaction(multi) do
      {:ok, changes} ->
        assertions =
          changesets
          |> Enum.with_index()
          |> Enum.map(fn {_changeset, index} -> Map.fetch!(changes, {:assertion, index}) end)

        {:ok, assertions}

      {:error, step, reason, _changes} ->
        {:error, {:batch_insert_failed, step, reason}}
    end
  rescue
    # ZERO:BARE_RESCUE_OK - typed rescue (list on next lines); line-based scanner false positive
    # Connection/ownership/constraint failures surface as raises rather than
    # error tuples (same typed rescue set as ToolRunStore's completion path).
    exception in [
      DBConnection.ConnectionError,
      DBConnection.OwnershipError,
      Postgrex.Error,
      Ecto.ConstraintError
    ] ->
      {:error, {:batch_insert_failed, :transaction, exception}}
  end

  ## Private Functions - Repo Resolution

  defp available_repo do
    case Application.get_env(:prismatic_osint_core, :repo) do
      nil ->
        {:error, :repo_unavailable}

      repo ->
        if ProvenanceArtifacts.repo_running?(repo) do
          {:ok, repo}
        else
          {:error, :repo_unavailable}
        end
    end
  end
end
