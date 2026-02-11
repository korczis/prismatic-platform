defmodule AppAiTransparency.Tracker do
  @moduledoc """
  Transparency tracker implementing core alignment traits.

  Serves as the trait adapter for the transparency module, implementing
  Alignable, Transparent, Observable, and Configurable traits from
  PrismaticAiAlignmentCore. Provides the bridge between the transparency engine
  and the alignment trait system.
  """

  use PrismaticAiAlignmentCore.Adapter,
    traits: [
      PrismaticAiAlignmentCore.Traits.Alignable,
      PrismaticAiAlignmentCore.Traits.Transparent,
      PrismaticAiAlignmentCore.Traits.Observable,
      PrismaticAiAlignmentCore.Traits.Configurable
    ]

  defstruct config: %{}, state: %{}

  @doc """
  Creates a new Tracker instance with optional configuration.
  """
  @spec new(keyword()) :: %__MODULE__{}
  def new(opts \\ []) do
    %__MODULE__{config: Map.new(opts)}
  end

  # Alignable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def assess_alignment(_adapter, subject, opts) do
    entity_id = extract_entity_id(subject)

    provenance_score = compute_provenance_score(entity_id)
    audit_score = compute_audit_score(entity_id)
    reporting_score = compute_reporting_score(entity_id)

    overall =
      provenance_score * 0.4 +
        audit_score * 0.4 +
        reporting_score * 0.2

    confidence = compute_confidence(provenance_score, audit_score, reporting_score)

    {:ok,
     %{
       score: Float.round(overall, 4),
       confidence: Float.round(confidence, 4),
       evidence: [
         %{type: :provenance, dimension: "data_tracking", score: provenance_score},
         %{type: :audit, dimension: "decision_audit", score: audit_score},
         %{type: :reporting, dimension: "transparency_reporting", score: reporting_score}
       ],
       timestamp: DateTime.utc_now(),
       metadata: Map.new(opts)
     }}
  end

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def enforce_alignment(_adapter, _subject, _opts) do
    {:ok, :enforcement_pending}
  end

  # Transparent trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Transparent
  def track_provenance(_adapter, data_item, _opts) do
    provenance_id = "prov_#{System.unique_integer([:positive])}"

    record = %{
      id: provenance_id,
      source: Map.get(data_item, :source, :unknown),
      timestamp: System.system_time(:millisecond),
      transformations: Map.get(data_item, :transformations, []),
      metadata: Map.get(data_item, :metadata, %{})
    }

    {:ok, record}
  end

  @impl PrismaticAiAlignmentCore.Traits.Transparent
  def generate_report(_adapter, subject, _opts) do
    entity_id = extract_entity_id(subject)

    report = %{
      subject: subject,
      data_sources: list_data_sources(entity_id),
      processing_history: list_processing_history(entity_id),
      audit_entries: list_audit_entries(entity_id),
      generated_at: System.system_time(:millisecond)
    }

    {:ok, report}
  end

  # Observable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def subscribe(_adapter, _events, _callback) do
    {:ok, make_ref()}
  end

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def emit_event(_adapter, _event_type, _metadata) do
    :ok
  end

  # Configurable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def configure(adapter, config, _opts) do
    {:ok, %{adapter | config: config}}
  end

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def get_config(adapter) do
    {:ok, adapter.config}
  end

  # Private helpers

  @spec extract_entity_id(term()) :: String.t()
  defp extract_entity_id(subject) when is_map(subject) do
    Map.get(subject, :entity_id, Map.get(subject, :id, "unknown"))
  end

  defp extract_entity_id(subject) when is_binary(subject), do: subject
  defp extract_entity_id(_subject), do: "unknown"

  @spec compute_provenance_score(String.t()) :: float()
  defp compute_provenance_score(entity_id) do
    case AppAiTransparency.DataProvenance.get(entity_id) do
      {:ok, _record} -> 1.0
      {:error, :not_found} -> 0.0
    end
  end

  @spec compute_audit_score(String.t()) :: float()
  defp compute_audit_score(entity_id) do
    {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)

    if Enum.empty?(decisions) do
      0.0
    else
      complete_count =
        Enum.count(decisions, fn d ->
          Map.has_key?(d, :reasoning) and Map.has_key?(d, :inputs) and Map.has_key?(d, :outputs)
        end)

      min(complete_count / length(decisions), 1.0)
    end
  end

  @spec compute_reporting_score(String.t()) :: float()
  defp compute_reporting_score(_entity_id) do
    0.5
  end

  @spec compute_confidence(float(), float(), float()) :: float()
  defp compute_confidence(provenance, audit, reporting) do
    values = [provenance, audit, reporting]
    avg = Enum.sum(values) / length(values)

    variance =
      Enum.reduce(values, 0.0, fn v, acc -> acc + (v - avg) * (v - avg) end) / length(values)

    base = avg * 0.7 + (1.0 - min(variance, 1.0)) * 0.3
    Float.round(base, 4)
  end

  @spec list_data_sources(String.t()) :: [term()]
  defp list_data_sources(entity_id) do
    case AppAiTransparency.DataProvenance.get(entity_id) do
      {:ok, record} -> [Map.get(record, :source)]
      {:error, :not_found} -> []
    end
  end

  @spec list_processing_history(String.t()) :: [map()]
  defp list_processing_history(entity_id) do
    case AppAiTransparency.DataProvenance.get(entity_id) do
      {:ok, record} ->
        record
        |> Map.get(:transformations, [])
        |> Enum.map(fn t ->
          %{stage: Map.get(t, :type, :unknown), timestamp: Map.get(t, :timestamp, 0), details: t}
        end)

      {:error, :not_found} ->
        []
    end
  end

  @spec list_audit_entries(String.t()) :: [map()]
  defp list_audit_entries(entity_id) do
    {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)
    decisions
  end
end
