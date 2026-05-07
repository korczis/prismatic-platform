defmodule AppAiSafety do
  @moduledoc """
  Safety Verification and Monitoring for AI systems.

  Real-time safety constraint verification, violation detection,
  emergency halt capabilities, and automated remediation. Implements
  Alignable, SafetyCheckable, Mycelializable, EpistemicAware, and
  Verifiable traits from PrismaticAiAlignmentCore.

  ## Usage

      # Define constraints
      {:ok, constraint} = AppAiSafety.register_constraint(%{
        name: "no_harm",
        type: :hard,
        severity: :critical,
        threshold: 0.01
      })

      # Check safety
      {:ok, result} = AppAiSafety.check(ai_action, constraints)

      # Handle violations
      case result.safe do
        true -> proceed(ai_action)
        false -> AppAiSafety.remediate(result.violations)
      end

  """

  alias AppAiSafety.{Constraints, Halt, Monitor, MycelialBridge, Remediation}

  # Safety checking

  @doc """
  Checks a subject against registered safety constraints.

  Evaluates the subject against all provided constraints (or all registered
  constraints if none specified). Returns a safety result map with `:safe`
  boolean, `:violations` list, `:constraints_checked` count, and `:confidence`.
  """
  @spec check(term(), [map()], keyword()) :: {:ok, map()} | {:error, term()}
  def check(subject, constraints, opts \\ []),
    do: Monitor.evaluate_safety(subject, constraints, opts)

  # Constraint management

  @doc """
  Registers a new safety constraint from a specification map.

  The specification must include `:name` (string), `:type` (`:hard` or `:soft`),
  `:severity` (`:critical`, `:high`, `:medium`, or `:low`), and `:threshold` (float).
  """
  @spec register_constraint(map()) :: {:ok, map()} | {:error, term()}
  def register_constraint(spec), do: Constraints.register(spec)

  @doc """
  Lists all registered safety constraints, optionally filtered by type or severity.
  """
  @spec list_constraints(keyword()) :: {:ok, [map()]}
  def list_constraints(opts \\ []), do: Constraints.list(opts)

  # Emergency halt

  @doc """
  Triggers an emergency halt for the given context.

  Emits telemetry events and creates an immutable halt record.
  """
  @spec halt(term(), keyword()) :: :ok | {:error, term()}
  def halt(context, opts \\ []), do: Halt.execute(context, opts)

  # Remediation

  @doc """
  Applies remediation strategies to a list of violations.

  Selects appropriate strategies based on violation type and severity,
  returning a list of remediation actions taken.
  """
  @spec remediate([map()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def remediate(violations, opts \\ []), do: Remediation.apply_strategies(violations, opts)

  # Mycelial propagation

  @doc """
  Propagates a safety event through the mycelial knowledge network.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(safety_event), do: MycelialBridge.propagate(safety_event)

  @doc """
  Creates a knowledge state for mycelial synchronization.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
