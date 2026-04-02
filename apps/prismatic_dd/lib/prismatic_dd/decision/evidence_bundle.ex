defmodule PrismaticDd.Decision.EvidenceBundle do
  @moduledoc """
  First-class evidence bundle with computed coverage, sparsity, and freshness metrics.

  An EvidenceBundle wraps a set of evidence items with provenance and
  completeness semantics. It answers: "How complete and fresh is our evidence
  for making this decision?"

  ## Metrics

  - **coverage_score** - What fraction of expected evidence categories are present (0.0-1.0)
  - **sparsity_score** - How thin the evidence is overall (0.0 = dense, 1.0 = extremely sparse)
  - **freshness_score** - How recent the evidence is (0.0 = stale, 1.0 = fresh)
  - **source_diversity** - How many distinct sources contribute (0.0-1.0)
  - **contradiction_density** - Fraction of evidence that conflicts (0.0-1.0)
  """

  @expected_categories ~w(legal financial integrity reputation technical relationships general)

  @type t :: %__MODULE__{
          domain: String.t(),
          subject: String.t(),
          evidence_items: [map()],
          item_count: non_neg_integer(),
          contradictions: [map()],
          coverage_score: float(),
          sparsity_score: float(),
          freshness_score: float(),
          source_diversity: float(),
          contradiction_density: float(),
          category_distribution: %{String.t() => non_neg_integer()},
          provenance_summary: %{String.t() => non_neg_integer()}
        }

  defstruct [
    :domain,
    :subject,
    evidence_items: [],
    item_count: 0,
    contradictions: [],
    coverage_score: 0.0,
    sparsity_score: 1.0,
    freshness_score: 0.0,
    source_diversity: 0.0,
    contradiction_density: 0.0,
    category_distribution: %{},
    provenance_summary: %{}
  ]

  @doc """
  Builds an EvidenceBundle from a list of evidence items.

  Computes all coverage, sparsity, freshness, and contradiction metrics.

  ## Examples

      iex> items = [%{category: "legal", direction: "positive", reliability: 0.8,
      ...>   source_type: "public_record", inserted_at: DateTime.utc_now()}]
      iex> bundle = EvidenceBundle.build("dd", "Acme Corp", items)
      iex> bundle.item_count
      1
      iex> bundle.coverage_score > 0.0
      true

  """
  @spec build(String.t(), String.t(), [map()]) :: t()
  def build(domain, subject, evidence_items) when is_list(evidence_items) do
    items = evidence_items
    count = length(items)
    categories = compute_category_distribution(items)
    contradictions = find_contradictions(items)
    provenance = compute_provenance(items)

    %__MODULE__{
      domain: domain,
      subject: subject,
      evidence_items: items,
      item_count: count,
      contradictions: contradictions,
      coverage_score: compute_coverage(categories),
      sparsity_score: compute_sparsity(count, categories),
      freshness_score: compute_freshness(items),
      source_diversity: compute_source_diversity(provenance, count),
      contradiction_density: compute_contradiction_density(contradictions, count),
      category_distribution: categories,
      provenance_summary: provenance
    }
  end

  @doc """
  Returns true if the bundle has sufficient evidence for a decision.

  Sufficient means: coverage >= 0.3, at least 3 items, sparsity < 0.8.
  """
  @spec sufficient?(t()) :: boolean()
  def sufficient?(%__MODULE__{} = bundle) do
    bundle.coverage_score >= 0.3 and
      bundle.item_count >= 3 and
      bundle.sparsity_score < 0.8
  end

  # -- Coverage: fraction of expected categories present --

  defp compute_coverage(category_distribution) do
    covered = Enum.count(@expected_categories, &Map.has_key?(category_distribution, &1))
    total = length(@expected_categories)
    if total == 0, do: 0.0, else: Float.round(covered / total, 4)
  end

  # -- Sparsity: inverse density measure --

  defp compute_sparsity(0, _categories), do: 1.0

  defp compute_sparsity(count, categories) do
    covered_count = map_size(categories)
    total_expected = length(@expected_categories)

    # Sparsity is high when few items spread across few categories
    item_factor = 1.0 - min(count / 20.0, 1.0)
    category_factor = 1.0 - covered_count / max(total_expected, 1)

    Float.round((item_factor * 0.6 + category_factor * 0.4), 4)
  end

  # -- Freshness: how recent the evidence is (decays over 90 days) --

  defp compute_freshness([]), do: 0.0

  defp compute_freshness(items) do
    now = DateTime.utc_now()

    freshness_scores =
      Enum.map(items, fn item ->
        timestamp = Map.get(item, :inserted_at) || Map.get(item, :collected_at)
        compute_item_freshness(timestamp, now)
      end)

    avg = Enum.sum(freshness_scores) / length(freshness_scores)
    Float.round(avg, 4)
  end

  defp compute_item_freshness(nil, _now), do: 0.5

  defp compute_item_freshness(%DateTime{} = timestamp, now) do
    age_seconds = DateTime.diff(now, timestamp, :second)
    age_days = age_seconds / 86_400.0
    :math.exp(-0.693 * age_days / 30.0)
  end

  defp compute_item_freshness(%NaiveDateTime{} = timestamp, now) do
    dt = DateTime.from_naive!(timestamp, "Etc/UTC")
    compute_item_freshness(dt, now)
  end

  defp compute_item_freshness(_other, _now), do: 0.5

  # -- Source diversity: distinct sources / total items --

  defp compute_provenance(items) do
    items
    |> Enum.map(&(Map.get(&1, :source_type) || "unknown"))
    |> Enum.frequencies()
  end

  defp compute_source_diversity(_provenance, 0), do: 0.0

  defp compute_source_diversity(provenance, count) do
    distinct = map_size(provenance)
    # Normalized: 1 source type = 0.0 diversity, many = approaches 1.0
    raw = if count <= 1, do: 0.0, else: (distinct - 1) / max(count - 1, 1)
    Float.round(min(raw * 2.0, 1.0), 4)
  end

  # -- Contradiction detection --

  defp find_contradictions(items) do
    items
    |> Enum.group_by(&Map.get(&1, :category))
    |> Enum.flat_map(fn {category, category_items} ->
      positives = Enum.filter(category_items, &(Map.get(&1, :direction) == "positive"))
      negatives = Enum.filter(category_items, &(Map.get(&1, :direction) == "negative"))

      if positives != [] and negatives != [] do
        [%{category: category, positive_count: length(positives), negative_count: length(negatives)}]
      else
        []
      end
    end)
  end

  defp compute_contradiction_density(_contradictions, 0), do: 0.0

  defp compute_contradiction_density(contradictions, count) do
    conflicting_items =
      Enum.reduce(contradictions, 0, fn c, acc ->
        acc + c.positive_count + c.negative_count
      end)

    Float.round(min(conflicting_items / max(count, 1), 1.0), 4)
  end

  defp compute_category_distribution(items) do
    items
    |> Enum.map(&(Map.get(&1, :category) || "general"))
    |> Enum.frequencies()
  end
end
