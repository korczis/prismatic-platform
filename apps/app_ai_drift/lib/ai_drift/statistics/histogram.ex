defmodule AppAiDrift.Statistics.Histogram do
  @moduledoc """
  Histogram utilities for Population Stability Index (PSI) and
  Jensen-Shannon divergence calculations.

  Provides equal-frequency and equal-width binning, normalization,
  and aligned histogram construction for comparing two distributions.
  """

  @default_num_bins 10
  @laplace_smoothing 1.0e-10

  @type bin :: {float(), float(), non_neg_integer()}

  @doc """
  Builds an equal-width histogram from a list of numeric values.

  Returns a list of `{bin_low, bin_high, count}` tuples.
  """
  @spec build(list(number()), pos_integer()) :: list(bin())
  def build(values, num_bins \\ @default_num_bins)
  def build([], _num_bins), do: []

  def build(values, num_bins) do
    sorted = Enum.sort(values)
    min_val = List.first(sorted)
    max_val = List.last(sorted)

    if min_val == max_val do
      [{min_val - 0.5, max_val + 0.5, length(values)}]
    else
      bin_width = (max_val - min_val) / num_bins

      Enum.map(0..(num_bins - 1), fn i ->
        low = min_val + i * bin_width
        high = if i == num_bins - 1, do: max_val + bin_width * 0.001, else: min_val + (i + 1) * bin_width

        count = Enum.count(sorted, fn v -> v >= low and v < high end)
        {low, high, count}
      end)
    end
  end

  @doc """
  Builds equal-frequency (quantile) bins from baseline values, then counts
  current values in those same bins. This is the standard approach for PSI.

  Returns `{baseline_proportions, current_proportions}` where each is a list of
  floats summing to 1.0 (with Laplace smoothing to avoid zeros).
  """
  @spec build_aligned_quantile_bins(list(number()), list(number()), pos_integer()) ::
          {list(float()), list(float())}
  def build_aligned_quantile_bins(baseline_values, current_values, num_bins \\ @default_num_bins)

  def build_aligned_quantile_bins([], _, _), do: {[], []}
  def build_aligned_quantile_bins(_, [], _), do: {[], []}

  def build_aligned_quantile_bins(baseline_sorted, current_sorted, num_bins) do
    n_baseline = length(baseline_sorted)

    # Compute quantile-based bin edges from baseline
    edges =
      1..(num_bins - 1)
      |> Enum.map(fn i ->
        idx = round(i * n_baseline / num_bins)
        idx = min(idx, n_baseline - 1)
        Enum.at(baseline_sorted, idx)
      end)
      |> Enum.uniq()

    # Add -inf and +inf boundaries
    all_edges = [:neg_inf | edges] ++ [:pos_inf]

    # Count values in each bin for both distributions
    baseline_counts = count_in_bins(baseline_sorted, all_edges)
    current_counts = count_in_bins(current_sorted, all_edges)

    # Normalize to proportions with Laplace smoothing
    baseline_props = normalize_counts(baseline_counts, n_baseline)
    current_props = normalize_counts(current_counts, length(current_sorted))

    {baseline_props, current_props}
  end

  @doc """
  Builds aligned equal-width histograms for two samples using the same bin edges.

  Returns `{sample1_proportions, sample2_proportions}` with Laplace smoothing.
  """
  @spec align_histograms(list(number()), list(number()), pos_integer()) ::
          {list(float()), list(float())}
  def align_histograms(sample1, sample2, num_bins \\ @default_num_bins)
  def align_histograms([], _, _), do: {[], []}
  def align_histograms(_, [], _), do: {[], []}

  def align_histograms(sample1, sample2, num_bins) do
    all_values = sample1 ++ sample2
    min_val = Enum.min(all_values)
    max_val = Enum.max(all_values)

    if min_val == max_val do
      {[1.0], [1.0]}
    else
      bin_width = (max_val - min_val) / num_bins

      edges =
        Enum.map(0..num_bins, fn i ->
          min_val + i * bin_width
        end)

      counts1 = count_in_width_bins(sample1, edges)
      counts2 = count_in_width_bins(sample2, edges)

      props1 = normalize_counts(counts1, length(sample1))
      props2 = normalize_counts(counts2, length(sample2))

      {props1, props2}
    end
  end

  @doc """
  Calculates Population Stability Index from two proportion vectors.

  PSI = sum((p_i - q_i) * ln(p_i / q_i))

  Requires pre-aligned proportion vectors (use `build_aligned_quantile_bins/3`).
  """
  @spec calculate_psi(list(float()), list(float())) :: float()
  def calculate_psi(baseline_props, current_props) do
    Enum.zip(baseline_props, current_props)
    |> Enum.reduce(0.0, fn {p, q}, acc ->
      acc + (p - q) * :math.log(p / q)
    end)
    |> abs()
  end

  @doc """
  Calculates Jensen-Shannon divergence from two proportion vectors.

  JSD(P||Q) = 0.5 * KL(P||M) + 0.5 * KL(Q||M) where M = 0.5*(P+Q)

  Returns value in [0, ln(2)] ≈ [0, 0.693].
  """
  @spec calculate_js_divergence(list(float()), list(float())) :: float()
  def calculate_js_divergence(baseline_props, current_props) do
    m = Enum.zip(baseline_props, current_props) |> Enum.map(fn {p, q} -> 0.5 * (p + q) end)

    kl_pm = kl_divergence(baseline_props, m)
    kl_qm = kl_divergence(current_props, m)

    0.5 * kl_pm + 0.5 * kl_qm
  end

  # Private

  defp kl_divergence(p_list, q_list) do
    Enum.zip(p_list, q_list)
    |> Enum.reduce(0.0, fn {p, q}, acc ->
      if p > @laplace_smoothing do
        acc + p * :math.log(p / q)
      else
        acc
      end
    end)
  end

  defp count_in_bins(sorted_values, edges) do
    edge_pairs = Enum.zip(edges, tl(edges))

    Enum.map(edge_pairs, fn {low, high} ->
      Enum.count(sorted_values, fn v ->
        (low == :neg_inf or v >= low) and (high == :pos_inf or v < high)
      end)
    end)
  end

  defp count_in_width_bins(values, edges) do
    edge_pairs = Enum.zip(edges, tl(edges))

    Enum.map(edge_pairs, fn {low, high} ->
      Enum.count(values, fn v -> v >= low and v < high end)
    end)
  end

  defp normalize_counts(counts, total) when total > 0 do
    Enum.map(counts, fn count ->
      max(count / total, @laplace_smoothing)
    end)
  end

  defp normalize_counts(counts, _total) do
    n = length(counts)

    if n > 0 do
      List.duplicate(1.0 / n, n)
    else
      []
    end
  end
end
