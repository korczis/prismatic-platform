defmodule PrismaticDd.Decision.SourceReliability do
  @moduledoc """
  Source reliability and cross-source analysis layer for the Decision Engine runtime.

  Builds a source agreement graph and computes reliability metrics:

  - **source_reliability**: Per-source reliability score based on history and consistency
  - **cross_source_agreement**: Pairwise agreement matrix between sources
  - **missing_data_regions**: Topics/dimensions with no source coverage
  - **anomaly_flags**: Sources deviating significantly from consensus

  ## Source Reliability Formula

  `R(s) = w1*historical_accuracy(s) + w2*consistency(s) + w3*coverage(s) + w4*independence(s)`

  Where:
  - historical_accuracy: fraction of past claims validated (default 0.5 for unknown)
  - consistency: 1 - std_dev(s.claims) across topics (self-consistency)
  - coverage: count(s.topics) / total_topics
  - independence: 1 - max_correlation(s, other_sources)

  Weights: accuracy=0.35, consistency=0.25, coverage=0.20, independence=0.20

  ## Cross-Source Agreement

  For each source pair (s_i, s_j), compute Jaccard similarity on their claim sets
  for shared topics. Agreement = |claims_agree| / |claims_total| on shared topics.

  ## Anomaly Detection

  A source is flagged anomalous when its claim deviates from the weighted consensus
  by more than 2 standard deviations, where consensus = reliability-weighted mean
  of all source claims on the same topic.

  ## Missing Data Regions

  For a predefined set of critical dimensions (legal, financial, integrity, operational,
  relationships, reputation), identify which have zero source coverage.
  """

  require Logger

  @critical_dimensions ["legal", "financial", "integrity", "operational", "relationships", "reputation"]

  @weight_accuracy 0.35
  @weight_consistency 0.25
  @weight_coverage 0.20
  @weight_independence 0.20

  @anomaly_threshold 2.0

  @type reliability_assessment :: %{
          source_scores: %{String.t() => source_score()},
          cross_source_agreement: %{{String.t(), String.t()} => float()},
          missing_data_regions: [String.t()],
          anomaly_flags: [anomaly_flag()],
          consensus_claims: %{String.t() => consensus_claim()},
          overall_reliability: float()
        }

  @type source_score :: %{
          source_id: String.t(),
          reliability: float(),
          historical_accuracy: float(),
          consistency: float(),
          coverage: float(),
          independence: float(),
          claim_count: non_neg_integer()
        }

  @type anomaly_flag :: %{
          source_id: String.t(),
          topic: String.t(),
          claim_value: term(),
          consensus_value: term(),
          deviation: float(),
          severity: :low | :medium | :high
        }

  @type consensus_claim :: %{
          topic: String.t(),
          weighted_value: float(),
          std_dev: float(),
          source_count: non_neg_integer(),
          agreement_level: float()
        }

  @doc """
  Performs a full source reliability assessment on normalized inputs.

  Takes a list of normalized inputs (each containing `source_metadata` with
  `origin`, `origin_type`, and `reliability_hint` fields) and returns a
  comprehensive reliability assessment including per-source scores,
  cross-source agreement, anomaly flags, and missing data regions.

  ## Options

  - `:critical_dimensions` - Override the default critical dimensions list
  - `:anomaly_threshold` - Override the 2.0 standard deviation threshold

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "source_a", origin_type: "registry", reliability_hint: 0.8},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.7}]
      ...>   },
      ...>   %{
      ...>     source_metadata: %{origin: "source_b", origin_type: "manual", reliability_hint: 0.6},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.8}]
      ...>   }
      ...> ]
      iex> {:ok, assessment} = PrismaticDd.Decision.SourceReliability.assess(inputs)
      iex> is_map(assessment.source_scores)
      true

      iex> PrismaticDd.Decision.SourceReliability.assess([])
      {:error, :no_inputs}
  """
  @spec assess(list(map()), keyword()) :: {:ok, reliability_assessment()} | {:error, term()}
  def assess(inputs, opts \\ [])

  def assess([], _opts) do
    {:error, :no_inputs}
  end

  def assess(inputs, opts) when is_list(inputs) do
    critical_dims = Keyword.get(opts, :critical_dimensions, @critical_dimensions)
    threshold = Keyword.get(opts, :anomaly_threshold, @anomaly_threshold)

    grouped = group_by_source(inputs)
    claims_by_source = extract_claims(grouped)

    source_scores =
      grouped
      |> Map.keys()
      |> Map.new(fn source_id ->
        score = source_reliability(source_id, inputs)
        {source_id, score}
      end)

    agreement = cross_source_agreement(inputs)

    consensus = build_consensus(claims_by_source, source_scores)

    anomalies = detect_anomalies(inputs, consensus, threshold: threshold)

    missing = missing_regions(inputs, critical_dimensions: critical_dims)

    overall =
      if map_size(source_scores) == 0 do
        0.0
      else
        source_scores
        |> Map.values()
        |> Enum.map(& &1.reliability)
        |> then(fn reliabilities ->
          count = length(reliabilities)
          sum = Enum.sum(reliabilities)
          sum / count
        end)
      end

    assessment = %{
      source_scores: source_scores,
      cross_source_agreement: agreement,
      missing_data_regions: missing,
      anomaly_flags: anomalies,
      consensus_claims: consensus,
      overall_reliability: clamp(overall)
    }

    Logger.debug(
      "[SourceReliability] assessed #{map_size(source_scores)} sources, " <>
        "#{length(anomalies)} anomalies, #{length(missing)} missing regions"
    )

    {:ok, assessment}
  end

  @doc """
  Computes reliability score for a single source given all inputs.

  The reliability is computed as a weighted combination of four factors:
  historical accuracy, self-consistency, topic coverage, and source independence.

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "src_1", origin_type: "registry", reliability_hint: 0.9},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.7}]
      ...>   }
      ...> ]
      iex> score = PrismaticDd.Decision.SourceReliability.source_reliability("src_1", inputs)
      iex> score.source_id
      "src_1"
      iex> score.reliability >= 0.0 and score.reliability <= 1.0
      true
  """
  @spec source_reliability(String.t(), list(map())) :: source_score()
  def source_reliability(source_id, inputs) when is_binary(source_id) and is_list(inputs) do
    grouped = group_by_source(inputs)
    source_inputs = Map.get(grouped, source_id, [])
    all_topics = extract_all_topics(inputs)
    claims_by_source = extract_claims(grouped)
    source_claims = Map.get(claims_by_source, source_id, %{})

    historical_acc = compute_historical_accuracy(source_inputs)
    consistency = compute_consistency(source_claims)
    coverage = compute_coverage(source_claims, all_topics)
    independence = compute_independence(source_id, claims_by_source)

    reliability =
      @weight_accuracy * historical_acc +
        @weight_consistency * consistency +
        @weight_coverage * coverage +
        @weight_independence * independence

    %{
      source_id: source_id,
      reliability: clamp(reliability),
      historical_accuracy: clamp(historical_acc),
      consistency: clamp(consistency),
      coverage: clamp(coverage),
      independence: clamp(independence),
      claim_count: map_size(source_claims)
    }
  end

  @doc """
  Computes pairwise cross-source agreement for all source pairs.

  For each pair of sources that share at least one topic, computes
  the Jaccard-style agreement: the fraction of shared-topic claims
  where both sources agree on direction.

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "a", origin_type: "api", reliability_hint: 0.8},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.5}]
      ...>   },
      ...>   %{
      ...>     source_metadata: %{origin: "b", origin_type: "api", reliability_hint: 0.7},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.6}]
      ...>   }
      ...> ]
      iex> agreement = PrismaticDd.Decision.SourceReliability.cross_source_agreement(inputs)
      iex> Map.get(agreement, {"a", "b"})
      1.0
  """
  @spec cross_source_agreement(list(map())) :: %{{String.t(), String.t()} => float()}
  def cross_source_agreement(inputs) when is_list(inputs) do
    grouped = group_by_source(inputs)
    claims_by_source = extract_claims(grouped)
    source_ids = Map.keys(claims_by_source) |> Enum.sort()

    pairs = for s1 <- source_ids, s2 <- source_ids, s1 < s2, do: {s1, s2}

    Map.new(pairs, fn {s1, s2} ->
      claims_1 = Map.get(claims_by_source, s1, %{})
      claims_2 = Map.get(claims_by_source, s2, %{})

      shared_topics =
        MapSet.intersection(
          MapSet.new(Map.keys(claims_1)),
          MapSet.new(Map.keys(claims_2))
        )

      agreement = compute_agreement(shared_topics, claims_1, claims_2)
      {{s1, s2}, agreement}
    end)
  end

  @spec compute_agreement(MapSet.t(), map(), map()) :: float()
  defp compute_agreement(shared_topics, claims_1, claims_2) do
    case MapSet.size(shared_topics) do
      0 ->
        0.0

      n ->
        agreeing = Enum.count(shared_topics, &topics_agree?(&1, claims_1, claims_2))
        agreeing / n
    end
  end

  @spec topics_agree?(String.t(), map(), map()) :: boolean()
  defp topics_agree?(topic, claims_1, claims_2) do
    c1 = Map.get(claims_1, topic)
    c2 = Map.get(claims_2, topic)
    c1.direction == c2.direction
  end

  @doc """
  Detects anomalous source claims that deviate significantly from consensus.

  A claim is flagged as anomalous when its magnitude deviates from the
  reliability-weighted consensus by more than the threshold (default 2.0)
  standard deviations.

  ## Options

  - `:threshold` - Standard deviation multiplier for anomaly detection (default 2.0)

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "normal", origin_type: "api", reliability_hint: 0.8},
      ...>     evidence: [%{category: "financial", direction: "positive", magnitude: 0.5}]
      ...>   },
      ...>   %{
      ...>     source_metadata: %{origin: "outlier", origin_type: "manual", reliability_hint: 0.3},
      ...>     evidence: [%{category: "financial", direction: "negative", magnitude: 0.99}]
      ...>   }
      ...> ]
      iex> consensus = %{
      ...>   "financial" => %{
      ...>     topic: "financial",
      ...>     weighted_value: 0.5,
      ...>     std_dev: 0.1,
      ...>     source_count: 2,
      ...>     agreement_level: 0.5
      ...>   }
      ...> }
      iex> anomalies = PrismaticDd.Decision.SourceReliability.detect_anomalies(inputs, consensus)
      iex> not Enum.empty?(anomalies)
      true
  """
  @spec detect_anomalies(list(map()), %{String.t() => consensus_claim()}, keyword()) :: [anomaly_flag()]
  def detect_anomalies(inputs, consensus, opts \\ []) when is_list(inputs) and is_map(consensus) do
    threshold = Keyword.get(opts, :threshold, @anomaly_threshold)
    grouped = group_by_source(inputs)
    claims_by_source = extract_claims(grouped)

    Enum.flat_map(claims_by_source, fn {source_id, claims} ->
      anomalies_for_source(claims, consensus, source_id, threshold)
    end)
  end

  @spec anomalies_for_source(map(), %{String.t() => consensus_claim()}, String.t(), float()) ::
          [anomaly_flag()]
  defp anomalies_for_source(claims, consensus, source_id, threshold) do
    Enum.flat_map(claims, fn {topic, claim} ->
      case Map.get(consensus, topic) do
        nil -> []
        %{std_dev: std_dev, weighted_value: consensus_val} ->
          anomaly_record(claim, source_id, topic, consensus_val, std_dev, threshold)
      end
    end)
  end

  @spec anomaly_record(map(), String.t(), String.t(), float(), float(), float()) :: [map()]
  defp anomaly_record(claim, source_id, topic, consensus_val, std_dev, threshold) do
    signed_magnitude = signed_magnitude(claim)
    deviation = abs(signed_magnitude - consensus_val)
    effective_std = if std_dev < 0.001, do: 0.1, else: std_dev

    if deviation > threshold * effective_std do
      [
        %{
          source_id: source_id,
          topic: topic,
          claim_value: signed_magnitude,
          consensus_value: consensus_val,
          deviation: Float.round(deviation / effective_std, 3),
          severity: categorize_severity(deviation, effective_std)
        }
      ]
    else
      []
    end
  end

  @doc """
  Identifies critical dimensions with no source coverage.

  Checks the input evidence against a set of critical dimensions and
  returns those with zero coverage.

  ## Options

  - `:critical_dimensions` - Override the default dimensions list

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "s1", origin_type: "api", reliability_hint: 0.8},
      ...>     evidence: [%{category: "legal", direction: "positive", magnitude: 0.7}]
      ...>   }
      ...> ]
      iex> missing = PrismaticDd.Decision.SourceReliability.missing_regions(inputs)
      iex> "financial" in missing
      true
      iex> "legal" in missing
      false
  """
  @spec missing_regions(list(map()), keyword()) :: [String.t()]
  def missing_regions(inputs, opts \\ []) when is_list(inputs) do
    critical_dims = Keyword.get(opts, :critical_dimensions, @critical_dimensions)
    covered_topics = extract_all_topics(inputs)

    Enum.filter(critical_dims, fn dim ->
      not MapSet.member?(covered_topics, dim)
    end)
  end

  # --- Private Implementation ---

  @spec group_by_source(list(map())) :: %{String.t() => list(map())}
  defp group_by_source(inputs) do
    Enum.group_by(inputs, fn input ->
      get_in(input, [:source_metadata, :origin]) ||
        get_in(input, ["source_metadata", "origin"]) ||
        "unknown"
    end)
  end

  @spec extract_all_topics(list(map())) :: MapSet.t()
  defp extract_all_topics(inputs) do
    inputs
    |> Enum.flat_map(fn input -> extract_evidence(input) end)
    |> Enum.map(fn ev -> Map.get(ev, :category) || Map.get(ev, "category") || "unknown" end)
    |> MapSet.new()
  end

  @spec extract_evidence(map()) :: list(map())
  defp extract_evidence(input) do
    evidence = Map.get(input, :evidence) || Map.get(input, "evidence") || []

    if is_list(evidence), do: evidence, else: []
  end

  @spec extract_claims(%{String.t() => list(map())}) :: %{String.t() => %{String.t() => map()}}
  defp extract_claims(grouped) do
    Map.new(grouped, fn {source_id, inputs} ->
      claims =
        inputs
        |> Enum.flat_map(&extract_evidence/1)
        |> Enum.reduce(%{}, fn ev, acc ->
          topic = Map.get(ev, :category) || Map.get(ev, "category") || "unknown"
          direction = Map.get(ev, :direction) || Map.get(ev, "direction") || "neutral"
          magnitude = Map.get(ev, :magnitude) || Map.get(ev, "magnitude") || 0.5

          magnitude_f = ensure_float(magnitude)

          claim = %{direction: to_string(direction), magnitude: magnitude_f}

          Map.put(acc, topic, claim)
        end)

      {source_id, claims}
    end)
  end

  @spec compute_historical_accuracy(list(map())) :: float()
  defp compute_historical_accuracy(source_inputs) do
    hints =
      Enum.map(source_inputs, fn input ->
        get_in(input, [:source_metadata, :reliability_hint]) ||
          get_in(input, ["source_metadata", "reliability_hint"]) ||
          0.5
      end)

    if hints == [] do
      0.5
    else
      Enum.sum(hints) / length(hints)
    end
  end

  @spec compute_consistency(%{String.t() => map()}) :: float()
  defp compute_consistency(source_claims) when map_size(source_claims) < 2 do
    1.0
  end

  defp compute_consistency(source_claims) do
    magnitudes = Enum.map(source_claims, fn {_topic, claim} -> claim.magnitude end)
    std = std_dev(magnitudes)
    clamp(1.0 - std)
  end

  @spec compute_coverage(%{String.t() => map()}, MapSet.t()) :: float()
  defp compute_coverage(_source_claims, all_topics) when all_topics == %MapSet{} do
    0.0
  end

  defp compute_coverage(source_claims, all_topics) do
    total = MapSet.size(all_topics)

    if total == 0 do
      0.0
    else
      covered = map_size(source_claims)
      min(1.0, covered / total)
    end
  end

  @spec compute_independence(String.t(), %{String.t() => %{String.t() => map()}}) :: float()
  defp compute_independence(_source_id, claims_by_source) when map_size(claims_by_source) < 2 do
    1.0
  end

  defp compute_independence(source_id, claims_by_source) do
    source_claims = Map.get(claims_by_source, source_id, %{})
    other_sources = Map.delete(claims_by_source, source_id)

    if map_size(source_claims) == 0 or map_size(other_sources) == 0 do
      1.0
    else
      max_corr =
        other_sources
        |> Enum.map(fn {_other_id, other_claims} ->
          compute_correlation(source_claims, other_claims)
        end)
        |> Enum.max()

      clamp(1.0 - max_corr)
    end
  end

  @spec compute_correlation(%{String.t() => map()}, %{String.t() => map()}) :: float()
  defp compute_correlation(claims_a, claims_b) do
    shared =
      MapSet.intersection(
        MapSet.new(Map.keys(claims_a)),
        MapSet.new(Map.keys(claims_b))
      )

    if MapSet.size(shared) == 0 do
      0.0
    else
      diffs =
        Enum.map(shared, fn topic ->
          a = Map.get(claims_a, topic)
          b = Map.get(claims_b, topic)
          abs(a.magnitude - b.magnitude)
        end)

      avg_diff = Enum.sum(diffs) / length(diffs)
      clamp(1.0 - avg_diff)
    end
  end

  @spec build_consensus(
          %{String.t() => %{String.t() => map()}},
          %{String.t() => source_score()}
        ) :: %{String.t() => consensus_claim()}
  defp build_consensus(claims_by_source, source_scores) do
    all_topics =
      claims_by_source
      |> Enum.flat_map(fn {_src, claims} -> Map.keys(claims) end)
      |> Enum.uniq()

    Map.new(all_topics, fn topic ->
      source_values = collect_source_values(claims_by_source, source_scores, topic)
      {weighted_value, std, agreement} = compute_weighted_stats(source_values)

      consensus = %{
        topic: topic,
        weighted_value: Float.round(weighted_value, 4),
        std_dev: Float.round(std, 4),
        source_count: length(source_values),
        agreement_level: Float.round(agreement, 4)
      }

      {topic, consensus}
    end)
  end

  @spec collect_source_values(list({String.t(), map()}), map(), String.t()) ::
          [{float(), float()}]
  defp collect_source_values(claims_by_source, source_scores, topic) do
    Enum.flat_map(claims_by_source, fn {source_id, claims} ->
      case Map.get(claims, topic) do
        nil -> []
        claim -> [{signed_magnitude(claim), source_weight(source_scores, source_id)}]
      end
    end)
  end

  @spec source_weight(map(), String.t()) :: float()
  defp source_weight(source_scores, source_id) do
    case Map.get(source_scores, source_id) do
      %{reliability: r} -> r
      _ -> 0.5
    end
  end

  @spec compute_weighted_stats(list({float(), float()})) :: {float(), float(), float()}
  defp compute_weighted_stats([]) do
    {0.0, 0.0, 0.0}
  end

  defp compute_weighted_stats(source_values) do
    total_weight = source_values |> Enum.map(&elem(&1, 1)) |> Enum.sum()

    weighted_mean =
      if total_weight == 0.0 do
        0.0
      else
        source_values
        |> Enum.map(fn {val, w} -> val * w end)
        |> Enum.sum()
        |> Kernel./(total_weight)
      end

    values = Enum.map(source_values, &elem(&1, 0))
    std = std_dev(values)

    signs = Enum.map(values, fn v -> if v >= 0, do: :positive, else: :negative end)
    majority = signs |> Enum.frequencies() |> Map.values() |> Enum.max(fn -> 0 end)
    agreement = if signs == [], do: 0.0, else: majority / length(signs)

    {weighted_mean, std, agreement}
  end

  @spec signed_magnitude(map()) :: float()
  defp signed_magnitude(%{direction: direction, magnitude: magnitude}) do
    case direction do
      "positive" -> ensure_float(magnitude)
      "negative" -> -ensure_float(magnitude)
      _ -> 0.0
    end
  end

  @spec categorize_severity(float(), float()) :: :low | :medium | :high
  defp categorize_severity(deviation, std_dev) do
    ratio = deviation / max(std_dev, 0.001)

    cond do
      ratio > 4.0 -> :high
      ratio > 3.0 -> :medium
      true -> :low
    end
  end

  @spec std_dev(list(number())) :: float()
  defp std_dev([]), do: 0.0
  defp std_dev([_single]), do: 0.0

  defp std_dev(values) do
    n = length(values)
    mean = Enum.sum(values) / n

    variance =
      values
      |> Enum.map(fn v -> (v - mean) * (v - mean) end)
      |> Enum.sum()
      |> Kernel./(n)

    :math.sqrt(variance)
  end

  @spec clamp(float()) :: float()
  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: Float.round(value, 4)

  @spec ensure_float(term()) :: float()
  defp ensure_float(val) when is_float(val), do: val
  defp ensure_float(val) when is_integer(val), do: val / 1
  defp ensure_float(_val), do: 0.5
end
