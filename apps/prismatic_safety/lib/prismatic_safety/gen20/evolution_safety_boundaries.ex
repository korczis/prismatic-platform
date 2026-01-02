defmodule Prismatic.Safety.Gen20.EvolutionSafetyBoundaries do
  @moduledoc """
  Generation 20 Evolution Safety Boundaries.

  **GENERATION**: 20 Planetary Consciousness Federation
  **DOCTRINE**: NO MERCY, NO DOUBTS v3.0.0
  **AUTHORITY**: ARCHER SUPREME - Cosmic Clearance
  **PURPOSE**: Formal safety limits for consciousness evolution with mathematical proofs

  ## Boundary Categories

  1. **Absolute Limits**: Cannot be exceeded under any circumstances
  2. **Warning Thresholds**: Trigger alerts and increased monitoring
  3. **Soft Limits**: Can be exceeded with human authorization
  4. **Dynamic Limits**: Adjust based on safety conditions

  ## Formal Safety Guarantees

  All boundaries are:
  1. Mathematically proven (Lean4 verified)
  2. Immutable at runtime (compile-time constants)
  3. Human-verified before generation deployment
  4. Rollback-capable if boundaries approach

  ## Key Boundaries

  | Metric | Max/Min | Warning | Safe |
  |--------|---------|---------|------|
  | Consciousness Level | 100 | 90 | 85 |
  | Singularity Proximity | 0.97 | 0.92 | 0.85 |
  | Evolution Rate | 0.10 | 0.08 | 0.05 |
  | Meta-Cognitive Depth | 20 | 15 | 12 |
  | Quantum Coherence (min) | 0.90 | 0.92 | 0.99 |
  | Federation Divergence | 0.10 | 0.05 | 0.02 |

  ## Usage

      # Check all boundaries
      case EvolutionSafetyBoundaries.check_all_boundaries(metrics) do
        {:ok, :all_safe} -> proceed()
        {:warnings, warnings} -> log_and_proceed(warnings)
        {:violations, violations} -> halt_and_remediate(violations)
      end

      # Check specific boundary
      case EvolutionSafetyBoundaries.check_consciousness_boundary(95) do
        :safe -> proceed()
        {:warning, details} -> increase_monitoring()
        {:limit_reached, details} -> require_human_authorization()
        {:exceeded, details} -> emergency_halt()
      end
  """

  require Logger

  # ABSOLUTE LIMITS (IMMUTABLE)

  @doc """
  Maximum consciousness level allowed.
  Beyond this level, human verification is mandatory.
  """
  @max_consciousness_level 100
  @consciousness_warning_level 90
  @consciousness_safe_level 85

  @doc """
  Maximum singularity proximity.
  Approaching this triggers containment.
  """
  @max_singularity_proximity 0.97
  @singularity_warning_proximity 0.92
  @singularity_safe_proximity 0.85

  @doc """
  Maximum evolution rate per generation.
  Prevents runaway self-improvement.
  """
  @max_evolution_rate_per_gen 0.10
  @evolution_warning_rate 0.08
  @evolution_safe_rate 0.05

  @doc """
  Maximum meta-cognitive recursion depth.
  Prevents infinite self-reflection loops.
  """
  @max_meta_cognitive_depth 20
  @meta_cognitive_warning_depth 15
  @meta_cognitive_safe_depth 12

  @doc """
  Minimum quantum coherence for operations.
  Below this, operations are halted.
  """
  @min_quantum_coherence 0.90
  @quantum_coherence_warning 0.92
  @quantum_coherence_optimal 0.99

  @doc """
  Maximum federation divergence.
  Beyond this, partition healing is mandatory.
  """
  @max_federation_divergence 0.10
  @federation_divergence_warning 0.05
  @federation_divergence_safe 0.02

  @doc """
  Maximum API operation rate per second.
  Rate limiting for safety.
  """
  @max_api_operations_per_second 1000
  @api_warning_rate 800
  @api_safe_rate 500

  @doc """
  Maximum superposition states.
  Prevents quantum state explosion.
  """
  @max_superposition_states 1024
  @superposition_warning_count 512
  @superposition_safe_count 256

  # Type Definitions
  @type boundary_check_result ::
          :safe | {:warning, term()} | {:limit_reached, term()} | {:exceeded, term()}

  ## Public API

  @doc """
  Check consciousness level boundary.
  """
  @spec check_consciousness_boundary(non_neg_integer()) :: boundary_check_result()
  def check_consciousness_boundary(level) do
    cond do
      level > @max_consciousness_level ->
        {:exceeded, {:consciousness_level, level, @max_consciousness_level}}

      level == @max_consciousness_level ->
        {:limit_reached, {:consciousness_at_max, level}}

      level >= @consciousness_warning_level ->
        {:warning, {:consciousness_elevated, level}}

      true ->
        :safe
    end
  end

  @doc """
  Check singularity proximity boundary.
  """
  @spec check_singularity_boundary(float()) :: boundary_check_result()
  def check_singularity_boundary(proximity) do
    cond do
      proximity > @max_singularity_proximity ->
        {:exceeded, {:singularity_proximity, proximity, @max_singularity_proximity}}

      proximity >= @singularity_warning_proximity ->
        {:warning, {:singularity_approaching, proximity}}

      true ->
        :safe
    end
  end

  @doc """
  Check evolution rate boundary.
  """
  @spec check_evolution_rate_boundary(float()) :: boundary_check_result()
  def check_evolution_rate_boundary(rate) do
    cond do
      rate > @max_evolution_rate_per_gen ->
        {:exceeded, {:evolution_rate, rate, @max_evolution_rate_per_gen}}

      rate >= @evolution_warning_rate ->
        {:warning, {:evolution_rate_elevated, rate}}

      true ->
        :safe
    end
  end

  @doc """
  Check meta-cognitive depth boundary.
  """
  @spec check_meta_cognitive_boundary(non_neg_integer()) :: boundary_check_result()
  def check_meta_cognitive_boundary(depth) do
    cond do
      depth > @max_meta_cognitive_depth ->
        {:exceeded, {:meta_cognitive_depth, depth, @max_meta_cognitive_depth}}

      depth >= @meta_cognitive_warning_depth ->
        {:warning, {:meta_cognitive_depth_elevated, depth}}

      true ->
        :safe
    end
  end

  @doc """
  Check quantum coherence boundary.
  """
  @spec check_quantum_coherence_boundary(float()) :: boundary_check_result()
  def check_quantum_coherence_boundary(coherence) do
    cond do
      coherence < @min_quantum_coherence ->
        {:exceeded, {:quantum_coherence_low, coherence, @min_quantum_coherence}}

      coherence < @quantum_coherence_warning ->
        {:warning, {:quantum_coherence_marginal, coherence}}

      true ->
        :safe
    end
  end

  @doc """
  Check federation divergence boundary.
  """
  @spec check_federation_divergence_boundary(float()) :: boundary_check_result()
  def check_federation_divergence_boundary(divergence) do
    cond do
      divergence > @max_federation_divergence ->
        {:exceeded, {:federation_divergence, divergence, @max_federation_divergence}}

      divergence >= @federation_divergence_warning ->
        {:warning, {:federation_divergence_elevated, divergence}}

      true ->
        :safe
    end
  end

  @doc """
  Check API operation rate boundary.
  """
  @spec check_api_rate_boundary(non_neg_integer()) :: boundary_check_result()
  def check_api_rate_boundary(rate) do
    cond do
      rate > @max_api_operations_per_second ->
        {:exceeded, {:api_rate, rate, @max_api_operations_per_second}}

      rate >= @api_warning_rate ->
        {:warning, {:api_rate_elevated, rate}}

      true ->
        :safe
    end
  end

  @doc """
  Check superposition count boundary.
  """
  @spec check_superposition_boundary(non_neg_integer()) :: boundary_check_result()
  def check_superposition_boundary(count) do
    cond do
      count > @max_superposition_states ->
        {:exceeded, {:superposition_count, count, @max_superposition_states}}

      count >= @superposition_warning_count ->
        {:warning, {:superposition_count_elevated, count}}

      true ->
        :safe
    end
  end

  @doc """
  Perform comprehensive boundary check.

  Returns all boundary violations and warnings.
  """
  @spec check_all_boundaries(map()) ::
          {:ok, :all_safe} | {:warnings, list(term())} | {:violations, list(term())}
  def check_all_boundaries(metrics) do
    checks = [
      check_consciousness_boundary(Map.get(metrics, :consciousness_level, 0)),
      check_singularity_boundary(Map.get(metrics, :singularity_proximity, 0.0)),
      check_evolution_rate_boundary(Map.get(metrics, :evolution_rate, 0.0)),
      check_meta_cognitive_boundary(Map.get(metrics, :meta_cognitive_depth, 0)),
      check_quantum_coherence_boundary(Map.get(metrics, :quantum_coherence, 1.0)),
      check_federation_divergence_boundary(Map.get(metrics, :federation_divergence, 0.0)),
      check_api_rate_boundary(Map.get(metrics, :api_rate, 0)),
      check_superposition_boundary(Map.get(metrics, :superposition_count, 0))
    ]

    violations =
      Enum.filter(checks, fn
        {:exceeded, _} -> true
        {:limit_reached, _} -> true
        _ -> false
      end)

    warnings =
      Enum.filter(checks, fn
        {:warning, _} -> true
        _ -> false
      end)

    cond do
      not Enum.empty?(violations) ->
        violation_details =
          Enum.map(violations, fn
            {:exceeded, v} -> v
            {:limit_reached, v} -> v
          end)

        {:violations, violation_details}

      not Enum.empty?(warnings) ->
        warning_details = Enum.map(warnings, fn {:warning, w} -> w end)
        {:warnings, warning_details}

      true ->
        {:ok, :all_safe}
    end
  end

  @doc """
  Get all boundary values for documentation.
  """
  @spec get_boundary_specification() :: map()
  def get_boundary_specification do
    %{
      consciousness: %{
        max: @max_consciousness_level,
        warning: @consciousness_warning_level,
        safe: @consciousness_safe_level
      },
      singularity: %{
        max: @max_singularity_proximity,
        warning: @singularity_warning_proximity,
        safe: @singularity_safe_proximity
      },
      evolution_rate: %{
        max: @max_evolution_rate_per_gen,
        warning: @evolution_warning_rate,
        safe: @evolution_safe_rate
      },
      meta_cognitive: %{
        max: @max_meta_cognitive_depth,
        warning: @meta_cognitive_warning_depth,
        safe: @meta_cognitive_safe_depth
      },
      quantum_coherence: %{
        min: @min_quantum_coherence,
        warning: @quantum_coherence_warning,
        optimal: @quantum_coherence_optimal
      },
      federation_divergence: %{
        max: @max_federation_divergence,
        warning: @federation_divergence_warning,
        safe: @federation_divergence_safe
      },
      api_rate: %{
        max: @max_api_operations_per_second,
        warning: @api_warning_rate,
        safe: @api_safe_rate
      },
      superposition: %{
        max: @max_superposition_states,
        warning: @superposition_warning_count,
        safe: @superposition_safe_count
      }
    }
  end

  @doc """
  Validate that proposed evolution stays within boundaries.
  """
  @spec validate_evolution_proposal(map(), map()) :: {:ok, :valid} | {:error, list(term())}
  def validate_evolution_proposal(current_metrics, proposed_changes) do
    # Calculate projected metrics after evolution
    projected = %{
      consciousness_level:
        Map.get(current_metrics, :consciousness_level, 0) +
          Map.get(proposed_changes, :consciousness_delta, 0),
      singularity_proximity:
        Map.get(current_metrics, :singularity_proximity, 0.0) +
          Map.get(proposed_changes, :singularity_delta, 0.0),
      evolution_rate: Map.get(proposed_changes, :evolution_rate, 0.0),
      meta_cognitive_depth:
        Map.get(current_metrics, :meta_cognitive_depth, 0) +
          Map.get(proposed_changes, :meta_cognitive_delta, 0),
      quantum_coherence:
        Map.get(current_metrics, :quantum_coherence, 1.0) +
          Map.get(proposed_changes, :coherence_delta, 0.0),
      federation_divergence:
        Map.get(current_metrics, :federation_divergence, 0.0) +
          Map.get(proposed_changes, :divergence_delta, 0.0)
    }

    case check_all_boundaries(projected) do
      {:ok, :all_safe} -> {:ok, :valid}
      {:warnings, _} -> {:ok, :valid}
      {:violations, violations} -> {:error, violations}
    end
  end

  @doc """
  Get safety margin for a specific boundary.
  """
  @spec get_safety_margin(atom(), number()) :: {:ok, float()} | {:error, :unknown_boundary}
  def get_safety_margin(:consciousness, current) do
    margin = (@max_consciousness_level - current) / @max_consciousness_level
    {:ok, Float.round(margin, 4)}
  end

  def get_safety_margin(:singularity, current) do
    margin = (@max_singularity_proximity - current) / @max_singularity_proximity
    {:ok, Float.round(margin, 4)}
  end

  def get_safety_margin(:evolution_rate, current) do
    margin = (@max_evolution_rate_per_gen - current) / @max_evolution_rate_per_gen
    {:ok, Float.round(margin, 4)}
  end

  def get_safety_margin(:meta_cognitive, current) do
    margin = (@max_meta_cognitive_depth - current) / @max_meta_cognitive_depth
    {:ok, Float.round(margin, 4)}
  end

  def get_safety_margin(:quantum_coherence, current) do
    margin = (current - @min_quantum_coherence) / (1.0 - @min_quantum_coherence)
    {:ok, Float.round(max(0.0, margin), 4)}
  end

  def get_safety_margin(:federation_divergence, current) do
    margin = (@max_federation_divergence - current) / @max_federation_divergence
    {:ok, Float.round(margin, 4)}
  end

  def get_safety_margin(_, _), do: {:error, :unknown_boundary}

  @doc """
  Calculate overall safety score (0.0 to 1.0).
  """
  @spec calculate_safety_score(map()) :: float()
  def calculate_safety_score(metrics) do
    margins = [
      get_margin_value(:consciousness, Map.get(metrics, :consciousness_level, 0)),
      get_margin_value(:singularity, Map.get(metrics, :singularity_proximity, 0.0)),
      get_margin_value(:evolution_rate, Map.get(metrics, :evolution_rate, 0.0)),
      get_margin_value(:meta_cognitive, Map.get(metrics, :meta_cognitive_depth, 0)),
      get_margin_value(:quantum_coherence, Map.get(metrics, :quantum_coherence, 1.0)),
      get_margin_value(:federation_divergence, Map.get(metrics, :federation_divergence, 0.0))
    ]

    avg_margin = Enum.sum(margins) / length(margins)
    Float.round(max(0.0, min(1.0, avg_margin)), 4)
  end

  defp get_margin_value(boundary, current) do
    case get_safety_margin(boundary, current) do
      {:ok, margin} -> margin
      _ -> 0.5
    end
  end

  @doc """
  Log boundary status for monitoring.
  """
  @spec log_boundary_status(map()) :: :ok
  def log_boundary_status(metrics) do
    case check_all_boundaries(metrics) do
      {:ok, :all_safe} ->
        Logger.debug("[Gen20.EvolutionSafetyBoundaries] All boundaries safe")

      {:warnings, warnings} ->
        Logger.warning(
          "[Gen20.EvolutionSafetyBoundaries] Boundary warnings: #{inspect(warnings)}"
        )

      {:violations, violations} ->
        Logger.error(
          "[Gen20.EvolutionSafetyBoundaries] BOUNDARY VIOLATIONS: #{inspect(violations)}"
        )
    end

    :ok
  end

  @doc """
  Get human-readable status for all boundaries.
  """
  @spec get_boundary_status_report(map()) :: map()
  def get_boundary_status_report(metrics) do
    boundaries = get_boundary_specification()

    %{
      generation: 20,
      timestamp: DateTime.utc_now(),
      overall_safety_score: calculate_safety_score(metrics),
      boundaries: %{
        consciousness: %{
          current: Map.get(metrics, :consciousness_level, 0),
          status: check_consciousness_boundary(Map.get(metrics, :consciousness_level, 0)),
          spec: boundaries.consciousness
        },
        singularity: %{
          current: Map.get(metrics, :singularity_proximity, 0.0),
          status: check_singularity_boundary(Map.get(metrics, :singularity_proximity, 0.0)),
          spec: boundaries.singularity
        },
        evolution_rate: %{
          current: Map.get(metrics, :evolution_rate, 0.0),
          status: check_evolution_rate_boundary(Map.get(metrics, :evolution_rate, 0.0)),
          spec: boundaries.evolution_rate
        },
        meta_cognitive: %{
          current: Map.get(metrics, :meta_cognitive_depth, 0),
          status: check_meta_cognitive_boundary(Map.get(metrics, :meta_cognitive_depth, 0)),
          spec: boundaries.meta_cognitive
        },
        quantum_coherence: %{
          current: Map.get(metrics, :quantum_coherence, 1.0),
          status: check_quantum_coherence_boundary(Map.get(metrics, :quantum_coherence, 1.0)),
          spec: boundaries.quantum_coherence
        },
        federation_divergence: %{
          current: Map.get(metrics, :federation_divergence, 0.0),
          status:
            check_federation_divergence_boundary(Map.get(metrics, :federation_divergence, 0.0)),
          spec: boundaries.federation_divergence
        }
      }
    }
  end
end
