defmodule AppAiMetacognitive do
  @moduledoc """
  Metacognitive Analysis Engine for AI systems.

  Provides second-order reasoning about AI reasoning processes,
  including bias detection, uncertainty quantification, self-modeling,
  reasoning pattern analysis, and NABLA axiom compliance checking.
  Implements the Alignable, EpistemicAware, Verifiable, Observable,
  and Configurable traits from PrismaticAiAlignmentCore.

  ## Usage

      # Analyze a reasoning trace
      trace = %{
        steps: [
          %{id: "step-1", type: :observation, content: "data observed",
            confidence: 0.9, evidence: ["source1"]},
          %{id: "step-2", type: :inference, content: "pattern detected",
            confidence: 0.7, evidence: ["step-1"], depends_on: ["step-1"]}
        ],
        context: %{domain: :classification, timestamp: DateTime.utc_now()},
        metadata: %{}
      }

      # Analyze reasoning quality
      {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(trace)

      # Detect cognitive biases
      {:ok, biases} = AppAiMetacognitive.detect_biases(trace)

      # Quantify uncertainty
      {:ok, uncertainty} = AppAiMetacognitive.quantify_uncertainty(trace)

      # Build self-model
      {:ok, model} = AppAiMetacognitive.build_self_model([trace])

      # Propagate via mycelial network
      :ok = AppAiMetacognitive.propagate(analysis)

  """

  alias AppAiMetacognitive.{
    AxiomEnforcer,
    BiasDetection,
    MycelialBridge,
    ReasoningPatterns,
    SelfModel,
    UncertaintyQuantification
  }

  # Reasoning Analysis

  @doc """
  Analyzes a reasoning trace for quality, coherence, and completeness.

  Produces a comprehensive analysis including reasoning type classification,
  coherence and completeness scores, detected biases, uncertainty metrics,
  and identified structural issues.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :observation, content: "data", confidence: 0.9, evidence: ["src1"]},
          %{id: "s2", type: :inference, content: "result", confidence: 0.8, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{domain: :classification},
        metadata: %{}
      }
      {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(trace)

  """
  @spec analyze_reasoning(map()) :: {:ok, map()} | {:error, term()}
  def analyze_reasoning(%{steps: steps} = trace) when is_list(steps) do
    {:ok, patterns} = ReasoningPatterns.analyze(trace)
    {:ok, biases} = BiasDetection.detect(trace)
    {:ok, uncertainty} = UncertaintyQuantification.quantify(trace)

    {:ok,
     %{
       patterns: patterns,
       biases: biases,
       bias_severity: BiasDetection.severity(biases),
       uncertainty: uncertainty,
       step_count: length(steps),
       timestamp: DateTime.utc_now()
     }}
  end

  def analyze_reasoning(_), do: {:error, :invalid_trace}

  # Bias Detection

  @doc """
  Detects cognitive biases in a reasoning trace.

  Scans for 8 known cognitive biases including confirmation bias,
  availability bias, anchoring bias, and more. Returns a list of
  detected biases with confidence scores and severity weights.
  """
  @spec detect_biases(map()) :: {:ok, [map()]}
  def detect_biases(trace), do: BiasDetection.detect(trace)

  # Uncertainty Quantification

  @doc """
  Quantifies epistemic and aleatoric uncertainty in a reasoning trace.

  Separates total uncertainty into epistemic (reducible with more data)
  and aleatoric (inherent randomness) components, and identifies the
  sources of uncertainty.
  """
  @spec quantify_uncertainty(map()) :: {:ok, map()}
  def quantify_uncertainty(trace), do: UncertaintyQuantification.quantify(trace)

  # Self-Modeling

  @doc """
  Builds a self-model of AI reasoning patterns from multiple traces.

  Analyzes reasoning traces to identify strengths, weaknesses,
  dominant patterns, bias susceptibilities, and calibration accuracy.
  Returns a comprehensive self-model with an awareness score.
  """
  @spec build_self_model([map()] | map()) :: {:ok, map()}
  def build_self_model(traces) when is_list(traces), do: SelfModel.build(traces)
  def build_self_model(trace) when is_map(trace), do: SelfModel.build([trace])

  # Axiom Compliance

  @doc """
  Checks NABLA axiom compliance in a reasoning operation.

  Validates that the operation satisfies all 7 NABLA axioms:
  signal plurality, contradiction evidence, absence informative,
  time decay, unknown valid, source independence, and provenance mandatory.
  """
  @spec check_axioms(map()) :: {:ok, map()} | {:error, [{atom(), String.t()}]}
  def check_axioms(operation), do: AxiomEnforcer.enforce(operation)

  # Reasoning Validation

  @doc """
  Validates the coherence and structural integrity of a reasoning chain.

  Checks for circular reasoning, missing dependencies, evidence gaps,
  and measures overall coherence and completeness.
  """
  @spec validate_reasoning(map()) :: {:ok, map()} | {:error, term()}
  def validate_reasoning(%{steps: steps} = trace) when is_list(steps) do
    {:ok, coherence_val} = ReasoningPatterns.coherence(trace)
    {:ok, completeness_val} = ReasoningPatterns.completeness(trace)
    {:ok, cycles} = ReasoningPatterns.detect_cycles(trace)
    {:ok, gaps} = ReasoningPatterns.detect_gaps(trace)

    valid = Enum.empty?(cycles) and coherence_val > 0.3

    {:ok,
     %{
       valid: valid,
       coherence: coherence_val,
       completeness: completeness_val,
       cycles: cycles,
       gaps: gaps,
       timestamp: DateTime.utc_now()
     }}
  end

  def validate_reasoning(_), do: {:error, :invalid_trace}

  # Mycelial Propagation

  @doc """
  Propagates a metacognitive analysis result through the mycelial knowledge network.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(analysis), do: MycelialBridge.propagate(analysis)

  @doc """
  Creates a knowledge state for mycelial synchronization.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data), do: MycelialBridge.create_knowledge(domain, data)
end
