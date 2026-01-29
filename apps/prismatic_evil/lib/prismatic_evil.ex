defmodule PrismaticEvil do
  @moduledoc """
  # Prismatic Evil - Dark Epistemic Research Framework

  Experimental/educational framework for studying the dark side of epistemic systems,
  cognitive warfare patterns, manipulation techniques, and deception protocols.

  ## Research Domains

  ### 1. Dark Epistemic (`PrismaticEvil.DarkEpistemic`)
  Study of how knowledge systems can be corrupted, subverted, or weaponized:
  - Truth distortion and reality manipulation
  - Epistemic closure and filter bubbles
  - Knowledge suppression and censorship patterns
  - False consensus manufacturing

  ### 2. Cognitive Warfare (`PrismaticEvil.CognitiveWarfare`)
  Analysis of attacks on human cognition and decision-making:
  - Cognitive bias exploitation
  - Attention hijacking
  - Decision paralysis induction
  - Cognitive overload attacks

  ### 3. Manipulation (`PrismaticEvil.Manipulation`)
  Systematic study of influence and control mechanisms:
  - Social proof manipulation
  - Authority exploitation
  - Reciprocity weaponization
  - Scarcity and urgency fabrication

  ### 4. Deception (`PrismaticEvil.Deception`)
  Patterns of systematic falsehood and misdirection:
  - Gaslighting protocols
  - Strategic ambiguity
  - Paltering (truth-based deception)
  - Omission strategies

  ### 5. Exploitation (`PrismaticEvil.Exploitation`)
  Analysis of vulnerability exploitation patterns:
  - Trust exploitation
  - Emotional vulnerability targeting
  - Information asymmetry abuse
  - Power differential exploitation

  ### 6. Countermeasures (`PrismaticEvil.Countermeasures`)
  Defense mechanisms and detection systems:
  - Dark pattern detection
  - Manipulation resistance training
  - Epistemic hygiene protocols
  - Cognitive defense systems

  ## Integration with Prismatic Ecosystem

  This module integrates deeply with:
  - `PrismaticBifurcation` - Decision tree analysis for manipulation paths
  - `PrismaticLogic` - Formal analysis of deceptive reasoning
  - `PrismaticEpistemic` - Knowledge corruption patterns
  - `PrismaticManipulation` - Influence technique taxonomy
  - `PrismaticDeduction` - Fallacious reasoning detection
  - `PrismaticBlackboard` - Shared state for multi-agent deception

  ## Ethical Framework

  This is a research tool designed for:
  - Understanding adversarial epistemic patterns
  - Developing detection and defense systems
  - Training AI safety researchers
  - Psychological research on manipulation resistance

  All research must comply with ethical guidelines in `docs/ethical_framework.md`.

  ## Example Usage

      # Analyze a potential manipulation pattern
      pattern = PrismaticEvil.analyze_pattern(discourse_sample)

      # Detect cognitive warfare techniques
      {:ok, techniques} = PrismaticEvil.CognitiveWarfare.detect(message_stream)

      # Generate countermeasure recommendations
      defenses = PrismaticEvil.Countermeasures.recommend(detected_patterns)

      # Research mode: full epistemic attack simulation
      simulation = PrismaticEvil.Research.simulate_attack(:epistemic_capture, target_profile)

  """

  alias PrismaticEvil.{
    DarkEpistemic,
    CognitiveWarfare,
    Manipulation,
    Deception,
    Exploitation,
    Countermeasures,
    Research
  }

  @type analysis_result :: %{
          domain: atom(),
          patterns: [pattern()],
          severity: severity_level(),
          confidence: float(),
          countermeasures: [countermeasure()]
        }

  @type pattern :: %{
          type: atom(),
          indicators: [indicator()],
          mechanism: String.t(),
          psychological_basis: String.t()
        }

  @type indicator :: %{
          signal: String.t(),
          weight: float(),
          context: map()
        }

  @type severity_level :: :benign | :concerning | :harmful | :severe | :critical

  @type countermeasure :: %{
          type: atom(),
          description: String.t(),
          effectiveness: float(),
          implementation: module()
        }

  @doc """
  Performs comprehensive analysis of content for dark epistemic patterns.

  Integrates with PrismaticEpistemic for knowledge structure analysis
  and PrismaticBifurcation for decision path mapping.

  ## Parameters
  - `content` - The content to analyze (text, discourse, message stream)
  - `opts` - Analysis options:
    - `:domains` - Specific domains to analyze (default: all)
    - `:depth` - Analysis depth (:surface, :standard, :deep)
    - `:context` - Additional context for analysis

  ## Returns
  Comprehensive analysis result with detected patterns and countermeasures.
  """
  @spec analyze(content :: term(), opts :: keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(content, opts \\ []) do
    domains = Keyword.get(opts, :domains, [:all])
    depth = Keyword.get(opts, :depth, :standard)
    context = Keyword.get(opts, :context, %{})

    with {:ok, preprocessed} <- preprocess_content(content, context),
         {:ok, domain_results} <- analyze_domains(preprocessed, domains, depth),
         {:ok, integrated} <- integrate_results(domain_results),
         {:ok, countermeasures} <- Countermeasures.recommend(integrated) do
      {:ok,
       %{
         content_hash: content_hash(content),
         timestamp: DateTime.utc_now(),
         analysis_depth: depth,
         domain_results: domain_results,
         integrated_patterns: integrated,
         severity: calculate_severity(integrated),
         confidence: calculate_confidence(domain_results),
         countermeasures: countermeasures,
         bifurcation_paths: extract_bifurcation_paths(integrated)
       }}
    end
  end

  @doc """
  Quick pattern detection without full analysis.
  Returns detected pattern types and confidence scores.
  """
  @spec detect_patterns(content :: term()) :: {:ok, [pattern()]} | {:error, term()}
  def detect_patterns(content) do
    with {:ok, preprocessed} <- preprocess_content(content, %{}) do
      patterns =
        [
          DarkEpistemic.quick_scan(preprocessed),
          CognitiveWarfare.quick_scan(preprocessed),
          Manipulation.quick_scan(preprocessed),
          Deception.quick_scan(preprocessed),
          Exploitation.quick_scan(preprocessed)
        ]
        |> Enum.flat_map(fn
          {:ok, ps} -> ps
          _ -> []
        end)
        |> Enum.sort_by(& &1.confidence, :desc)

      {:ok, patterns}
    end
  end

  @doc """
  Simulates an epistemic attack for research purposes.

  Uses PrismaticBifurcation to model decision paths and
  PrismaticLogic to construct valid-seeming but flawed arguments.

  ## Parameters
  - `attack_type` - Type of attack to simulate
  - `target_profile` - Psychological profile of target (anonymized research data)
  - `opts` - Simulation options

  ## Attack Types
  - `:epistemic_capture` - Systematic takeover of knowledge sources
  - `:consensus_manufacturing` - False consensus creation
  - `:cognitive_overload` - Decision paralysis through information flooding
  - `:trust_exploitation` - Abuse of established trust relationships
  - `:reality_distortion` - Systematic truth corruption
  """
  @spec simulate_attack(attack_type :: atom(), target_profile :: map(), opts :: keyword()) ::
          {:ok, Research.simulation_result()} | {:error, term()}
  def simulate_attack(attack_type, target_profile, opts \\ []) do
    Research.simulate_attack(attack_type, target_profile, opts)
  end

  @doc """
  Generates a defense strategy against detected patterns.

  Integrates with PrismaticEpistemic for knowledge integrity
  and PrismaticDeduction for logical fallacy detection.
  """
  @spec generate_defense(patterns :: [pattern()], context :: map()) ::
          {:ok, Countermeasures.defense_strategy()} | {:error, term()}
  def generate_defense(patterns, context \\ %{}) do
    Countermeasures.generate_strategy(patterns, context)
  end

  @doc """
  Analyzes discourse for manipulation techniques.

  Returns a detailed breakdown of influence attempts with
  psychological mechanisms and ethical implications.
  """
  @spec analyze_discourse(messages :: [map()], opts :: keyword()) ::
          {:ok, Manipulation.discourse_analysis()} | {:error, term()}
  def analyze_discourse(messages, opts \\ []) do
    Manipulation.analyze_discourse(messages, opts)
  end

  @doc """
  Detects gaslighting patterns in communication.

  Uses temporal analysis to identify systematic reality distortion
  and contradiction patterns.
  """
  @spec detect_gaslighting(communication_history :: [map()]) ::
          {:ok, Deception.gaslighting_analysis()} | {:error, term()}
  def detect_gaslighting(communication_history) do
    Deception.analyze_gaslighting(communication_history)
  end

  @doc """
  Calculates epistemic health score for a knowledge system.

  Integrates with PrismaticEpistemic to assess knowledge integrity,
  source diversity, and resistance to corruption.
  """
  @spec epistemic_health(knowledge_base :: term(), opts :: keyword()) ::
          {:ok, DarkEpistemic.health_assessment()} | {:error, term()}
  def epistemic_health(knowledge_base, opts \\ []) do
    DarkEpistemic.assess_health(knowledge_base, opts)
  end

  # Private Functions

  defp preprocess_content(content, context) when is_binary(content) do
    {:ok,
     %{
       raw: content,
       tokens: tokenize(content),
       context: context,
       metadata: extract_metadata(content)
     }}
  end

  defp preprocess_content(content, context) when is_list(content) do
    {:ok,
     %{
       raw: content,
       messages: content,
       context: context,
       metadata: extract_metadata(content)
     }}
  end

  defp preprocess_content(content, context) when is_map(content) do
    {:ok, Map.merge(content, %{context: context})}
  end

  defp preprocess_content(_content, _context) do
    {:error, :unsupported_content_type}
  end

  defp tokenize(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_metadata(content) when is_binary(content) do
    %{
      length: String.length(content),
      word_count: length(String.split(content)),
      type: :text
    }
  end

  defp extract_metadata(content) when is_list(content) do
    %{
      message_count: length(content),
      type: :message_stream
    }
  end

  defp extract_metadata(_), do: %{type: :unknown}

  defp analyze_domains(preprocessed, [:all], depth) do
    domains = [:dark_epistemic, :cognitive_warfare, :manipulation, :deception, :exploitation]
    analyze_domains(preprocessed, domains, depth)
  end

  defp analyze_domains(preprocessed, domains, depth) do
    results =
      domains
      |> Task.async_stream(
        fn domain ->
          {domain, analyze_domain(domain, preprocessed, depth)}
        end,
        timeout: 30_000
      )
      |> Enum.map(fn {:ok, result} -> result end)
      |> Map.new()

    {:ok, results}
  end

  defp analyze_domain(:dark_epistemic, preprocessed, depth) do
    DarkEpistemic.analyze(preprocessed, depth: depth)
  end

  defp analyze_domain(:cognitive_warfare, preprocessed, depth) do
    CognitiveWarfare.analyze(preprocessed, depth: depth)
  end

  defp analyze_domain(:manipulation, preprocessed, depth) do
    Manipulation.analyze(preprocessed, depth: depth)
  end

  defp analyze_domain(:deception, preprocessed, depth) do
    Deception.analyze(preprocessed, depth: depth)
  end

  defp analyze_domain(:exploitation, preprocessed, depth) do
    Exploitation.analyze(preprocessed, depth: depth)
  end

  defp integrate_results(domain_results) do
    patterns =
      domain_results
      |> Enum.flat_map(fn {_domain, {:ok, result}} -> result.patterns end)
      |> correlate_patterns()
      |> rank_by_severity()

    {:ok, patterns}
  end

  defp correlate_patterns(patterns) do
    # Find patterns that reinforce each other across domains
    patterns
    |> Enum.group_by(&pattern_category/1)
    |> Enum.flat_map(fn {_category, group} ->
      if length(group) > 1 do
        # Correlated patterns get boosted confidence
        Enum.map(group, fn p ->
          Map.update!(p, :confidence, &(&1 * 1.2))
        end)
      else
        group
      end
    end)
  end

  defp pattern_category(%{type: type}) do
    type
    |> Atom.to_string()
    |> String.split("_")
    |> List.first()
    |> String.to_atom()
  end

  defp rank_by_severity(patterns) do
    Enum.sort_by(patterns, &severity_score/1, :desc)
  end

  defp severity_score(%{severity: :critical}), do: 5
  defp severity_score(%{severity: :severe}), do: 4
  defp severity_score(%{severity: :harmful}), do: 3
  defp severity_score(%{severity: :concerning}), do: 2
  defp severity_score(%{severity: :benign}), do: 1
  defp severity_score(_), do: 0

  defp calculate_severity(patterns) do
    if Enum.empty?(patterns) do
      :benign
    else
      patterns
      |> Enum.map(& &1.severity)
      |> Enum.max_by(&severity_score/1)
    end
  end

  defp calculate_confidence(domain_results) do
    confidences =
      domain_results
      |> Enum.map(fn {_domain, {:ok, result}} -> result.confidence end)

    if Enum.empty?(confidences) do
      0.0
    else
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp extract_bifurcation_paths(patterns) do
    # Extract decision bifurcation points from patterns
    # Integration with PrismaticBifurcation
    patterns
    |> Enum.filter(&Map.has_key?(&1, :bifurcation_points))
    |> Enum.flat_map(& &1.bifurcation_points)
  end

  defp content_hash(content) when is_binary(content) do
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  defp content_hash(content) do
    content
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end
end
