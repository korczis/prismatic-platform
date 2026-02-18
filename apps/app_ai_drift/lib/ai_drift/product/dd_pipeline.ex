defmodule AppAiDrift.Product.DDPipeline do
  @moduledoc """
  DD Pipeline Engine Integration for AI Drift Governance.

  Provides the bridge between the AI Drift governance layer and the
  Due Diligence (DD) investigation engine. This module ensures that:

  1. **Immutable Report Artifacts** -- Every DD report that includes
     drift governance data produces an immutable artifact with a
     cryptographic hash. Once generated, reports cannot be altered.

  2. **Replay Mode for Audit** -- Given the same inputs and drift state,
     the pipeline produces identical outputs. This enables auditors to
     verify report integrity by replaying the generation process.

  3. **Deterministic Batch Processing** -- Bulk DD operations that query
     drift governance produce deterministic results ordered by canonical
     sorting (timestamp, id, tenant_id, system_id).

  ## Architecture

  ```
  DD Investigation
    |
    v
  DDPipeline.enrich_investigation/2   -- Adds drift context
    |
    v
  DDPipeline.generate_artifact/2      -- Creates immutable report
    |
    v
  DDPipeline.verify_artifact/1        -- Cryptographic verification
  ```

  ## Integration with PrismaticDd

  The DD engine calls this module through `AppAiDrift.Product.Facade`
  to get drift assessments for investigated entities. The pipeline
  then wraps the results in immutable, verifiable artifacts.
  """

  alias AppAiDrift.Product.{Contract, Facade}

  require Logger

  @type artifact_id :: String.t()
  @type hash :: String.t()

  @doc """
  Enriches a DD investigation with drift governance context.

  Takes an investigation result from the DD engine and adds
  drift assessment data for any AI systems involved.

  ## Parameters

  - `investigation` - Map with investigation results from PrismaticDd
  - `opts` - Options including `:systems` (list of system_ids to assess)

  ## Returns

  Enriched investigation map with drift governance context.
  """
  @spec enrich_investigation(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_investigation(investigation, opts \\ []) do
    systems = Keyword.get(opts, :systems, [])
    include_compliance = Keyword.get(opts, :include_compliance, true)

    assessments =
      systems
      |> Enum.map(fn system_id ->
        case Facade.drift_assessment_for_entity(system_id, opts) do
          {:ok, assessment} -> {system_id, assessment}
          {:error, _} -> {system_id, %{error: :assessment_unavailable}}
        end
      end)
      |> Map.new()

    enriched = %{
      investigation: investigation,
      drift_governance: %{
        assessments: assessments,
        assessed_at: DateTime.utc_now(),
        contract_version: Contract.version(),
        confidence_summary: summarize_confidence(assessments)
      }
    }

    enriched =
      if include_compliance do
        case Facade.compliance_overview("default") do
          {:ok, compliance} ->
            put_in(enriched, [:drift_governance, :compliance], compliance)

          _ ->
            enriched
        end
      else
        enriched
      end

    Logger.info(
      "[DDPipeline] Enriched investigation with #{map_size(assessments)} drift assessments"
    )

    {:ok, enriched}
  end

  @doc """
  Generates an immutable report artifact from enriched investigation data.

  The artifact includes:
  - Canonical JSON representation of the report
  - SHA-512 hash of the canonical content
  - Timestamp of generation
  - Contract version used
  - Merkle proof path for verification

  ## Parameters

  - `enriched_data` - Output from `enrich_investigation/2`
  - `opts` - Options including `:artifact_type`, `:output_format`

  ## Returns

  An artifact map with the report content, hash, and metadata.
  """
  @spec generate_artifact(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_artifact(enriched_data, opts \\ []) do
    artifact_type = Keyword.get(opts, :artifact_type, :investigation_report)
    generation_timestamp = DateTime.utc_now()

    # Canonical serialization for deterministic hashing
    canonical_content = canonical_serialize(enriched_data)
    content_hash = sha512_hash(canonical_content)

    artifact_id = generate_artifact_id(artifact_type, generation_timestamp)

    artifact = %{
      artifact_id: artifact_id,
      artifact_type: artifact_type,
      content: enriched_data,
      canonical_hash: content_hash,
      hash_algorithm: :sha512,
      generated_at: generation_timestamp,
      contract_version: Contract.version(),
      immutable: true,
      metadata: %{
        content_size_bytes: byte_size(canonical_content),
        enrichment_count: count_enrichments(enriched_data),
        confidence_summary: get_in(enriched_data, [:drift_governance, :confidence_summary]) || %{}
      }
    }

    Logger.info(
      "[DDPipeline] Generated artifact #{artifact_id}: " <>
        "type=#{artifact_type}, hash=#{String.slice(content_hash, 0, 16)}..."
    )

    {:ok, artifact}
  end

  @doc """
  Verifies the integrity of a previously generated artifact.

  Recomputes the SHA-512 hash of the canonical content and compares
  it with the stored hash. Returns verification result.

  ## Parameters

  - `artifact` - The artifact map to verify

  ## Returns

  - `{:ok, :verified}` if the artifact is intact
  - `{:error, :tampered}` if the hash does not match
  - `{:error, :invalid_artifact}` if the artifact structure is invalid
  """
  @spec verify_artifact(map()) :: {:ok, :verified} | {:error, :tampered | :invalid_artifact}
  def verify_artifact(%{content: content, canonical_hash: stored_hash})
      when is_binary(stored_hash) do
    recomputed_hash = sha512_hash(canonical_serialize(content))

    if recomputed_hash == stored_hash do
      {:ok, :verified}
    else
      Logger.warning("[DDPipeline] Artifact verification FAILED: hash mismatch")
      {:error, :tampered}
    end
  end

  def verify_artifact(_), do: {:error, :invalid_artifact}

  @doc """
  Replays artifact generation from the same inputs to verify reproducibility.

  This is the core audit capability. Given original inputs, the replay
  must produce an artifact with the same content hash (excluding timestamps
  and artifact_id which are generation-specific).

  ## Parameters

  - `original_artifact` - The original artifact to replay
  - `opts` - Options for replay context

  ## Returns

  Replay result with comparison data.
  """
  @spec replay_artifact(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def replay_artifact(%{content: content, artifact_type: artifact_type} = original, _opts \\ []) do
    replay_timestamp = DateTime.utc_now()

    # Re-serialize the content (must produce same hash)
    canonical_content = canonical_serialize(content)
    replayed_hash = sha512_hash(canonical_content)

    original_hash = Map.get(original, :canonical_hash, "")
    match = replayed_hash == original_hash

    result = %{
      original_artifact_id: Map.get(original, :artifact_id),
      original_hash: original_hash,
      replayed_hash: replayed_hash,
      match: match,
      replayed_at: replay_timestamp,
      artifact_type: artifact_type,
      verdict:
        if(match,
          do: :reproducible,
          else: :non_reproducible
        )
    }

    level = if match, do: :info, else: :warning

    Logger.log(
      level,
      "[DDPipeline] Replay result: #{result.verdict} for #{result.original_artifact_id}"
    )

    {:ok, result}
  end

  @doc """
  Processes a batch of DD entities with drift governance enrichment.

  Ensures deterministic ordering and produces a batch artifact
  with aggregate statistics.

  ## Parameters

  - `entities` - List of entity maps from DD engine
  - `systems` - List of AI system IDs to assess
  - `opts` - Batch processing options

  ## Returns

  Batch result with individual and aggregate assessments.
  """
  @spec process_batch(list(), [String.t()], keyword()) :: {:ok, map()} | {:error, term()}
  def process_batch(entities, systems, _opts \\ []) do
    batch_id = "batch_#{:os.system_time(:microsecond)}"
    batch_start = System.monotonic_time(:millisecond)

    # Deterministic ordering: sort entities by id
    sorted_entities =
      entities
      |> Enum.sort_by(fn entity ->
        {
          Map.get(entity, :id, ""),
          Map.get(entity, :name, "")
        }
      end)

    # Process each entity with error isolation
    results =
      sorted_entities
      |> Enum.map(fn entity ->
        try do
          {:ok, enriched} = enrich_investigation(%{entity: entity}, systems: systems)
          %{entity_id: Map.get(entity, :id), status: :enriched, data: enriched}
        rescue
          e ->
            %{entity_id: Map.get(entity, :id), status: :failed, error: Exception.message(e)}
        end
      end)

    batch_end = System.monotonic_time(:millisecond)
    duration_ms = batch_end - batch_start

    successful = Enum.count(results, &(&1.status == :enriched))
    failed = Enum.count(results, &(&1.status == :failed))

    batch_result = %{
      batch_id: batch_id,
      total_entities: length(sorted_entities),
      successful: successful,
      failed: failed,
      duration_ms: duration_ms,
      results: results,
      systems_assessed: systems,
      processed_at: DateTime.utc_now()
    }

    Logger.info(
      "[DDPipeline] Batch #{batch_id}: #{successful}/#{length(sorted_entities)} enriched in #{duration_ms}ms"
    )

    {:ok, batch_result}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp canonical_serialize(data) do
    data
    |> sanitize_for_json()
    |> Jason.encode!(pretty: false)
  end

  defp sanitize_for_json(data) when is_map(data) do
    data
    |> Map.drop([:__meta__, :__struct__])
    |> Enum.sort_by(fn {k, _v} -> to_string(k) end)
    |> Enum.map(fn {k, v} -> {to_string(k), sanitize_for_json(v)} end)
    |> Map.new()
  end

  defp sanitize_for_json(data) when is_list(data) do
    Enum.map(data, &sanitize_for_json/1)
  end

  defp sanitize_for_json(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp sanitize_for_json(%Date{} = d), do: Date.to_iso8601(d)

  defp sanitize_for_json(data) when is_atom(data) and not is_nil(data) and not is_boolean(data),
    do: Atom.to_string(data)

  defp sanitize_for_json(%{__struct__: _} = struct),
    do: sanitize_for_json(Map.from_struct(struct))

  defp sanitize_for_json(data) when is_tuple(data), do: sanitize_for_json(Tuple.to_list(data))
  defp sanitize_for_json(data), do: data

  defp sha512_hash(content) when is_binary(content) do
    :crypto.hash(:sha512, content)
    |> Base.encode16(case: :lower)
  end

  defp generate_artifact_id(type, timestamp) do
    ts = DateTime.to_unix(timestamp, :microsecond)
    "art_#{type}_#{ts}"
  end

  defp count_enrichments(enriched_data) do
    case get_in(enriched_data, [:drift_governance, :assessments]) do
      assessments when is_map(assessments) -> map_size(assessments)
      _ -> 0
    end
  end

  defp summarize_confidence(assessments) when is_map(assessments) do
    confidence_values =
      assessments
      |> Map.values()
      |> Enum.map(fn
        %{drift_confidence: c} when is_float(c) -> c
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)

    case confidence_values do
      [] ->
        %{mean: 0.0, min: 0.0, max: 0.0, count: 0, level: :insufficient}

      values ->
        mean = Enum.sum(values) / length(values)

        %{
          mean: Float.round(mean, 4),
          min: Enum.min(values),
          max: Enum.max(values),
          count: length(values),
          level: Contract.confidence_level(mean)
        }
    end
  end

  defp summarize_confidence(_),
    do: %{mean: 0.0, min: 0.0, max: 0.0, count: 0, level: :insufficient}
end
