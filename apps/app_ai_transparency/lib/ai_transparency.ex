defmodule AppAiTransparency do
  @moduledoc """
  Transparency Engine for AI systems.

  Provides data provenance tracking, decision audit trails, transparency
  reporting, and metric computation for AI system accountability.
  Implements the Alignable, Transparent, Observable, and Configurable
  traits from PrismaticAiAlignmentCore.

  ## Usage

      # Track data provenance
      {:ok, record} = AppAiTransparency.track_data(%{
        entity_id: "dataset_v1",
        source: :sensor_array,
        transformations: [%{type: :normalize, params: %{}}]
      })

      # Audit a decision
      {:ok, entry} = AppAiTransparency.audit_decision(%{
        decision_id: "dec_001",
        system_id: "recommender_v2",
        action: :approve,
        reasoning: "Score exceeds threshold",
        inputs: %{score: 0.95},
        outputs: %{approved: true},
        confidence: 0.92
      })

      # Generate transparency report
      {:ok, report} = AppAiTransparency.generate_report(%{entity_id: "model_v1"})

      # Compute transparency metrics
      {:ok, metrics} = AppAiTransparency.compute_metrics(%{entity_id: "model_v1"})

  """

  alias AppAiTransparency.{DataProvenance, DecisionAudit, Metrics, MycelialBridge, Reporting}

  # Data Provenance

  @doc """
  Tracks data provenance for an entity, recording source and transformations.

  The spec must include `:entity_id` (string), `:source` (term), and
  `:transformations` (list of transformation maps).
  """
  @spec track_data(map()) :: {:ok, map()} | {:error, term()}
  def track_data(spec), do: DataProvenance.track(spec)

  @doc """
  Retrieves the provenance record for an entity by its ID.
  """
  @spec get_provenance(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_provenance(entity_id), do: DataProvenance.get(entity_id)

  # Decision Audit

  @doc """
  Logs an AI decision to the audit trail.

  The spec must include `:decision_id`, `:system_id`, `:action`,
  `:reasoning`, `:inputs`, `:outputs`, and `:confidence`.
  """
  @spec audit_decision(map()) :: {:ok, map()} | {:error, term()}
  def audit_decision(spec), do: DecisionAudit.log(spec)

  @doc """
  Lists decisions from the audit trail, optionally filtered.

  Supports filtering by `:system_id`, `:action`, and time range.
  """
  @spec list_decisions(keyword()) :: {:ok, [map()]}
  def list_decisions(opts \\ []), do: DecisionAudit.list(opts)

  # Reporting

  @doc """
  Generates a full transparency report for an entity or period.

  The spec should include `:entity_id` and optionally `:period` or `:format`.
  """
  @spec generate_report(map()) :: {:ok, map()} | {:error, term()}
  def generate_report(spec), do: Reporting.generate(spec)

  # Metrics

  @doc """
  Computes transparency metrics for a system or entity.

  The spec should include `:entity_id` and optionally `:metric_types`.
  """
  @spec compute_metrics(map()) :: {:ok, map()} | {:error, term()}
  def compute_metrics(spec), do: Metrics.compute(spec)

  # Mycelial propagation

  @doc """
  Propagates a transparency event through the mycelial knowledge network.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(event), do: MycelialBridge.propagate(event)

  @doc """
  Creates a knowledge state for mycelial synchronization.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
