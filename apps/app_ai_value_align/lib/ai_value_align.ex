defmodule AppAiValueAlign do
  @moduledoc """
  Value Alignment Engine for AI systems.

  Provides value system definition, assessment, monitoring, and
  mycelial propagation of alignment results. Implements the
  Alignable, ValueAssessable, Mycelializable, EpistemicAware,
  and Observable traits from PrismaticAiAlignmentCore.

  ## Usage

      # Define a value system
      {:ok, system} = AppAiValueAlign.define_system(%{
        name: "Organizational Values",
        dimensions: [
          %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
          %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
          %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
        ]
      })

      # Assess alignment
      {:ok, assessment} = AppAiValueAlign.assess(subject, system.id)

      # Propagate via mycelial network
      :ok = AppAiValueAlign.propagate(assessment)

  """

  alias AppAiValueAlign.{Assessor, MycelialBridge, Reconciliation, ValueSystem, Violations}

  # Value System Management

  @doc """
  Defines a new value system from a specification map.

  The specification must include `:name` (string) and `:dimensions` (list of
  dimension maps). Each dimension requires `:name`, `:weight`, `:ideal`, and
  `:tolerance` keys. Weights must sum to 1.0.
  """
  @spec define_system(map()) :: {:ok, ValueSystem.t()} | {:error, term()}
  def define_system(spec), do: ValueSystem.create(spec)

  @doc """
  Retrieves a value system by its ID.
  """
  @spec get_system(String.t()) :: {:ok, ValueSystem.t()} | {:error, :not_found}
  def get_system(system_id), do: ValueSystem.get(system_id)

  @doc """
  Lists all defined value systems.
  """
  @spec list_systems() :: {:ok, [ValueSystem.t()]}
  def list_systems, do: ValueSystem.list()

  # Assessment

  @doc """
  Assesses a subject against a value system, producing dimensional scores,
  an overall weighted score, violations, and confidence level.
  """
  @spec assess(term(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def assess(subject, system_id, opts \\ []), do: Assessor.assess(subject, system_id, opts)

  @doc """
  Assesses multiple subjects against a value system in batch.
  """
  @spec batch_assess([term()], String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def batch_assess(subjects, system_id, opts \\ []),
    do: Assessor.batch_assess(subjects, system_id, opts)

  # Violations

  @doc """
  Checks an assessment result for value alignment violations.
  """
  @spec check_violations(map()) :: {:ok, [map()]}
  def check_violations(assessment), do: Violations.check(assessment)

  # Reconciliation

  @doc """
  Reconciles two value systems using the specified strategy.

  Supported strategies: `:weighted_average` (default), `:priority`.
  """
  @spec reconcile(ValueSystem.t(), ValueSystem.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def reconcile(system_a, system_b, opts \\ []),
    do: Reconciliation.reconcile(system_a, system_b, opts)

  # Mycelial propagation

  @doc """
  Propagates an assessment result through the mycelial knowledge network.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(assessment), do: MycelialBridge.propagate(assessment)

  @doc """
  Creates a knowledge state for mycelial synchronization.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
