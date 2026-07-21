defmodule PrismaticDd.ProvenanceEmission do
  @moduledoc """
  Best-effort provenance assertion emission for the DD normalize pipeline
  (ADR-028 Provenance Spine, Workstream 2).

  `dd_fetch_records` already act as the DD artifact store: each row carries
  the raw payload plus a lowercase 64-hex SHA-256 `content_hash`. When the
  Loader normalizes a fetch record into entity attributes
  (`PrismaticDd.Source.normalize/1` output), this module emits a
  `provenance_assertions` row linking the derived entity claim back to that
  raw evidence by hash (link BY HASH, not FK - see ADR-028 W2).

  Emission is best-effort-explicit and strictly additive:
  - failures fire a `[:prismatic_dd, :provenance, :assertion_emission_failed]`
    telemetry event and return `{:error, reason}`
  - the Loader MUST NOT fail an entity load because assertion emission
    failed - the fetch record remains the custody anchor
  - environments without a configured/started repo degrade to
    `{:error, :repo_unavailable}` (explicit, never a crash)
  """

  require Logger

  alias PrismaticDd.Schemas.FetchRecord
  alias PrismaticOsintCore.ProvenanceAssertions
  alias PrismaticOsintCore.Schemas.ProvenanceAssertion

  @extractor "PrismaticDd.ProvenanceEmission/1.0.0"
  @predicate "dd.entity_normalized"

  # Deterministic normalization of an authoritative fetch record: high
  # extraction quality, source reliability below full corroboration.
  @confidence 0.9

  @artifact_hash_format ~r/^[a-f0-9]{64}$/

  @type emit_error ::
          :invalid_artifact_hash
          | :invalid_entity_attrs
          | term()

  @doc """
  Emits a provenance assertion for a normalized DD entity.

  - `fetch_record` - the `dd_fetch_records` row whose `content_hash` becomes
    the assertion's `artifact_hash`
  - `entity_attrs` - the `PrismaticDd.Source.normalize/1` output
    (`name`/`type`/`source_id`/`identifiers`/`attributes`)

  Returns `{:ok, assertions}` on success, `{:error, reason}` on failure
  (telemetry event fired, never a crash).
  """
  @spec emit_from_fetch_record(FetchRecord.t(), map()) ::
          {:ok, [ProvenanceAssertion.t()]} | {:error, emit_error()}
  def emit_from_fetch_record(%FetchRecord{} = fetch_record, entity_attrs)
      when is_map(entity_attrs) do
    case build_assertion_attrs(fetch_record, entity_attrs) do
      {:ok, attrs} ->
        attrs
        |> List.wrap()
        |> ProvenanceAssertions.create_many()
        |> report_emission(fetch_record)

      {:error, reason} ->
        report_emission({:error, reason}, fetch_record)
    end
  end

  @doc """
  Builds the assertion attrs map for a normalized DD entity (pure).

  Returns `{:error, :invalid_artifact_hash}` when the fetch record does not
  carry a lowercase 64-hex SHA-256 content hash, and
  `{:error, :invalid_entity_attrs}` when the normalize output lacks both a
  source_id and a name to reference the subject by.
  """
  @spec build_assertion_attrs(FetchRecord.t(), map()) ::
          {:ok, map()} | {:error, :invalid_artifact_hash | :invalid_entity_attrs}
  def build_assertion_attrs(%FetchRecord{} = fetch_record, entity_attrs)
      when is_map(entity_attrs) do
    with :ok <- validate_artifact_hash(fetch_record.content_hash),
         {:ok, subject_ref} <- subject_ref(fetch_record, entity_attrs) do
      {:ok,
       %{
         artifact_hash: fetch_record.content_hash,
         subject_entity_ref: subject_ref,
         predicate: @predicate,
         object: %{
           "name" => Map.get(entity_attrs, :name),
           "type" => Map.get(entity_attrs, :type),
           "source_id" => Map.get(entity_attrs, :source_id),
           "source_group" => fetch_record.source_group,
           "source_adapter" => fetch_record.source_adapter,
           "identifiers" => Map.get(entity_attrs, :identifiers, %{}),
           "attributes" => Map.get(entity_attrs, :attributes, %{})
         },
         confidence: @confidence,
         extractor: @extractor,
         extracted_at: DateTime.utc_now()
       }}
    end
  end

  ## Private Functions

  defp validate_artifact_hash(hash) when is_binary(hash) do
    if Regex.match?(@artifact_hash_format, hash) do
      :ok
    else
      {:error, :invalid_artifact_hash}
    end
  end

  defp validate_artifact_hash(_other), do: {:error, :invalid_artifact_hash}

  defp subject_ref(fetch_record, entity_attrs) do
    case Map.get(entity_attrs, :source_id) || Map.get(entity_attrs, :name) do
      nil ->
        {:error, :invalid_entity_attrs}

      "" ->
        {:error, :invalid_entity_attrs}

      reference ->
        {:ok, "#{fetch_record.source_group}:#{reference}"}
    end
  end

  defp report_emission({:ok, assertions}, fetch_record) do
    :telemetry.execute(
      [:prismatic_dd, :provenance, :assertions_emitted],
      %{count: length(assertions)},
      %{fetch_record_id: fetch_record.id, artifact_hash: fetch_record.content_hash}
    )

    {:ok, assertions}
  end

  defp report_emission({:error, reason}, fetch_record) do
    :telemetry.execute(
      [:prismatic_dd, :provenance, :assertion_emission_failed],
      %{count: 1},
      %{
        fetch_record_id: fetch_record.id,
        artifact_hash: fetch_record.content_hash,
        reason: summarize_reason(reason)
      }
    )

    Logger.debug(
      "[DD.ProvenanceEmission] Assertion emission failed for fetch record " <>
        "#{inspect(fetch_record.id)}: #{inspect(reason)}"
    )

    {:error, reason}
  end

  defp summarize_reason(:repo_unavailable), do: :repo_unavailable
  defp summarize_reason(:invalid_artifact_hash), do: :invalid_artifact_hash
  defp summarize_reason(:invalid_entity_attrs), do: :invalid_entity_attrs
  defp summarize_reason({:invalid_assertion, _index, _detail}), do: :invalid_assertion
  defp summarize_reason({:batch_insert_failed, _step, _detail}), do: :batch_insert_failed
  defp summarize_reason(_other), do: :unknown
end
