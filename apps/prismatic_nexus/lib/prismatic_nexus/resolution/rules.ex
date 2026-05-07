defmodule PrismaticNexus.Resolution.Rules do
  @moduledoc """
  Configurable resolution rules for entity matching and merging.

  Resolution rules define how entities from different OSINT sources are
  matched, merged, and deduplicated. Rules are evaluated in priority order
  and support both exact and fuzzy matching strategies.

  ## Rule Types

  - **Identifier Match**: Exact match on typed identifiers (ICO, DUNS, etc.)
  - **Name Similarity**: Fuzzy name matching with configurable threshold
  - **Composite Match**: Multiple criteria combined with AND/OR logic
  - **Cross-Reference**: Match via shared relationships or references

  ## Rule Priority

  Rules are evaluated from highest to lowest priority. The first matching
  rule determines the resolution strategy. Priority range: 1 (highest) to 100 (lowest).

  ## Examples

      # Get rules for Czech companies
      rules = Rules.for_entity_type(:company)

      # Evaluate a match
      {:ok, score} = Rules.evaluate_match(entity_a, entity_b, rules)
  """

  @type match_strategy :: :exact | :fuzzy | :composite | :cross_reference
  @type merge_strategy :: :prefer_higher_confidence | :prefer_newer | :merge_all | :manual_review

  @type rule :: %{
          id: String.t(),
          name: String.t(),
          entity_type: atom() | :any,
          match_strategy: match_strategy(),
          merge_strategy: merge_strategy(),
          priority: pos_integer(),
          threshold: float(),
          fields: [atom()],
          enabled: boolean(),
          metadata: map()
        }

  @type match_result :: %{
          matched: boolean(),
          score: float(),
          rule_id: String.t(),
          matched_fields: [atom()],
          confidence: float()
        }

  @default_rules [
    # P1: Exact identifier match (ICO for Czech companies)
    %{
      id: "rule_ico_exact",
      name: "Czech ICO Exact Match",
      entity_type: :company,
      match_strategy: :exact,
      merge_strategy: :prefer_higher_confidence,
      priority: 1,
      threshold: 1.0,
      fields: [:ico],
      enabled: true,
      metadata: %{category: :czech, description: "Match companies by Czech ICO number"}
    },
    # P2: Exact identifier match (DIC for Czech companies)
    %{
      id: "rule_dic_exact",
      name: "Czech DIC Exact Match",
      entity_type: :company,
      match_strategy: :exact,
      merge_strategy: :prefer_higher_confidence,
      priority: 2,
      threshold: 1.0,
      fields: [:dic],
      enabled: true,
      metadata: %{category: :czech, description: "Match companies by Czech DIC (VAT) number"}
    },
    # P3: Exact domain match
    %{
      id: "rule_domain_exact",
      name: "Domain Exact Match",
      entity_type: :domain,
      match_strategy: :exact,
      merge_strategy: :merge_all,
      priority: 3,
      threshold: 1.0,
      fields: [:domain],
      enabled: true,
      metadata: %{description: "Match domains by exact domain name"}
    },
    # P4: Exact email match
    %{
      id: "rule_email_exact",
      name: "Email Exact Match",
      entity_type: :email,
      match_strategy: :exact,
      merge_strategy: :merge_all,
      priority: 4,
      threshold: 1.0,
      fields: [:email],
      enabled: true,
      metadata: %{description: "Match email addresses exactly"}
    },
    # P5: Exact IP match
    %{
      id: "rule_ip_exact",
      name: "IP Address Exact Match",
      entity_type: :ip_address,
      match_strategy: :exact,
      merge_strategy: :merge_all,
      priority: 5,
      threshold: 1.0,
      fields: [:ip],
      enabled: true,
      metadata: %{description: "Match IP addresses exactly"}
    },
    # P10: Company name similarity
    %{
      id: "rule_company_name_fuzzy",
      name: "Company Name Fuzzy Match",
      entity_type: :company,
      match_strategy: :fuzzy,
      merge_strategy: :prefer_higher_confidence,
      priority: 10,
      threshold: 0.85,
      fields: [:normalized_name],
      enabled: true,
      metadata: %{description: "Fuzzy match companies by normalized name"}
    },
    # P11: Person name similarity
    %{
      id: "rule_person_name_fuzzy",
      name: "Person Name Fuzzy Match",
      entity_type: :person,
      match_strategy: :fuzzy,
      merge_strategy: :prefer_higher_confidence,
      priority: 11,
      threshold: 0.90,
      fields: [:normalized_name],
      enabled: true,
      metadata: %{description: "Fuzzy match persons by normalized name (higher threshold)"}
    },
    # P20: Composite match - name + country
    %{
      id: "rule_company_composite",
      name: "Company Name + Country Match",
      entity_type: :company,
      match_strategy: :composite,
      merge_strategy: :prefer_higher_confidence,
      priority: 20,
      threshold: 0.80,
      fields: [:normalized_name, :country],
      enabled: true,
      metadata: %{description: "Composite match on name similarity plus country"}
    },
    # P30: Cross-reference match
    %{
      id: "rule_cross_reference",
      name: "Cross-Reference Match",
      entity_type: :any,
      match_strategy: :cross_reference,
      merge_strategy: :manual_review,
      priority: 30,
      threshold: 0.75,
      fields: [:references],
      enabled: true,
      metadata: %{description: "Match entities via shared cross-references"}
    }
  ]

  # -- Public API --

  @doc """
  Returns all configured resolution rules, sorted by priority.
  """
  @spec all_rules() :: [rule()]
  def all_rules do
    @default_rules
    |> Enum.filter(& &1.enabled)
    |> Enum.sort_by(& &1.priority)
  end

  @doc """
  Returns rules applicable to a specific entity type.
  """
  @spec for_entity_type(atom()) :: [rule()]
  def for_entity_type(entity_type) when is_atom(entity_type) do
    all_rules()
    |> Enum.filter(fn rule ->
      rule.entity_type == entity_type or rule.entity_type == :any
    end)
  end

  @doc """
  Evaluates whether two entities match according to the given rules.

  Returns the best match result from all applicable rules.
  """
  @spec evaluate_match(map(), map(), [rule()]) :: {:ok, match_result()} | {:error, :no_match}
  def evaluate_match(entity_a, entity_b, rules) when is_list(rules) do
    results =
      rules
      |> Enum.filter(& &1.enabled)
      |> Enum.sort_by(& &1.priority)
      |> Enum.map(fn rule -> evaluate_single_rule(entity_a, entity_b, rule) end)
      |> Enum.filter(fn result -> result.matched end)

    case results do
      [best | _rest] -> {:ok, best}
      [] -> {:error, :no_match}
    end
  end

  @doc """
  Evaluates a single rule against two entities.
  """
  @spec evaluate_single_rule(map(), map(), rule()) :: match_result()
  def evaluate_single_rule(entity_a, entity_b, rule) do
    case rule.match_strategy do
      :exact -> evaluate_exact_match(entity_a, entity_b, rule)
      :fuzzy -> evaluate_fuzzy_match(entity_a, entity_b, rule)
      :composite -> evaluate_composite_match(entity_a, entity_b, rule)
      :cross_reference -> evaluate_cross_reference_match(entity_a, entity_b, rule)
    end
  end

  @doc """
  Returns the merge strategy for a matched rule.
  """
  @spec merge_strategy_for(String.t()) :: {:ok, merge_strategy()} | {:error, :rule_not_found}
  def merge_strategy_for(rule_id) when is_binary(rule_id) do
    case Enum.find(@default_rules, fn rule -> rule.id == rule_id end) do
      nil -> {:error, :rule_not_found}
      rule -> {:ok, rule.merge_strategy}
    end
  end

  @doc """
  Returns the count of all enabled rules.
  """
  @spec rule_count() :: non_neg_integer()
  def rule_count do
    length(all_rules())
  end

  # -- Private Functions --

  @spec evaluate_exact_match(map(), map(), rule()) :: match_result()
  defp evaluate_exact_match(entity_a, entity_b, rule) do
    matched_fields =
      Enum.filter(rule.fields, fn field ->
        val_a = get_identifier_or_attribute(entity_a, field)
        val_b = get_identifier_or_attribute(entity_b, field)

        val_a != nil and val_b != nil and normalize_for_comparison(val_a) == normalize_for_comparison(val_b)
      end)

    matched = matched_fields != []
    score = if matched, do: 1.0, else: 0.0

    %{
      matched: matched,
      score: score,
      rule_id: rule.id,
      matched_fields: matched_fields,
      confidence: score * rule.threshold
    }
  end

  @spec evaluate_fuzzy_match(map(), map(), rule()) :: match_result()
  defp evaluate_fuzzy_match(entity_a, entity_b, rule) do
    scores =
      Enum.map(rule.fields, fn field ->
        val_a = get_identifier_or_attribute(entity_a, field)
        val_b = get_identifier_or_attribute(entity_b, field)

        if val_a == nil or val_b == nil do
          0.0
        else
          string_similarity(to_string(val_a), to_string(val_b))
        end
      end)

    avg_score =
      case scores do
        [] -> 0.0
        scores -> Enum.sum(scores) / length(scores)
      end

    matched = avg_score >= rule.threshold
    matched_fields = if matched, do: rule.fields, else: []

    %{
      matched: matched,
      score: Float.round(avg_score, 4),
      rule_id: rule.id,
      matched_fields: matched_fields,
      confidence: Float.round(avg_score * rule.threshold, 4)
    }
  end

  @spec evaluate_composite_match(map(), map(), rule()) :: match_result()
  defp evaluate_composite_match(entity_a, entity_b, rule) do
    field_scores =
      Enum.map(rule.fields, fn field ->
        val_a = get_identifier_or_attribute(entity_a, field)
        val_b = get_identifier_or_attribute(entity_b, field)
        {field, score_field_pair(val_a, val_b)}
      end)

    scores = Enum.map(field_scores, fn {_field, score} -> score end)
    matched_fields = field_scores |> Enum.filter(fn {_f, s} -> s > 0.5 end) |> Enum.map(fn {f, _s} -> f end)

    # Weighted average: all fields must contribute
    avg_score =
      case scores do
        [] -> 0.0
        scores -> Enum.sum(scores) / length(scores)
      end

    matched = avg_score >= rule.threshold and length(matched_fields) == length(rule.fields)

    %{
      matched: matched,
      score: Float.round(avg_score, 4),
      rule_id: rule.id,
      matched_fields: matched_fields,
      confidence: Float.round(avg_score * rule.threshold, 4)
    }
  end

  @spec score_field_pair(term(), term()) :: float()
  defp score_field_pair(nil, _val_b), do: 0.0
  defp score_field_pair(_val_a, nil), do: 0.0

  defp score_field_pair(val_a, val_b) when is_binary(val_a) and is_binary(val_b) do
    string_similarity(val_a, val_b)
  end

  defp score_field_pair(val_a, val_b) do
    if normalize_for_comparison(val_a) == normalize_for_comparison(val_b), do: 1.0, else: 0.0
  end

  @spec evaluate_cross_reference_match(map(), map(), rule()) :: match_result()
  defp evaluate_cross_reference_match(entity_a, entity_b, rule) do
    refs_a = get_references(entity_a)
    refs_b = get_references(entity_b)

    common = MapSet.intersection(refs_a, refs_b)
    total = MapSet.union(refs_a, refs_b)

    score =
      if MapSet.size(total) == 0 do
        0.0
      else
        MapSet.size(common) / MapSet.size(total)
      end

    matched = score >= rule.threshold

    %{
      matched: matched,
      score: Float.round(score, 4),
      rule_id: rule.id,
      matched_fields: if(matched, do: [:references], else: []),
      confidence: Float.round(score * rule.threshold, 4)
    }
  end

  @spec get_identifier_or_attribute(map(), atom()) :: term()
  defp get_identifier_or_attribute(entity, field) do
    identifiers = Map.get(entity, :identifiers, %{})
    attributes = Map.get(entity, :attributes, %{})

    Map.get(entity, field) ||
      Map.get(identifiers, field) ||
      Map.get(identifiers, to_string(field)) ||
      Map.get(attributes, field) ||
      Map.get(attributes, to_string(field))
  end

  @spec get_references(map()) :: MapSet.t(String.t())
  defp get_references(entity) do
    refs = Map.get(entity, :references, [])
    meta_refs = get_in(entity, [:metadata, :references]) || []

    (List.wrap(refs) ++ List.wrap(meta_refs))
    |> Enum.map(&to_string/1)
    |> MapSet.new()
  end

  @spec normalize_for_comparison(term()) :: String.t()
  defp normalize_for_comparison(value) when is_binary(value) do
    value
    |> String.downcase()
    |> String.trim()
  end

  defp normalize_for_comparison(value), do: to_string(value)

  @doc """
  Computes string similarity using Jaro-Winkler distance.

  Returns a score between 0.0 (completely different) and 1.0 (identical).
  """
  @spec string_similarity(String.t(), String.t()) :: float()
  def string_similarity(str_a, str_b) when is_binary(str_a) and is_binary(str_b) do
    String.jaro_distance(str_a, str_b)
  end
end
