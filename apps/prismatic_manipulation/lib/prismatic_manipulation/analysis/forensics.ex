defmodule PrismaticManipulation.Analysis.Forensics do
  @moduledoc """
  Forensic analysis module for manipulation incidents.

  BLACK variant only. Provides:
  - Evidence collection with chain-of-custody
  - Timeline reconstruction
  - Attribution analysis
  - Report generation
  """

  require Logger

  @doc """
  Collect evidence for an incident.

  Requires BLACK variant authorization and legal basis.
  """
  @spec collect(incident :: map(), authorization :: map()) ::
          {:ok, evidence :: map()} | {:error, term()}
  def collect(incident, authorization) do
    with :ok <- validate_authorization(authorization),
         {:ok, evidence_items} <- gather_evidence(incident),
         {:ok, chain} <- initialize_chain_of_custody(evidence_items, authorization) do
      {:ok, %{
        incident_id: Map.get(incident, :id),
        evidence_items: evidence_items,
        chain_of_custody: chain,
        collected_at: DateTime.utc_now(),
        collected_by: Map.get(authorization, :collector_id),
        legal_basis: Map.get(authorization, :legal_basis)
      }}
    end
  end

  @doc """
  Build timeline for an incident.
  """
  @spec build_timeline(incident :: map(), evidence :: map()) ::
          {:ok, timeline :: [map()]} | {:error, term()}
  def build_timeline(_incident, evidence) do
    events =
      evidence.evidence_items
      |> Enum.map(&extract_timeline_event/1)
      |> Enum.sort_by(& &1.timestamp, DateTime)

    {:ok, events}
  end

  @doc """
  Analyze attribution for an incident.
  """
  @spec analyze_attribution(incident :: map(), evidence :: map()) ::
          {:ok, attribution :: map()} | {:error, term()}
  def analyze_attribution(incident, _evidence) do
    # Placeholder for attribution analysis
    {:ok, %{
      incident_id: Map.get(incident, :id),
      confidence: 0.0,
      potential_sources: [],
      indicators: [],
      note: "Attribution analysis requires additional data sources"
    }}
  end

  @doc """
  Generate forensic report.
  """
  @spec generate_report(incident :: map(), evidence :: map(), timeline :: [map()], attribution :: map()) ::
          {:ok, report :: map()} | {:error, term()}
  def generate_report(incident, evidence, timeline, attribution) do
    report = %{
      id: generate_report_id(),
      incident_id: Map.get(incident, :id),
      executive_summary: build_executive_summary(incident, evidence),
      evidence_summary: summarize_evidence(evidence),
      timeline: timeline,
      attribution: attribution,
      recommendations: generate_recommendations(incident, evidence),
      generated_at: DateTime.utc_now(),
      classification: "CONFIDENTIAL"
    }

    {:ok, report}
  end

  # Private functions

  defp validate_authorization(authorization) do
    required_fields = [:type, :level, :legal_basis]

    missing =
      required_fields
      |> Enum.filter(fn field -> is_nil(Map.get(authorization, field)) end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_authorization_fields, missing}}
    end
  end

  defp gather_evidence(incident) do
    # Gather evidence from incident data
    items = [
      %{
        type: :incident_data,
        data: incident,
        timestamp: DateTime.utc_now(),
        hash: hash_data(incident)
      }
    ]

    {:ok, items}
  end

  defp initialize_chain_of_custody(evidence_items, authorization) do
    chain = %{
      id: generate_chain_id(),
      items: Enum.map(evidence_items, & &1.hash),
      custodian: Map.get(authorization, :collector_id),
      created_at: DateTime.utc_now(),
      transfers: []
    }

    {:ok, chain}
  end

  defp extract_timeline_event(evidence_item) do
    %{
      timestamp: evidence_item.timestamp,
      type: evidence_item.type,
      description: "Evidence collected: #{evidence_item.type}",
      evidence_hash: evidence_item.hash
    }
  end

  defp build_executive_summary(incident, evidence) do
    "Forensic analysis of incident #{incident[:id]}. " <>
      "Collected #{length(evidence.evidence_items)} evidence items."
  end

  defp summarize_evidence(evidence) do
    %{
      total_items: length(evidence.evidence_items),
      types: Enum.map(evidence.evidence_items, & &1.type) |> Enum.uniq(),
      chain_of_custody_intact: true
    }
  end

  defp generate_recommendations(_incident, _evidence) do
    [
      "Continue monitoring for related incidents",
      "Review and strengthen affected controls",
      "Document lessons learned"
    ]
  end

  defp hash_data(data) do
    :crypto.hash(:sha256, :erlang.term_to_binary(data))
    |> Base.encode16(case: :lower)
  end

  defp generate_report_id do
    "FRPT-#{Date.utc_today()}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_chain_id do
    "COC-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end
end
