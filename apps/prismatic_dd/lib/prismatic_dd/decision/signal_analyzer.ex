defmodule PrismaticDd.Decision.SignalAnalyzer do
  @moduledoc """
  Signal vs Noise analysis layer for the Decision Engine runtime.

  Computes four explicit metrics for each set of normalized inputs:

  - **signal_strength** in [0,1]: Proportion of inputs carrying actionable information
  - **noise_contamination** in [0,1]: Proportion of inputs that are noise/redundant
  - **narrative_coherence** in [0,1]: Degree to which inputs tell a consistent story
  - **manipulation_probability** in [0,1]: Likelihood of deliberate information manipulation

  ## Mathematical Definitions

  ### Signal Strength
  `S = (sum of reliability_i * information_density_i * freshness_i) / N`

  Where information_density = unique_facts / total_tokens (capped at 1.0)

  ### Noise Contamination
  `NC = (duplicates + low_info + stale) / N`

  Where:
  - duplicates = count of inputs sharing content_hash with another
  - low_info = inputs with information_density < 0.1
  - stale = inputs with freshness < 0.2

  ### Narrative Coherence
  `C = 1 - (contradicted_entities / total_entities)`

  Where contradicted entities have both positive and negative sentiment
  indicators in the input set.

  ### Manipulation Probability
  `M = w1*uniformity + w2*timing_cluster + w3*source_concentration + w4*linguistic_markers`

  Where:
  - uniformity = 1 - entropy(sentiment_distribution) / log2(4)
  - timing_cluster = max(temporal_density) / mean(temporal_density) if > 3.0, else 0
  - source_concentration = max(source_count) / total if > 0.7
  - linguistic_markers = count(urgency + certainty markers) / total_tokens

  ## Design Principles

  - Deterministic: same inputs always produce same analysis
  - No LLM: pure algorithmic computation
  - All outputs bounded [0.0, 1.0]
  - Transparent: detail map exposes all intermediate calculations

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     id: "a", original_type: :text,
      ...>     normalized_text: "Company revenue grew significantly last quarter.",
      ...>     structured_data: %{}, content_hash: "hash1",
      ...>     source_metadata: %{
      ...>       origin: "report", origin_type: :text,
      ...>       timestamp: ~U[2026-01-01 00:00:00Z],
      ...>       reliability_hint: 0.6, freshness: 0.9,
      ...>       provenance_chain: ["report"]
      ...>     },
      ...>     temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>     normalization_trace: []
      ...>   }
      ...> ]
      iex> {:ok, analysis} = PrismaticDd.Decision.SignalAnalyzer.analyze(inputs)
      iex> analysis.signal_strength >= 0.0 and analysis.signal_strength <= 1.0
      true
  """

  alias PrismaticDd.Decision.InputNormalizer

  require Logger

  @type signal_analysis :: %{
          signal_strength: float(),
          noise_contamination: float(),
          narrative_coherence: float(),
          manipulation_probability: float(),
          detail: %{
            information_densities: [float()],
            contradiction_pairs: [{non_neg_integer(), non_neg_integer()}],
            timing_clusters: [DateTime.t()],
            linguistic_markers: [String.t()],
            duplicate_groups: [[String.t()]]
          }
        }

  # Manipulation probability component weights
  @w_uniformity 0.25
  @w_timing_cluster 0.25
  @w_source_concentration 0.30
  @w_linguistic_markers 0.20

  # Thresholds
  @low_info_threshold 0.1
  @stale_freshness_threshold 0.2
  @timing_cluster_threshold 3.0
  @source_concentration_threshold 0.7

  # Sentiment lexicons
  @positive_indicators ~w(
    growth revenue profit success increase improved positive strong
    compliant approved certified legitimate verified trusted
    expansion opportunity advantage beneficial favorable
  )

  @negative_indicators ~w(
    loss decline fraud risk failure decreased negative weak
    violation rejected suspicious illegal unverified untrusted
    contraction threat liability detrimental unfavorable default debt
  )

  # Manipulation linguistic markers (compiled at module level)
  @urgency_markers ~w(immediately urgent critical now deadline)
  @certainty_markers ~w(definitely absolutely guaranteed proven undeniable)
  @authority_markers ["experts say", "sources confirm", "officially", "according to authorities"]

  @doc """
  Performs full signal analysis on a list of normalized inputs.

  Returns all four metrics plus a detail map with intermediate calculations
  for transparency and debugging.

  ## Options

  - `:weights` - Override manipulation probability weights as a 4-element
    tuple `{uniformity, timing, source, linguistic}`. Defaults to
    `{0.25, 0.25, 0.30, 0.20}`.

  ## Examples

      iex> inputs = [
      ...>   %{
      ...>     id: "x", original_type: :structured,
      ...>     normalized_text: "revenue: 1000000",
      ...>     structured_data: %{"revenue" => 1_000_000},
      ...>     content_hash: "h1",
      ...>     source_metadata: %{
      ...>       origin: "db", origin_type: :structured,
      ...>       timestamp: ~U[2026-01-01 00:00:00Z],
      ...>       reliability_hint: 0.8, freshness: 0.95,
      ...>       provenance_chain: ["db"]
      ...>     },
      ...>     temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>     normalization_trace: []
      ...>   }
      ...> ]
      iex> {:ok, result} = PrismaticDd.Decision.SignalAnalyzer.analyze(inputs)
      iex> is_map(result.detail)
      true

  @spec analyze(list(InputNormalizer.normalized_input()), keyword()) :: {:ok, signal_analysis()} | {:error, term()}
  """
  @spec analyze(list(InputNormalizer.normalized_input()), keyword()) ::
          {:ok, signal_analysis()} | {:error, term()}
  def analyze(inputs, opts \\ []) when is_list(inputs) do
    if inputs == [] do
      {:error, :empty_inputs}
    else
      densities = Enum.map(inputs, &information_density/1)
      dup_groups = find_duplicate_groups(inputs)
      markers = find_linguistic_markers(inputs)
      {contradictions, _entity_sentiments} = find_contradictions(inputs)
      clusters = find_timing_clusters(inputs)

      weights = Keyword.get(opts, :weights, {@w_uniformity, @w_timing_cluster, @w_source_concentration, @w_linguistic_markers})

      result = %{
        signal_strength: signal_strength(inputs),
        noise_contamination: noise_contamination(inputs),
        narrative_coherence: narrative_coherence(inputs),
        manipulation_probability: manipulation_probability(inputs, weights),
        detail: %{
          information_densities: densities,
          contradiction_pairs: contradictions,
          timing_clusters: clusters,
          linguistic_markers: markers,
          duplicate_groups: dup_groups
        }
      }

      Logger.debug(
        "SignalAnalyzer: S=#{Float.round(result.signal_strength, 3)} " <>
          "NC=#{Float.round(result.noise_contamination, 3)} " <>
          "C=#{Float.round(result.narrative_coherence, 3)} " <>
          "M=#{Float.round(result.manipulation_probability, 3)}"
      )

      {:ok, result}
    end
  end

  @doc """
  Computes signal strength for a list of normalized inputs.

  Signal strength is the weighted average of each input's contribution,
  where contribution = reliability * information_density * freshness.

  Returns a float in [0.0, 1.0].

  ## Examples

      iex> input = %{
      ...>   id: "a", original_type: :text,
      ...>   normalized_text: "Important financial data about Company XYZ revenue growth.",
      ...>   structured_data: %{}, content_hash: "h1",
      ...>   source_metadata: %{
      ...>     origin: "report", origin_type: :text,
      ...>     timestamp: ~U[2026-01-01 00:00:00Z],
      ...>     reliability_hint: 0.8, freshness: 1.0,
      ...>     provenance_chain: ["report"]
      ...>   },
      ...>   temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>   normalization_trace: []
      ...> }
      iex> strength = PrismaticDd.Decision.SignalAnalyzer.signal_strength([input])
      iex> strength >= 0.0 and strength <= 1.0
      true

  @spec signal_strength(list(InputNormalizer.normalized_input())) :: float()
  """
  @spec signal_strength(list(InputNormalizer.normalized_input())) :: float()
  def signal_strength([]), do: 0.0

  def signal_strength(inputs) when is_list(inputs) do
    n = length(inputs)

    total =
      inputs
      |> Enum.map(fn input ->
        reliability = input.source_metadata.reliability_hint
        density = information_density(input)
        freshness = input.source_metadata.freshness

        reliability * density * freshness
      end)
      |> Enum.sum()

    clamp(total / n)
  end

  @doc """
  Computes noise contamination for a list of normalized inputs.

  Noise contamination is the fraction of inputs that are duplicates,
  low-information, or stale.

  Returns a float in [0.0, 1.0].

  ## Examples

      iex> fresh = %{
      ...>   id: "a", original_type: :text,
      ...>   normalized_text: "Detailed analysis of market conditions and revenue projections.",
      ...>   structured_data: %{}, content_hash: "h1",
      ...>   source_metadata: %{
      ...>     origin: "src", origin_type: :text,
      ...>     timestamp: ~U[2026-01-01 00:00:00Z],
      ...>     reliability_hint: 0.6, freshness: 0.9,
      ...>     provenance_chain: ["src"]
      ...>   },
      ...>   temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>   normalization_trace: []
      ...> }
      iex> noise = PrismaticDd.Decision.SignalAnalyzer.noise_contamination([fresh])
      iex> noise >= 0.0 and noise <= 1.0
      true

  @spec noise_contamination(list(InputNormalizer.normalized_input())) :: float()
  """
  @spec noise_contamination(list(InputNormalizer.normalized_input())) :: float()
  def noise_contamination([]), do: 0.0

  def noise_contamination(inputs) when is_list(inputs) do
    n = length(inputs)

    # Count duplicates (inputs sharing content_hash with at least one other)
    hash_counts =
      inputs
      |> Enum.group_by(& &1.content_hash)
      |> Enum.filter(fn {_hash, group} -> length(group) > 1 end)
      |> Enum.flat_map(fn {_hash, group} -> group end)
      |> length()

    # Count low-information inputs
    low_info =
      inputs
      |> Enum.count(fn input -> information_density(input) < @low_info_threshold end)

    # Count stale inputs
    stale =
      inputs
      |> Enum.count(fn input -> input.source_metadata.freshness < @stale_freshness_threshold end)

    # NC = (duplicates + low_info + stale) / N, clamped to [0, 1]
    raw = (hash_counts + low_info + stale) / n
    clamp(raw)
  end

  @doc """
  Computes narrative coherence for a list of normalized inputs.

  Coherence measures how consistently the inputs describe entities.
  A set where no entity has contradictory sentiment indicators scores 1.0.

  Returns a float in [0.0, 1.0].

  ## Examples

      iex> consistent = %{
      ...>   id: "a", original_type: :text,
      ...>   normalized_text: "Company ABC shows strong growth and profit increase.",
      ...>   structured_data: %{}, content_hash: "h1",
      ...>   source_metadata: %{
      ...>     origin: "src", origin_type: :text,
      ...>     timestamp: ~U[2026-01-01 00:00:00Z],
      ...>     reliability_hint: 0.6, freshness: 0.9,
      ...>     provenance_chain: ["src"]
      ...>   },
      ...>   temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>   normalization_trace: []
      ...> }
      iex> PrismaticDd.Decision.SignalAnalyzer.narrative_coherence([consistent])
      1.0

  @spec narrative_coherence(list(InputNormalizer.normalized_input())) :: float()
  """
  @spec narrative_coherence(list(InputNormalizer.normalized_input())) :: float()
  def narrative_coherence([]), do: 1.0

  def narrative_coherence(inputs) when is_list(inputs) do
    {_contradictions, entity_sentiments} = find_contradictions(inputs)

    total_entities = map_size(entity_sentiments)

    if total_entities == 0 do
      1.0
    else
      contradicted =
        entity_sentiments
        |> Enum.count(fn {_entity, %{positive: pos, negative: neg}} ->
          pos > 0 and neg > 0
        end)

      clamp(1.0 - contradicted / total_entities)
    end
  end

  @doc """
  Computes manipulation probability for a list of normalized inputs.

  Combines four signals: sentiment uniformity, temporal clustering,
  source concentration, and linguistic manipulation markers.

  Returns a float in [0.0, 1.0].

  ## Examples

      iex> normal = %{
      ...>   id: "a", original_type: :text,
      ...>   normalized_text: "A routine quarterly financial report for Company XYZ.",
      ...>   structured_data: %{}, content_hash: "h1",
      ...>   source_metadata: %{
      ...>     origin: "sec_filing", origin_type: :text,
      ...>     timestamp: ~U[2026-01-01 00:00:00Z],
      ...>     reliability_hint: 0.6, freshness: 0.9,
      ...>     provenance_chain: ["sec_filing"]
      ...>   },
      ...>   temporal_marker: ~U[2026-01-01 00:00:00Z],
      ...>   normalization_trace: []
      ...> }
      iex> prob = PrismaticDd.Decision.SignalAnalyzer.manipulation_probability([normal])
      iex> prob >= 0.0 and prob <= 1.0
      true

  @spec manipulation_probability(list(InputNormalizer.normalized_input())) :: float()
  """
  @spec manipulation_probability(list(InputNormalizer.normalized_input())) :: float()
  def manipulation_probability(inputs) when is_list(inputs) do
    manipulation_probability(inputs, {@w_uniformity, @w_timing_cluster, @w_source_concentration, @w_linguistic_markers})
  end

  @doc false
  @spec manipulation_probability(list(InputNormalizer.normalized_input()), tuple()) :: float()
  def manipulation_probability([], _weights), do: 0.0

  def manipulation_probability(inputs, {w1, w2, w3, w4}) when is_list(inputs) do
    uniformity = compute_uniformity(inputs)
    timing = compute_timing_cluster(inputs)
    concentration = compute_source_concentration(inputs)
    linguistic = compute_linguistic_marker_density(inputs)

    clamp(w1 * uniformity + w2 * timing + w3 * concentration + w4 * linguistic)
  end

  # --- Private: Information Density ---

  defp information_density(%{normalized_text: nil}), do: 0.0
  defp information_density(%{normalized_text: ""}), do: 0.0

  defp information_density(%{normalized_text: text}) when is_binary(text) do
    tokens = tokenize(text)
    total_tokens = length(tokens)

    if total_tokens == 0 do
      0.0
    else
      unique_facts = tokens |> Enum.uniq() |> length()
      clamp(unique_facts / total_tokens)
    end
  end

  # --- Private: Duplicate Detection ---

  defp find_duplicate_groups(inputs) do
    inputs
    |> Enum.group_by(& &1.content_hash)
    |> Enum.filter(fn {_hash, group} -> length(group) > 1 end)
    |> Enum.map(fn {_hash, group} -> Enum.map(group, & &1.id) end)
  end

  # --- Private: Contradiction Detection ---

  defp find_contradictions(inputs) do
    # 1. Extract entity mentions and their sentiment indicators per input
    entity_sentiments =
      inputs
      |> Enum.with_index()
      |> Enum.flat_map(fn {input, idx} ->
        text = input.normalized_text || ""
        entities = extract_entity_mentions(text)
        sentiments = classify_sentiment_indicators(text)

        Enum.map(entities, fn entity ->
          {entity, idx, sentiments}
        end)
      end)
      |> Enum.group_by(fn {entity, _idx, _sent} -> entity end)
      |> Map.new(fn {entity, entries} ->
        pos = Enum.count(entries, fn {_e, _i, s} -> s == :positive end)
        neg = Enum.count(entries, fn {_e, _i, s} -> s == :negative end)
        {entity, %{positive: pos, negative: neg}}
      end)

    # 2. Find contradiction pairs (input indices with opposing sentiment on same entity)
    contradiction_pairs =
      inputs
      |> Enum.with_index()
      |> then(fn indexed_inputs ->
        for {input_a, idx_a} <- indexed_inputs,
            {input_b, idx_b} <- indexed_inputs,
            idx_a < idx_b,
            has_contradiction?(input_a, input_b) do
          {idx_a, idx_b}
        end
      end)
      |> Enum.uniq()

    {contradiction_pairs, entity_sentiments}
  end

  defp has_contradiction?(input_a, input_b) do
    text_a = input_a.normalized_text || ""
    text_b = input_b.normalized_text || ""

    entities_a = extract_entity_mentions(text_a)
    entities_b = extract_entity_mentions(text_b)

    shared_entities = MapSet.intersection(MapSet.new(entities_a), MapSet.new(entities_b))

    if MapSet.size(shared_entities) == 0 do
      false
    else
      sent_a = classify_sentiment_indicators(text_a)
      sent_b = classify_sentiment_indicators(text_b)

      sent_a != :neutral and sent_b != :neutral and sent_a != sent_b
    end
  end

  defp extract_entity_mentions(text) do
    # Extract capitalized multi-word sequences as entity candidates
    ~r/\b([A-Z][a-z]+(?:\s+[A-Z][a-z]+)*)\b/
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.map(fn [entity] -> String.downcase(entity) end)
    |> Enum.uniq()
  end

  defp classify_sentiment_indicators(text) do
    lower = String.downcase(text)
    tokens = tokenize(lower)

    pos_count = Enum.count(tokens, fn t -> t in @positive_indicators end)
    neg_count = Enum.count(tokens, fn t -> t in @negative_indicators end)

    cond do
      pos_count > 0 and neg_count == 0 -> :positive
      neg_count > 0 and pos_count == 0 -> :negative
      pos_count > 0 and neg_count > 0 -> :mixed
      true -> :neutral
    end
  end

  # --- Private: Manipulation Components ---

  defp compute_uniformity(inputs) do
    sentiments =
      inputs
      |> Enum.map(fn input ->
        text = input.normalized_text || ""
        classify_sentiment_indicators(text)
      end)

    # Sentiment distribution across 4 categories
    categories = [:positive, :negative, :mixed, :neutral]
    n = length(sentiments)

    if n == 0 do
      0.0
    else
      distribution =
        Enum.map(categories, fn cat ->
          Enum.count(sentiments, &(&1 == cat)) / n
        end)

      entropy = shannon_entropy(distribution)
      max_entropy = :math.log2(length(categories))

      if max_entropy == 0.0 do
        1.0
      else
        clamp(1.0 - entropy / max_entropy)
      end
    end
  end

  defp shannon_entropy(distribution) do
    distribution
    |> Enum.filter(&(&1 > 0.0))
    |> Enum.map(fn p -> -p * :math.log2(p) end)
    |> Enum.sum()
  end

  defp compute_timing_cluster(inputs) when length(inputs) < 3, do: 0.0

  defp compute_timing_cluster(inputs) do
    timestamps =
      inputs
      |> Enum.map(fn input -> DateTime.to_unix(input.temporal_marker) end)
      |> Enum.sort()

    # Compute inter-arrival times
    intervals =
      timestamps
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> max(b - a, 1) end)

    if intervals == [] do
      0.0
    else
      # Temporal density: inverse of interval (arrivals per second)
      densities = Enum.map(intervals, fn interval -> 1.0 / interval end)
      max_density = Enum.max(densities)
      mean_density = Enum.sum(densities) / length(densities)

      if mean_density == 0.0 do
        0.0
      else
        ratio = max_density / mean_density

        if ratio > @timing_cluster_threshold do
          clamp((ratio - @timing_cluster_threshold) / (10.0 - @timing_cluster_threshold))
        else
          0.0
        end
      end
    end
  end

  defp compute_source_concentration(inputs) do
    n = length(inputs)

    if n == 0 do
      0.0
    else
      source_counts =
        inputs
        |> Enum.group_by(fn input -> input.source_metadata.origin end)
        |> Enum.map(fn {_origin, group} -> length(group) end)

      max_count = Enum.max(source_counts)
      concentration = max_count / n

      if concentration > @source_concentration_threshold do
        clamp((concentration - @source_concentration_threshold) / (1.0 - @source_concentration_threshold))
      else
        0.0
      end
    end
  end

  defp compute_linguistic_marker_density(inputs) do
    all_text =
      inputs
      |> Enum.map(fn input -> input.normalized_text || "" end)
      |> Enum.join(" ")

    lower_text = String.downcase(all_text)
    total_tokens = length(tokenize(all_text))

    if total_tokens == 0 do
      0.0
    else
      marker_count = count_linguistic_markers(lower_text)
      clamp(marker_count / total_tokens)
    end
  end

  defp count_linguistic_markers(lower_text) do
    urgency = Enum.count(@urgency_markers, fn m -> String.contains?(lower_text, m) end)
    certainty = Enum.count(@certainty_markers, fn m -> String.contains?(lower_text, m) end)
    authority = Enum.count(@authority_markers, fn m -> String.contains?(lower_text, m) end)

    urgency + certainty + authority
  end

  defp find_linguistic_markers(inputs) do
    all_text =
      inputs
      |> Enum.map(fn input -> input.normalized_text || "" end)
      |> Enum.join(" ")
      |> String.downcase()

    all_markers = @urgency_markers ++ @certainty_markers ++ @authority_markers

    Enum.filter(all_markers, fn marker -> String.contains?(all_text, marker) end)
  end

  defp find_timing_clusters(inputs) when length(inputs) < 3, do: []

  defp find_timing_clusters(inputs) do
    timestamps =
      inputs
      |> Enum.map(& &1.temporal_marker)
      |> Enum.sort({:asc, DateTime})

    unix_times = Enum.map(timestamps, &DateTime.to_unix/1)

    intervals =
      unix_times
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> max(b - a, 1) end)

    if intervals == [] do
      []
    else
      mean_interval = Enum.sum(intervals) / length(intervals)
      threshold = mean_interval / @timing_cluster_threshold

      # Return timestamps where the preceding interval is unusually short
      timestamps
      |> Enum.with_index()
      |> Enum.filter(fn {_ts, idx} ->
        idx > 0 and Enum.at(intervals, idx - 1, mean_interval) < threshold
      end)
      |> Enum.map(fn {ts, _idx} -> ts end)
    end
  end

  # --- Private: Utilities ---

  defp tokenize(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/[^a-z0-9]+/, trim: true)
  end

  defp clamp(value) when is_number(value) do
    value
    |> max(0.0)
    |> min(1.0)
    |> Float.round(6)
  end
end
