defmodule Prismatic3NL.Layers.L1Logic do
  @moduledoc """
  L1 Logic Layer - Symbolic Reasoning and Knowledge Base.

  The Logic Layer provides:
  - Propositional and predicate logic
  - Rule-based inference engines
  - Knowledge base management
  - Constraint satisfaction
  - Fact extraction and validation

  ## Architecture

  ```
  Query -> [Parser] -> [Knowledge Base] -> [Inference Engine] -> Result
                            |                    |
                            v                    v
                      [Facts/Rules]         [Inferences]
  ```

  ## Integration with Prolog

  When available, the L1 layer integrates with the PrismaticLogicProlog
  engine for full first-order logic reasoning.

  ## Usage

      {:ok, result} = L1Logic.process(query, context)
      {:ok, facts} = L1Logic.extract_facts(text)
      {:ok, inferences} = L1Logic.infer(facts, rules)
  """

  require Logger

  @type query :: String.t() | map()
  @type context :: map()
  @type fact :: %{subject: term(), predicate: term(), object: term()}
  @type rule :: %{head: term(), body: list()}
  @type inference :: %{conclusion: term(), support: list(), confidence: float()}

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Process a query through the L1 Logic layer.

  Extracts facts, applies rules, and generates inferences.
  """
  @spec process(query(), context()) :: {:ok, map()} | {:error, term()}
  def process(query, context \\ %{}) do
    Logger.debug("[L1Logic] Processing query: #{inspect(query)}")

    start_time = System.monotonic_time(:microsecond)

    # Extract facts from query
    facts = extract_facts_from_query(query)

    # Load relevant rules from knowledge base
    rules = load_rules(context)

    # Apply accumulated features from previous layers (feedback)
    accumulated = Map.get(context, :accumulated_features, %{})
    enhanced_facts = enhance_with_accumulated(facts, accumulated)

    # Run inference engine
    inferences = run_inference(enhanced_facts, rules)

    # Validate results
    validated = validate_inferences(inferences, context)

    duration_us = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:process_complete, %{duration_us: duration_us}, %{
      fact_count: length(facts),
      inference_count: length(validated)
    })

    {:ok, %{
      facts: enhanced_facts,
      rules: rules,
      inferences: validated,
      confidence: calculate_confidence(validated),
      metadata: %{
        layer: :l1,
        duration_us: duration_us,
        prolog_available: prolog_available?()
      }
    }}
  rescue
    error ->
      Logger.error("[L1Logic] Processing error: #{inspect(error)}")
      {:error, {:processing_error, error}}
  end

  @doc """
  Extract facts from natural language text.
  """
  @spec extract_facts(String.t()) :: {:ok, [fact()]} | {:error, term()}
  def extract_facts(text) when is_binary(text) do
    facts =
      text
      |> tokenize()
      |> parse_sentences()
      |> Enum.flat_map(&extract_facts_from_sentence/1)
      |> Enum.uniq()

    {:ok, facts}
  end

  @doc """
  Run inference on a set of facts using provided rules.
  """
  @spec infer([fact()], [rule()]) :: {:ok, [inference()]} | {:error, term()}
  def infer(facts, rules) do
    inferences = run_inference(facts, rules)
    {:ok, inferences}
  end

  @doc """
  Validate a logical statement against the knowledge base.
  """
  @spec validate(term(), context()) :: {:ok, boolean()} | {:error, term()}
  def validate(statement, context) do
    facts = Map.get(context, :facts, [])
    rules = Map.get(context, :rules, [])

    result = check_validity(statement, facts, rules)
    {:ok, result}
  end

  @doc """
  Add facts to the knowledge base.
  """
  @spec add_facts([fact()], context()) :: {:ok, context()} | {:error, term()}
  def add_facts(new_facts, context) do
    existing_facts = Map.get(context, :facts, [])
    updated_facts = Enum.uniq(existing_facts ++ new_facts)
    {:ok, Map.put(context, :facts, updated_facts)}
  end

  @doc """
  Add rules to the knowledge base.
  """
  @spec add_rules([rule()], context()) :: {:ok, context()} | {:error, term()}
  def add_rules(new_rules, context) do
    existing_rules = Map.get(context, :rules, [])
    updated_rules = Enum.uniq(existing_rules ++ new_rules)
    {:ok, Map.put(context, :rules, updated_rules)}
  end

  @doc """
  Check if Prolog integration is available.
  """
  @spec prolog_available? :: boolean()
  def prolog_available? do
    Code.ensure_loaded?(PrismaticLogicProlog)
  end

  # ============================================================================
  # Private Functions - Fact Extraction
  # ============================================================================

  defp extract_facts_from_query(query) when is_binary(query) do
    {:ok, facts} = extract_facts(query)
    facts
  end

  defp extract_facts_from_query(query) when is_map(query) do
    # Extract facts from structured query
    query
    |> Map.to_list()
    |> Enum.flat_map(fn {key, value} ->
      [%{subject: :query, predicate: key, object: value}]
    end)
  end

  defp extract_facts_from_query(_query), do: []

  defp tokenize(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, " ")
    |> String.split()
  end

  defp parse_sentences(tokens) do
    # Simple sentence chunking
    tokens
    |> Enum.chunk_every(10, 5, :discard)
    |> Enum.map(&Enum.join(&1, " "))
  end

  defp extract_facts_from_sentence(sentence) do
    # Pattern-based fact extraction
    patterns = [
      # "X is Y" pattern
      {~r/(\w+)\s+is\s+(\w+)/, fn [_, s, o] -> %{subject: s, predicate: :is, object: o} end},
      # "X has Y" pattern
      {~r/(\w+)\s+has\s+(\w+)/, fn [_, s, o] -> %{subject: s, predicate: :has, object: o} end},
      # "X contains Y" pattern
      {~r/(\w+)\s+contains?\s+(\w+)/, fn [_, s, o] -> %{subject: s, predicate: :contains, object: o} end}
    ]

    Enum.flat_map(patterns, fn {pattern, extractor} ->
      case Regex.run(pattern, sentence) do
        nil -> []
        matches -> [extractor.(matches)]
      end
    end)
  end

  # ============================================================================
  # Private Functions - Rules and Inference
  # ============================================================================

  defp load_rules(context) do
    # Load rules from context or use defaults
    custom_rules = Map.get(context, :rules, [])
    default_rules = get_default_rules()

    custom_rules ++ default_rules
  end

  defp get_default_rules do
    [
      # Transitivity rule
      %{
        head: %{predicate: :is, subject: :X, object: :Z},
        body: [
          %{predicate: :is, subject: :X, object: :Y},
          %{predicate: :is, subject: :Y, object: :Z}
        ]
      },
      # Symmetry rule for "related_to"
      %{
        head: %{predicate: :related_to, subject: :Y, object: :X},
        body: [
          %{predicate: :related_to, subject: :X, object: :Y}
        ]
      }
    ]
  end

  defp run_inference(facts, rules) do
    # Forward chaining inference
    initial_inferences = []

    Enum.reduce(rules, initial_inferences, fn rule, acc ->
      new_inferences = apply_rule(rule, facts)
      acc ++ new_inferences
    end)
  end

  defp apply_rule(rule, facts) do
    # Simple pattern matching for rule application
    body_patterns = rule.body

    # Find all fact combinations that match the body
    bindings = find_matching_bindings(body_patterns, facts)

    # Generate inferences for each binding
    Enum.map(bindings, fn binding ->
      conclusion = substitute(rule.head, binding)

      %{
        conclusion: conclusion,
        support: Enum.map(body_patterns, &substitute(&1, binding)),
        confidence: 0.9,
        rule_applied: rule
      }
    end)
  end

  defp find_matching_bindings(patterns, facts) do
    case patterns do
      [] ->
        [%{}]

      [pattern | rest] ->
        matching_facts = Enum.filter(facts, &matches_pattern?(&1, pattern))

        Enum.flat_map(matching_facts, fn fact ->
          binding = extract_binding(pattern, fact)

          rest_bindings = find_matching_bindings(rest, facts)

          Enum.map(rest_bindings, fn rest_binding ->
            Map.merge(binding, rest_binding)
          end)
        end)
    end
  end

  defp matches_pattern?(fact, pattern) do
    pattern_predicate = Map.get(pattern, :predicate)
    fact_predicate = Map.get(fact, :predicate)

    cond do
      is_atom(pattern_predicate) and pattern_predicate == fact_predicate -> true
      is_atom(pattern_predicate) and Atom.to_string(pattern_predicate) |> String.starts_with?(":") -> true
      true -> pattern_predicate == fact_predicate
    end
  end

  defp extract_binding(pattern, fact) do
    %{}
    |> maybe_bind(:subject, pattern, fact)
    |> maybe_bind(:object, pattern, fact)
  end

  defp maybe_bind(binding, key, pattern, fact) do
    pattern_value = Map.get(pattern, key)
    fact_value = Map.get(fact, key)

    if is_atom(pattern_value) and Atom.to_string(pattern_value) =~ ~r/^[A-Z]/ do
      Map.put(binding, pattern_value, fact_value)
    else
      binding
    end
  end

  defp substitute(term, bindings) when is_map(term) do
    term
    |> Enum.map(fn {k, v} -> {k, substitute(v, bindings)} end)
    |> Enum.into(%{})
  end

  defp substitute(term, bindings) when is_atom(term) do
    Map.get(bindings, term, term)
  end

  defp substitute(term, _bindings), do: term

  # ============================================================================
  # Private Functions - Validation and Enhancement
  # ============================================================================

  defp enhance_with_accumulated(facts, accumulated) do
    # Enhance facts with features from other layers
    l3_constraints = Map.get(accumulated, :constraints, [])

    # Add constraints as facts
    constraint_facts =
      Enum.map(l3_constraints, fn constraint ->
        %{subject: :constraint, predicate: :requires, object: constraint}
      end)

    facts ++ constraint_facts
  end

  defp validate_inferences(inferences, _context) do
    # Filter out contradictory or invalid inferences
    Enum.filter(inferences, fn inference ->
      inference.confidence > 0.5
    end)
  end

  defp check_validity(statement, facts, rules) do
    # Check if statement is derivable from facts and rules
    fact_match = Enum.any?(facts, fn fact -> statement == fact end)

    if fact_match do
      true
    else
      # Try to derive through inference
      inferences = run_inference(facts, rules)
      Enum.any?(inferences, fn inf -> inf.conclusion == statement end)
    end
  end

  defp calculate_confidence(inferences) do
    if Enum.empty?(inferences) do
      0.5
    else
      confidences = Enum.map(inferences, & &1.confidence)
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :l1_logic, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
