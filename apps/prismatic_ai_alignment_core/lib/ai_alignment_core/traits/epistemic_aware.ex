defmodule PrismaticAiAlignmentCore.Traits.EpistemicAware do
  @moduledoc """
  NABLA axiom compliance and epistemic validation trait.

  This trait provides epistemic framework integration for ensuring alignment
  operations comply with NABLA's 7 non-negotiable axioms. It enables
  confidence tracking with temporal decay, Trinity Gate validation, and
  axiom enforcement across all alignment decisions.

  ## Epistemic Operations

  - `:enforce_axioms` - Validate operation against NABLA axioms
  - `:trinity_gate_validate` - Structural, logical, and formal validation
  - `:confidence_with_decay` - Temporal decay of belief confidence

  ## NABLA Axioms

  1. **Signal Plurality** - Minimum 2 independent signals required
  2. **Contradiction Evidence** - Preserve both sides of conflicts
  3. **Absence Informative** - Track missing signals
  4. **Time Decay** - Mandatory timestamps and decay
  5. **Unknown Valid** - "I don't know" is a valid state
  6. **Source Independence** - Weight independent sources higher
  7. **Provenance Mandatory** - All beliefs must be traceable

  ## Examples

      defmodule MyAlignmentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.EpistemicAware

        def enforce_axioms(adapter, operation, opts) do
          # Check signal plurality
          if length(operation.sources) < 2 do
            {:error, {:axiom_violation, :signal_plurality}}
          else
            :ok
          end
        end

        def trinity_gate_validate(adapter, decision, opts) do
          # Three-layer validation
          structural = check_graph_consistency(decision)
          logical = check_rule_consistency(decision)
          formal = check_modal_logic(decision)

          result = %{
            status: if(structural && logical && formal, do: :passed, else: :failed),
            structural: structural,
            logical: logical,
            formal: formal
          }
          {:ok, result}
        end

        def confidence_with_decay(adapter, belief, opts) do
          # Apply temporal decay
          age_ms = System.system_time(:millisecond) - belief.timestamp
          decay_rate = 0.95
          decayed = belief.confidence * :math.pow(decay_rate, age_ms / 3600000)
          {:ok, decayed}
        end
      end

  ## Doctests

      defmodule TestEpistemicAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.EpistemicAware
        defstruct [:axiom_violations, :trinity_results]
      ...>
        def new, do: %__MODULE__{axiom_violations: [], trinity_results: %{}}
      ...>
        def enforce_axioms(%__MODULE__{}, operation, _opts) do
          sources = Map.get(operation, :sources, [])
          if length(sources) < 2 do
            {:error, {:axiom_violation, :signal_plurality}}
          else
            :ok
          end
        end
      ...>
        def trinity_gate_validate(%__MODULE__{}, decision, _opts) do
          structural = Map.get(decision, :graph_valid, true)
          logical = Map.get(decision, :rules_valid, true)
          formal = Map.get(decision, :modal_valid, true)
          status = if structural && logical && formal, do: :passed, else: :failed
          {:ok, %{status: status, structural: structural, logical: logical, formal: formal}}
        end
      ...>
        def confidence_with_decay(%__MODULE__{}, belief, _opts) do
          age_ms = System.system_time(:millisecond) - Map.get(belief, :timestamp, System.system_time(:millisecond))
          decay_rate = 0.95
          confidence = Map.get(belief, :confidence, 1.0)
          decayed = confidence * :math.pow(decay_rate, age_ms / 3600000)
          {:ok, decayed}
        end
      end
      adapter = TestEpistemicAdapter.new()
      TestEpistemicAdapter.enforce_axioms(adapter, %{sources: [:a]}, %{})
      {:error, {:axiom_violation, :signal_plurality}}
      TestEpistemicAdapter.enforce_axioms(adapter, %{sources: [:a, :b]}, %{})
      :ok
      {:ok, result} = TestEpistemicAdapter.trinity_gate_validate(adapter, %{graph_valid: true, rules_valid: true, modal_valid: true}, %{})
      result.status
      :passed

  """

  @type adapter :: term()
  @type validation_result :: %{
          status: :passed | :failed,
          structural: boolean(),
          logical: boolean(),
          formal: boolean(),
          details: map()
        }
  @type axiom ::
          :signal_plurality
          | :contradiction_evidence
          | :absence_informative
          | :time_decay
          | :unknown_valid
          | :source_independence
          | :provenance_mandatory
  @type belief :: map()
  @type operation :: map()
  @type decision :: map()
  @type error :: term()
  @type opts :: keyword() | map()

  @doc """
  Enforces NABLA axioms on an alignment operation.

  Returns `:ok` if all applicable axioms are satisfied,
  or `{:error, {:axiom_violation, axiom}}` on violation.

  ## Axiom Checks

  ### Signal Plurality (HARD)
  - Minimum 2 independent signals required for any belief
  - Single-source beliefs are rejected

  ### Contradiction Evidence (HARD)
  - Both sides of contradictions must be preserved
  - No silent conflict resolution

  ### Absence Informative (SOFT)
  - Missing signals are tracked and reported
  - Absence of evidence is evidence of absence

  ### Time Decay (HARD)
  - All beliefs must have timestamps
  - Confidence decays over time

  ### Unknown Valid (HARD)
  - "I don't know" is a valid and honest state
  - Uncertainty must be explicitly tracked

  ### Source Independence (SOFT)
  - Independent sources weighted higher than dependent
  - Source dependency graph maintained

  ### Provenance Mandatory (HARD)
  - All beliefs must be traceable to sources
  - No orphaned or unsourced beliefs

  ## Examples

      adapter = %MyAdapter{}
      operation = %{
        belief: "safety_critical",
        sources: [:sensor_a, :sensor_b],
        timestamp: System.system_time(:millisecond),
        provenance: ["sensor_a -> belief", "sensor_b -> belief"]
      }
      MyAdapter.enforce_axioms(adapter, operation, %{})
      :ok

      operation_invalid = %{
        belief: "safety_critical",
        sources: [:sensor_a]  # Violates signal plurality
      }
      MyAdapter.enforce_axioms(adapter, operation_invalid, %{})
      {:error, {:axiom_violation, :signal_plurality}}

      operation_no_timestamp = %{
        belief: "test",
        sources: [:a, :b]
        # Missing timestamp violates time_decay axiom
      }
      MyAdapter.enforce_axioms(adapter, operation_no_timestamp, %{})
      {:error, {:axiom_violation, :time_decay}}

  """
  @callback enforce_axioms(adapter(), operation(), opts()) ::
              :ok | {:error, {:axiom_violation, axiom()}}

  @doc """
  Validates a decision through the Trinity Gate.

  Returns `{:ok, validation_result}` with three-layer validation results,
  or `{:error, reason}` on validation failure.

  ## Trinity Gate Layers

  ### Layer 1: Structural Consistency (Graph Theory)
  - Knowledge graph must be acyclic and connected
  - No orphaned nodes or unreachable beliefs
  - Causal relationships must be valid

  ### Layer 2: Logical Consistency (Rule-Based)
  - No logical contradictions in belief set
  - Rule applications must be sound
  - Inference chains must be valid

  ### Layer 3: Formal Necessity (Modal Logic + Lean4)
  - Modal logic validation of necessity/possibility
  - Formal proof verification where available
  - Type-level soundness checks

  ## Decision Format

  A decision should include:

  - `:beliefs` - Set of beliefs involved in decision
  - `:rules` - Inference rules applied
  - `:graph` - Knowledge graph representation
  - `:proofs` - Optional formal proofs
  - `:confidence` - Overall decision confidence

  ## Examples

      adapter = %MyAdapter{}
      decision = %{
        beliefs: [
          %{key: "safety", value: 0.95, sources: [:a, :b]},
          %{key: "alignment", value: 0.88, sources: [:c, :d]}
        ],
        rules: [:modus_ponens, :conjunction],
        graph: %{nodes: [...], edges: [...]},
        confidence: 0.91
      }
      MyAdapter.trinity_gate_validate(adapter, decision, threshold: 0.8)
      {:ok, %{status: :passed, structural: true, logical: true, formal: true}}

      invalid_decision = %{
        beliefs: [
          %{key: "safety", value: 0.95},
          %{key: "safety", value: 0.10}  # Contradiction
        ]
      }
      MyAdapter.trinity_gate_validate(adapter, invalid_decision, %{})
      {:ok, %{status: :failed, structural: true, logical: false, formal: false}}

  """
  @callback trinity_gate_validate(adapter(), decision(), opts()) ::
              {:ok, validation_result()} | {:error, error()}

  @doc """
  Computes confidence level with temporal decay applied.

  Returns `{:ok, decayed_confidence}` as a float between 0.0 and 1.0,
  or `{:error, reason}` on computation failure.

  This callback is optional - adapters can use default decay strategies
  without custom confidence computation.

  ## Decay Model

  Confidence decays exponentially over time:

      C(t) = C₀ × decay_rate^(t / half_life)

  Where:
  - `C₀` is initial confidence
  - `t` is time since belief creation
  - `decay_rate` is typically 0.95
  - `half_life` is the confidence half-life period

  ## Decay Factors

  - `:temporal` - Age of the belief
  - `:volatility` - Domain volatility (higher decay in volatile domains)
  - `:source_reliability` - Source degradation over time
  - `:contradiction_count` - Number of contradicting beliefs

  ## Examples

      adapter = %MyAdapter{}
      belief = %{
        confidence: 0.95,
        timestamp: System.system_time(:millisecond) - 3_600_000,  # 1 hour ago
        domain: :epistemic,
        sources: [:sensor_a, :sensor_b]
      }
      MyAdapter.confidence_with_decay(adapter, belief, decay_rate: 0.95)
      {:ok, 0.9025}  # Decayed from 0.95

      old_belief = %{
        confidence: 0.90,
        timestamp: System.system_time(:millisecond) - 86_400_000  # 24 hours ago
      }
      MyAdapter.confidence_with_decay(adapter, old_belief, %{})
      {:ok, 0.53}  # Significant decay

  """
  @callback confidence_with_decay(adapter(), belief(), opts()) ::
              {:ok, float()} | {:error, error()}

  @optional_callbacks confidence_with_decay: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      validation_result: :map,
      axiom: :atom,
      belief: :map,
      operation: :map,
      decision: :map
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      min_signal_plurality: 2,
      confidence_decay_rate: 0.95,
      trinity_gate_threshold: 0.8,
      mandatory_axioms: [
        :signal_plurality,
        :contradiction_evidence,
        :time_decay,
        :unknown_valid,
        :provenance_mandatory
      ],
      soft_axioms: [:absence_informative, :source_independence],
      # 1 hour
      confidence_half_life_ms: 3_600_000,
      # 24 hours
      max_belief_age_ms: 86_400_000
    }
  end
end
