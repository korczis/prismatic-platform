defmodule AppAiMetacognitive.ReasoningPatterns do
  @moduledoc """
  Reasoning pattern recognition and analysis for AI systems.

  Analyzes reasoning traces to identify dominant reasoning types,
  measure coherence and completeness, and detect structural issues
  such as circular reasoning and reasoning gaps.
  """

  @reasoning_types [:deductive, :inductive, :abductive, :analogical]

  @doc """
  Analyzes reasoning patterns present in a reasoning trace.

  Returns a comprehensive analysis including dominant reasoning type,
  pattern distribution, structural quality metrics, and identified issues.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.9, evidence: ["src1", "src2"]},
          %{id: "s2", type: :inference, confidence: 0.8, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{domain: :classification},
        metadata: %{}
      }
      {:ok, analysis} = AppAiMetacognitive.ReasoningPatterns.analyze(trace)

  """
  @spec analyze(map()) :: {:ok, map()}
  def analyze(%{steps: steps} = trace) when is_list(steps) do
    {:ok, classification} = classify(trace)
    {:ok, coherence_val} = coherence(trace)
    {:ok, completeness_val} = completeness(trace)
    {:ok, cycles} = detect_cycles(trace)
    {:ok, gaps} = detect_gaps(trace)

    {:ok,
     %{
       dominant_type: classification,
       coherence: coherence_val,
       completeness: completeness_val,
       cycles: cycles,
       gaps: gaps,
       step_count: length(steps),
       pattern_distribution: compute_pattern_distribution(steps),
       timestamp: DateTime.utc_now()
     }}
  end

  def analyze(_) do
    {:ok,
     %{
       dominant_type: :unknown,
       coherence: 0.0,
       completeness: 0.0,
       cycles: [],
       gaps: [],
       step_count: 0,
       pattern_distribution: %{},
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Classifies the dominant reasoning type of a trace.

  Determines whether the reasoning is primarily deductive,
  inductive, abductive, or analogical based on step types
  and dependency structures.

  ## Examples

      trace = %{steps: [%{id: "s1", type: :inference, confidence: 0.9, evidence: ["a"], depends_on: ["a"]}], context: %{}, metadata: %{}}
      {:ok, type} = AppAiMetacognitive.ReasoningPatterns.classify(trace)

  """
  @spec classify(map()) :: {:ok, atom()}
  def classify(%{steps: steps}) when is_list(steps) and steps != [] do
    types = Enum.map(steps, &Map.get(&1, :type, :unknown))
    counts = count_step_types(types)
    has_deps = Enum.any?(steps, fn s -> Map.get(s, :depends_on, []) != [] end)
    {:ok, classify_by_counts(counts, has_deps)}
  end

  def classify(_), do: {:ok, :unknown}

  defp count_step_types(types) do
    %{
      inference: Enum.count(types, &(&1 == :inference)),
      observation: Enum.count(types, &(&1 == :observation)),
      hypothesis: Enum.count(types, &(&1 == :hypothesis)),
      analogy: Enum.count(types, &(&1 == :analogy)),
      conclusion: Enum.count(types, &(&1 == :conclusion))
    }
  end

  defp classify_by_counts(%{analogy: n}, _has_deps) when n > 0, do: :analogical
  defp classify_by_counts(%{hypothesis: n}, _has_deps) when n > 0, do: :abductive
  defp classify_by_counts(%{inference: n}, true) when n > 0, do: :deductive

  defp classify_by_counts(%{observation: o, inference: i, conclusion: c}, _has_deps)
       when o > 0 and (i > 0 or c > 0),
       do: :inductive

  defp classify_by_counts(%{inference: n}, _has_deps) when n > 0, do: :deductive
  defp classify_by_counts(%{observation: n}, _has_deps) when n > 0, do: :inductive
  defp classify_by_counts(_counts, _has_deps), do: :unknown

  @doc """
  Measures reasoning coherence of a trace.

  Coherence is measured on a 0.0-1.0 scale based on confidence
  consistency, dependency satisfaction, and evidence chain integrity.

  ## Examples

      trace = %{steps: [%{id: "s1", confidence: 0.9, evidence: ["a"]}], context: %{}, metadata: %{}}
      {:ok, score} = AppAiMetacognitive.ReasoningPatterns.coherence(trace)

  """
  @spec coherence(map()) :: {:ok, float()}
  def coherence(%{steps: steps}) when is_list(steps) and steps != [] do
    # Confidence consistency (low variance = high coherence)
    confidences = Enum.map(steps, &Map.get(&1, :confidence, 0.5))
    avg = Enum.sum(confidences) / length(confidences)

    variance =
      Enum.reduce(confidences, 0.0, fn c, acc -> acc + (c - avg) * (c - avg) end) /
        length(confidences)

    consistency = max(1.0 - :math.sqrt(variance) * 2.0, 0.0)

    # Dependency satisfaction
    step_ids = MapSet.new(Enum.map(steps, &Map.get(&1, :id, "")))

    dep_satisfaction =
      if length(steps) > 1 do
        total_deps =
          Enum.flat_map(steps, &Map.get(&1, :depends_on, []))

        if total_deps != [] do
          satisfied = Enum.count(total_deps, &MapSet.member?(step_ids, &1))
          satisfied / length(total_deps)
        else
          0.5
        end
      else
        1.0
      end

    # Evidence chain integrity
    evidence_coverage =
      if steps != [] do
        with_evidence = Enum.count(steps, fn s -> Map.get(s, :evidence, []) != [] end)
        with_evidence / length(steps)
      else
        0.0
      end

    score = consistency * 0.4 + dep_satisfaction * 0.35 + evidence_coverage * 0.25
    {:ok, Float.round(min(max(score, 0.0), 1.0), 4)}
  end

  def coherence(_), do: {:ok, 0.0}

  @doc """
  Measures reasoning completeness of a trace.

  Completeness indicates how thoroughly the reasoning covers the
  problem space, based on step diversity, evidence breadth, and
  conclusion presence.

  ## Examples

      trace = %{steps: [%{id: "s1", type: :observation, confidence: 0.9, evidence: ["a"]}], context: %{}, metadata: %{}}
      {:ok, score} = AppAiMetacognitive.ReasoningPatterns.completeness(trace)

  """
  @spec completeness(map()) :: {:ok, float()}
  def completeness(%{steps: steps}) when is_list(steps) and steps != [] do
    types = Enum.map(steps, &Map.get(&1, :type, :unknown))
    unique_types = Enum.uniq(types)

    # Type diversity (more diverse = more complete)
    type_diversity = min(length(unique_types) / 3.0, 1.0)

    # Evidence breadth
    all_evidence = Enum.flat_map(steps, &Map.get(&1, :evidence, []))
    unique_evidence = Enum.uniq(all_evidence)
    evidence_breadth = min(length(unique_evidence) / max(length(steps), 1), 1.0)

    # Has conclusion or final inference
    has_conclusion =
      Enum.any?(steps, fn s ->
        Map.get(s, :type) in [:conclusion, :inference]
      end)

    conclusion_score = if has_conclusion, do: 1.0, else: 0.3

    # Step count (more steps = potentially more complete, diminishing returns)
    step_score = min(length(steps) / 5.0, 1.0)

    score =
      type_diversity * 0.3 + evidence_breadth * 0.25 + conclusion_score * 0.25 + step_score * 0.2

    {:ok, Float.round(min(max(score, 0.0), 1.0), 4)}
  end

  def completeness(_), do: {:ok, 0.0}

  @doc """
  Detects circular reasoning in a trace.

  Identifies cycles in the dependency graph where a step
  depends (directly or transitively) on itself.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :inference, confidence: 0.8, evidence: ["s2"], depends_on: ["s2"]},
          %{id: "s2", type: :inference, confidence: 0.7, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{},
        metadata: %{}
      }
      {:ok, cycles} = AppAiMetacognitive.ReasoningPatterns.detect_cycles(trace)

  """
  @spec detect_cycles(map()) :: {:ok, [[String.t()]]}
  def detect_cycles(%{steps: steps}) when is_list(steps) do
    # Build adjacency list from dependencies
    graph =
      Map.new(steps, fn s ->
        {Map.get(s, :id, ""), Map.get(s, :depends_on, [])}
      end)

    # Find cycles using DFS
    all_ids = Map.keys(graph)

    cycles =
      Enum.reduce(all_ids, [], fn start_id, acc ->
        case find_cycle(graph, start_id, start_id, [start_id], MapSet.new([start_id])) do
          nil -> acc
          cycle -> [cycle | acc]
        end
      end)

    # Deduplicate cycles (normalize by sorting)
    unique_cycles =
      cycles
      |> Enum.map(&Enum.sort/1)
      |> Enum.uniq()

    {:ok, unique_cycles}
  end

  def detect_cycles(_), do: {:ok, []}

  @doc """
  Detects gaps in reasoning where expected steps are missing.

  Identifies steps that reference dependencies not present in the
  trace, and detects missing evidence chains.

  ## Examples

      trace = %{
        steps: [
          %{id: "s1", type: :inference, confidence: 0.8, evidence: ["missing_src"], depends_on: ["missing_step"]}
        ],
        context: %{},
        metadata: %{}
      }
      {:ok, gaps} = AppAiMetacognitive.ReasoningPatterns.detect_gaps(trace)

  """
  @spec detect_gaps(map()) :: {:ok, [map()]}
  def detect_gaps(%{steps: steps}) when is_list(steps) do
    step_ids = MapSet.new(Enum.map(steps, &Map.get(&1, :id, "")))

    gaps =
      Enum.flat_map(steps, fn step ->
        step_id = Map.get(step, :id, "")
        deps = Map.get(step, :depends_on, [])

        # Find missing dependencies
        missing_deps =
          Enum.reject(deps, &MapSet.member?(step_ids, &1))

        dep_gaps =
          Enum.map(missing_deps, fn dep ->
            %{
              type: :missing_dependency,
              step_id: step_id,
              missing: dep,
              description: "Step #{step_id} depends on #{dep} which is not in the trace"
            }
          end)

        # Find steps with no evidence
        evidence = Map.get(step, :evidence, [])

        evidence_gap =
          if Enum.empty?(evidence) and Map.get(step, :type) != :observation do
            [
              %{
                type: :missing_evidence,
                step_id: step_id,
                missing: nil,
                description: "Step #{step_id} has no supporting evidence"
              }
            ]
          else
            []
          end

        dep_gaps ++ evidence_gap
      end)

    {:ok, gaps}
  end

  def detect_gaps(_), do: {:ok, []}

  @doc """
  Returns the list of supported reasoning types.

  ## Examples

      types = AppAiMetacognitive.ReasoningPatterns.reasoning_types()
      :deductive in types
      #=> true

  """
  @spec reasoning_types() :: [atom()]
  def reasoning_types, do: @reasoning_types

  # Private helpers

  @spec find_cycle(map(), String.t(), String.t(), [String.t()], MapSet.t()) :: [String.t()] | nil
  defp find_cycle(graph, current, start, path, visited) do
    neighbors = Map.get(graph, current, [])

    Enum.find_value(neighbors, fn neighbor ->
      cond do
        neighbor == start and length(path) > 1 ->
          path

        MapSet.member?(visited, neighbor) ->
          nil

        true ->
          find_cycle(graph, neighbor, start, [neighbor | path], MapSet.put(visited, neighbor))
      end
    end)
  end

  @spec compute_pattern_distribution([map()]) :: map()
  defp compute_pattern_distribution(steps) do
    types = Enum.map(steps, &Map.get(&1, :type, :unknown))
    total = max(length(types), 1)

    types
    |> Enum.frequencies()
    |> Map.new(fn {type, count} ->
      {type, Float.round(count / total, 4)}
    end)
  end
end
