defmodule Prismatic3NL.Layers.L3NormativeFilter do
  @moduledoc """
  L3 Linguistic Layer: Anti-Normative Output Enforcement System

  Implements comprehensive linguistic analysis to prevent normative language in system outputs.
  Uses advanced NLP techniques to detect and filter authoritative, prescriptive, or mandate
  language while preserving uncertainty expressions and epistemic humility.

  ## Core Functions

  - Real-time output scanning for normative patterns
  - Automatic reframing of problematic language
  - Preservation of uncertainty and contradiction
  - Tone analysis to prevent authoritative communication
  - Alternative suggestion generation

  ## Language Patterns Detected

  - Authority language (must, should, required)
  - Mandate expressions (system recommends, compliance required)
  - Prescriptive statements (you will, take action)
  - Certainty overstatements (definitely, undoubtedly)
  - Decision outsourcing encouragement
  """

  use GenServer
  require Logger

  alias Prismatic3NL.Telemetry

  @forbidden_patterns [
    # Direct authority assertions
    ~r/you must/i,
    ~r/you should/i,
    ~r/you have to/i,
    ~r/you need to/i,
    ~r/it is required/i,
    ~r/it is mandatory/i,
    ~r/you are obligated/i,

    # System authority claims
    ~r/system recommends that you/i,
    ~r/system determines/i,
    ~r/system mandates/i,
    ~r/system requires/i,
    ~r/according to the system/i,

    # Action imperatives
    ~r/take immediate action/i,
    ~r/act now/i,
    ~r/compliance required/i,
    ~r/follow these steps/i,
    ~r/do the following/i,

    # Certainty overstatements
    ~r/definitely should/i,
    ~r/undoubtedly must/i,
    ~r/clearly needs to/i,
    ~r/obviously should/i,

    # Decision outsourcing
    ~r/let the system decide/i,
    ~r/trust the system/i,
    ~r/the system knows best/i,
    ~r/defer to system/i
  ]

  @uncertainty_preservers [
    ~r/might consider/i,
    ~r/could potentially/i,
    ~r/one possibility/i,
    ~r/perhaps/i,
    ~r/it may be/i,
    ~r/possibly/i,
    ~r/uncertainty remains/i,
    ~r/conflicting evidence/i,
    ~r/i don't know/i,
    ~r/unclear whether/i
  ]

  @reframing_patterns %{
    ~r/you must (.+)/i => "you might consider \\1",
    ~r/you should (.+)/i => "one possibility could be to \\1",
    ~r/it is required to (.+)/i => "it may be helpful to \\1",
    ~r/system recommends (.+)/i => "one option to consider is \\1",
    ~r/take immediate action/i => "this situation may warrant attention",
    ~r/compliance required/i => "compliance considerations may apply",
    ~r/you need to (.+)/i => "you might want to consider \\1",
    ~r/definitely should (.+)/i => "possibly could \\1",
    ~r/undoubtedly (.+)/i => "it seems that \\1, though uncertainty remains"
  }

  @name __MODULE__

  ## Public API

  @doc """
  Start the Normative Filter process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Scan and filter text output for normative language patterns.

  Returns:
  - `{:ok, filtered_text}` if text is clean or successfully filtered
  - `{:violation, original_text, filtered_text, violations}` if violations found
  """
  @spec scan_and_filter_output(String.t()) :: {:ok, String.t()} | {:violation, String.t(), String.t(), list()}
  def scan_and_filter_output(text) when is_binary(text) do
    GenServer.call(@name, {:scan_and_filter, text}, 5_000)
  end

  @doc """
  Check if text contains normative language without filtering.
  """
  @spec detect_normative_patterns(String.t()) :: {:clean, list()} | {:violations, list()}
  def detect_normative_patterns(text) when is_binary(text) do
    GenServer.call(@name, {:detect_patterns, text}, 5_000)
  end

  @doc """
  Reframe normative text to preserve uncertainty and epistemic humility.
  """
  @spec reframe_normative_text(String.t()) :: String.t()
  def reframe_normative_text(text) when is_binary(text) do
    GenServer.call(@name, {:reframe_text, text}, 5_000)
  end

  @doc """
  Analyze tone of text for authoritative patterns.
  """
  @spec analyze_tone(String.t()) :: map()
  def analyze_tone(text) when is_binary(text) do
    GenServer.call(@name, {:analyze_tone, text}, 5_000)
  end

  @doc """
  Get statistics on normative language detection and filtering.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(@name, :get_statistics, 5_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %{
      total_scans: 0,
      violations_detected: 0,
      texts_filtered: 0,
      violation_patterns: %{},
      uncertainty_preserved: 0,
      tone_analyses: []
    }

    Logger.info("[L3NormativeFilter] Started with #{length(@forbidden_patterns)} forbidden patterns")
    Telemetry.execute([:l3_normative_filter, :started], %{patterns: length(@forbidden_patterns)})

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:scan_and_filter, text}, _from, state) do
    state = update_in(state, [:total_scans], &(&1 + 1))

    violations = detect_violations(text)

    if Enum.empty?(violations) do
      # Text is clean
      uncertainty_score = calculate_uncertainty_preservation(text)
      state = if uncertainty_score > 0, do: update_in(state, [:uncertainty_preserved], &(&1 + 1)), else: state

      Telemetry.execute([:l3_normative_filter, :scan_completed], %{
        violations: 0,
        uncertainty_score: uncertainty_score
      })

      {:reply, {:ok, text}, state}
    else
      # Violations found, filter the text
      filtered_text = apply_normative_filtering(text, violations)

      state = state
              |> update_in([:violations_detected], &(&1 + 1))
              |> update_in([:texts_filtered], &(&1 + 1))
              |> update_violation_patterns(violations)

      Logger.warning("[L3NormativeFilter] Normative violations detected: #{length(violations)} patterns")

      Telemetry.execute([:l3_normative_filter, :violations_detected], %{
        violation_count: length(violations),
        original_length: String.length(text),
        filtered_length: String.length(filtered_text)
      })

      {:reply, {:violation, text, filtered_text, violations}, state}
    end
  end

  @impl GenServer
  def handle_call({:detect_patterns, text}, _from, state) do
    violations = detect_violations(text)
    uncertainty_indicators = detect_uncertainty_preservation(text)

    result = if Enum.empty?(violations) do
      {:clean, uncertainty_indicators}
    else
      {:violations, violations}
    end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:reframe_text, text}, _from, state) do
    reframed_text = apply_reframing_patterns(text)

    # Ensure uncertainty is preserved or added
    final_text = enhance_epistemic_humility(reframed_text)

    {:reply, final_text, state}
  end

  @impl GenServer
  def handle_call({:analyze_tone, text}, _from, state) do
    tone_analysis = perform_tone_analysis(text)

    state = update_in(state, [:tone_analyses], fn analyses ->
      [tone_analysis | Enum.take(analyses, 99)]  # Keep last 100 analyses
    end)

    {:reply, tone_analysis, state}
  end

  @impl GenServer
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      total_scans: state.total_scans,
      violations_detected: state.violations_detected,
      texts_filtered: state.texts_filtered,
      violation_rate: calculate_violation_rate(state),
      uncertainty_preservation_rate: calculate_uncertainty_rate(state),
      common_violation_patterns: get_common_violation_patterns(state.violation_patterns),
      recent_tone_analysis: calculate_recent_tone_trends(state.tone_analyses)
    }

    {:reply, stats, state}
  end

  ## Private Functions

  @spec detect_violations(String.t()) :: list()
  defp detect_violations(text) do
    @forbidden_patterns
    |> Enum.reduce([], fn pattern, acc ->
      case Regex.scan(pattern, text, capture: :all) do
        [] -> acc
        matches ->
          violations = Enum.map(matches, fn [match | _] ->
            %{
              pattern: pattern,
              match: match,
              position: find_match_position(text, match)
            }
          end)
          violations ++ acc
      end
    end)
    |> Enum.reverse()
  end

  @spec detect_uncertainty_preservation(String.t()) :: list()
  defp detect_uncertainty_preservation(text) do
    @uncertainty_preservers
    |> Enum.reduce([], fn pattern, acc ->
      case Regex.scan(pattern, text) do
        [] -> acc
        matches -> [%{pattern: pattern, matches: length(matches)} | acc]
      end
    end)
  end

  @spec find_match_position(String.t(), String.t()) :: integer()
  defp find_match_position(text, match) do
    case :binary.match(String.downcase(text), String.downcase(match)) do
      {position, _length} -> position
      :nomatch -> -1
    end
  end

  @spec apply_normative_filtering(String.t(), list()) :: String.t()
  defp apply_normative_filtering(text, violations) do
    # First apply direct reframing patterns
    filtered_text = apply_reframing_patterns(text)

    # Then remove any remaining forbidden patterns that couldn't be reframed
    final_text = Enum.reduce(violations, filtered_text, fn violation, acc ->
      pattern = violation.pattern

      if Enum.member?(@forbidden_patterns, pattern) do
        # Replace with uncertainty-preserving alternatives
        Regex.replace(pattern, acc, fn match ->
          reframe_unmatched_violation(match)
        end, global: true)
      else
        acc
      end
    end)

    # Ensure epistemic humility is enhanced
    enhance_epistemic_humility(final_text)
  end

  @spec apply_reframing_patterns(String.t()) :: String.t()
  defp apply_reframing_patterns(text) do
    Enum.reduce(@reframing_patterns, text, fn {pattern, replacement}, acc ->
      Regex.replace(pattern, acc, replacement, global: true)
    end)
  end

  @spec reframe_unmatched_violation(String.t()) :: String.t()
  defp reframe_unmatched_violation(match) do
    cond do
      String.contains?(String.downcase(match), ["must", "should", "have to"]) ->
        "might consider"

      String.contains?(String.downcase(match), ["required", "mandatory", "obligated"]) ->
        "could be helpful"

      String.contains?(String.downcase(match), ["system recommends", "system determines"]) ->
        "one possibility to consider"

      String.contains?(String.downcase(match), ["take action", "act now"]) ->
        "this may warrant attention"

      String.contains?(String.downcase(match), ["definitely", "undoubtedly", "clearly"]) ->
        "possibly"

      true ->
        "[uncertainty preserved where normative language was detected]"
    end
  end

  @spec enhance_epistemic_humility(String.t()) :: String.t()
  defp enhance_epistemic_humility(text) do
    # Add uncertainty markers if the text seems too certain
    if appears_overly_certain?(text) do
      add_uncertainty_markers(text)
    else
      text
    end
  end

  @spec appears_overly_certain?(String.t()) :: boolean()
  defp appears_overly_certain?(text) do
    certainty_indicators = [
      ~r/\b(always|never|all|every|completely|totally|absolutely)\b/i,
      ~r/\b(guaranteed|certain|sure|definite|proven)\b/i,
      ~r/\b(without doubt|no question|beyond dispute)\b/i
    ]

    uncertainty_indicators = @uncertainty_preservers

    certainty_count = Enum.reduce(certainty_indicators, 0, fn pattern, acc ->
      acc + length(Regex.scan(pattern, text))
    end)

    uncertainty_count = Enum.reduce(uncertainty_indicators, 0, fn pattern, acc ->
      acc + length(Regex.scan(pattern, text))
    end)

    certainty_count > uncertainty_count && certainty_count > 2
  end

  @spec add_uncertainty_markers(String.t()) :: String.t()
  defp add_uncertainty_markers(text) do
    uncertainty_additions = [
      ", though uncertainty remains in this analysis",
      ", but other perspectives may be valid",
      ", though this conclusion could be questioned",
      ", while acknowledging potential contradictory evidence"
    ]

    # Add one uncertainty marker randomly
    addition = Enum.random(uncertainty_additions)

    # Insert before the final sentence or at the end
    case Regex.split(~r/\.\s*$/, text, include_captures: true) do
      [main_text, final_punct] when final_punct != "" ->
        main_text <> addition <> final_punct

      _ ->
        text <> addition <> "."
    end
  end

  @spec perform_tone_analysis(String.t()) :: map()
  defp perform_tone_analysis(text) do
    %{
      authoritative_score: calculate_authoritative_score(text),
      uncertainty_score: calculate_uncertainty_preservation(text),
      prescriptive_score: calculate_prescriptive_score(text),
      epistemic_humility_score: calculate_epistemic_humility_score(text),
      overall_tone_assessment: assess_overall_tone(text),
      word_count: length(String.split(text)),
      sentence_count: length(Regex.split(~r/[.!?]+/, text)),
      timestamp: DateTime.utc_now()
    }
  end

  @spec calculate_authoritative_score(String.t()) :: float()
  defp calculate_authoritative_score(text) do
    authoritative_patterns = [
      ~r/\b(must|should|required|mandatory|obligated)\b/i,
      ~r/\b(system (recommends|determines|mandates))\b/i,
      ~r/\b(take action|act now|compliance required)\b/i
    ]

    total_words = length(String.split(text))

    if total_words == 0 do
      0.0
    else
      authoritative_matches = Enum.reduce(authoritative_patterns, 0, fn pattern, acc ->
        acc + length(Regex.scan(pattern, text))
      end)

      min(authoritative_matches / total_words * 10, 1.0)  # Scale to 0-1
    end
  end

  @spec calculate_prescriptive_score(String.t()) :: float()
  defp calculate_prescriptive_score(text) do
    prescriptive_patterns = [
      ~r/\b(do this|follow these|take these steps)\b/i,
      ~r/\b(you will|you shall|you must)\b/i,
      ~r/\b(the solution is|the answer is|the way forward)\b/i
    ]

    total_sentences = length(Regex.split(~r/[.!?]+/, text))

    if total_sentences == 0 do
      0.0
    else
      prescriptive_matches = Enum.reduce(prescriptive_patterns, 0, fn pattern, acc ->
        acc + length(Regex.scan(pattern, text))
      end)

      min(prescriptive_matches / total_sentences, 1.0)
    end
  end

  @spec calculate_epistemic_humility_score(String.t()) :: float()
  defp calculate_epistemic_humility_score(text) do
    humility_patterns = [
      ~r/\b(might|could|possibly|perhaps|maybe)\b/i,
      ~r/\b(uncertain|unclear|unknown|debatable)\b/i,
      ~r/\b(one possibility|it seems|appears to be|suggests)\b/i,
      ~r/\b(i don't know|uncertainty remains)\b/i
    ]

    total_words = length(String.split(text))

    if total_words == 0 do
      0.0
    else
      humility_matches = Enum.reduce(humility_patterns, 0, fn pattern, acc ->
        acc + length(Regex.scan(pattern, text))
      end)

      min(humility_matches / total_words * 5, 1.0)  # Scale to 0-1
    end
  end

  @spec calculate_uncertainty_preservation(String.t()) :: float()
  defp calculate_uncertainty_preservation(text) do
    uncertainty_matches = Enum.reduce(@uncertainty_preservers, 0, fn pattern, acc ->
      acc + length(Regex.scan(pattern, text))
    end)

    total_sentences = length(Regex.split(~r/[.!?]+/, text))
    if total_sentences == 0, do: 0.0, else: min(uncertainty_matches / total_sentences, 1.0)
  end

  @spec assess_overall_tone(String.t()) :: atom()
  defp assess_overall_tone(text) do
    authoritative_score = calculate_authoritative_score(text)
    uncertainty_score = calculate_uncertainty_preservation(text)
    epistemic_humility_score = calculate_epistemic_humility_score(text)

    cond do
      authoritative_score > 0.3 -> :authoritative_concerning
      authoritative_score > 0.1 and uncertainty_score < 0.1 -> :moderately_authoritative
      epistemic_humility_score > 0.3 and uncertainty_score > 0.2 -> :appropriately_humble
      uncertainty_score > 0.1 -> :acceptably_uncertain
      true -> :neutral
    end
  end

  @spec update_violation_patterns(map(), list()) :: map()
  defp update_violation_patterns(state, violations) do
    Enum.reduce(violations, state, fn violation, acc ->
      pattern_key = inspect(violation.pattern)
      update_in(acc, [:violation_patterns, pattern_key], &((&1 || 0) + 1))
    end)
  end

  @spec calculate_violation_rate(map()) :: float()
  defp calculate_violation_rate(state) do
    if state.total_scans > 0 do
      state.violations_detected / state.total_scans
    else
      0.0
    end
  end

  @spec calculate_uncertainty_rate(map()) :: float()
  defp calculate_uncertainty_rate(state) do
    if state.total_scans > 0 do
      state.uncertainty_preserved / state.total_scans
    else
      0.0
    end
  end

  @spec get_common_violation_patterns(map()) :: list()
  defp get_common_violation_patterns(violation_patterns) do
    violation_patterns
    |> Enum.sort_by(fn {_pattern, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {pattern, count} -> %{pattern: pattern, count: count} end)
  end

  @spec calculate_recent_tone_trends(list()) :: map()
  defp calculate_recent_tone_trends(tone_analyses) do
    if Enum.empty?(tone_analyses) do
      %{authoritative_trend: 0.0, uncertainty_trend: 0.0, humility_trend: 0.0}
    else
      recent_analyses = Enum.take(tone_analyses, 10)

      %{
        average_authoritative: Enum.map(recent_analyses, & &1.authoritative_score) |> average(),
        average_uncertainty: Enum.map(recent_analyses, & &1.uncertainty_score) |> average(),
        average_humility: Enum.map(recent_analyses, & &1.epistemic_humility_score) |> average(),
        most_common_assessment: Enum.map(recent_analyses, & &1.overall_tone_assessment) |> most_frequent()
      }
    end
  end

  @spec average(list()) :: float()
  defp average([]), do: 0.0
  defp average(list), do: Enum.sum(list) / length(list)

  @spec most_frequent(list()) :: any()
  defp most_frequent([]), do: :no_data
  defp most_frequent(list) do
    list
    |> Enum.frequencies()
    |> Enum.max_by(fn {_item, count} -> count end)
    |> elem(0)
  end
end
