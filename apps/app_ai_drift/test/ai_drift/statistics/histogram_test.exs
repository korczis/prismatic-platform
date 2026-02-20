defmodule AppAiDrift.Statistics.HistogramTest do
  @moduledoc """
  Tests for histogram utilities used by PSI and JS divergence.
  """
  use ExUnit.Case, async: true

  alias AppAiDrift.Statistics.Histogram

  describe "build/2" do
    test "builds histogram with correct number of bins" do
      values = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      hist = Histogram.build(values, 10)
      assert length(hist) == 10
    end

    test "all values are counted" do
      values = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      hist = Histogram.build(values, 10)
      total = Enum.reduce(hist, 0, fn {_, _, count}, acc -> acc + count end)
      assert total == 100
    end

    test "handles empty input" do
      assert Histogram.build([], 10) == []
    end

    test "handles single value" do
      hist = Histogram.build([5.0], 10)
      assert length(hist) == 1
      [{_, _, count}] = hist
      assert count == 1
    end
  end

  describe "build_aligned_quantile_bins/3" do
    test "identical distributions produce equal proportions" do
      values = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      {bp, cp} = Histogram.build_aligned_quantile_bins(values, values)

      Enum.zip(bp, cp)
      |> Enum.each(fn {b, c} ->
        assert_in_delta b, c, 0.01
      end)
    end

    test "shifted distribution produces different proportions" do
      baseline = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      current = Enum.to_list(50..150) |> Enum.map(&(&1 * 1.0))

      {bp, cp} = Histogram.build_aligned_quantile_bins(baseline, current)
      assert bp != cp
    end

    test "handles empty inputs" do
      assert Histogram.build_aligned_quantile_bins([], [1.0]) == {[], []}
      assert Histogram.build_aligned_quantile_bins([1.0], []) == {[], []}
    end
  end

  describe "align_histograms/3" do
    test "returns same-length proportion vectors" do
      s1 = Enum.to_list(1..50) |> Enum.map(&(&1 * 1.0))
      s2 = Enum.to_list(25..75) |> Enum.map(&(&1 * 1.0))

      {p1, p2} = Histogram.align_histograms(s1, s2)
      assert length(p1) == length(p2)
    end

    test "proportions sum to approximately 1" do
      s1 = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      s2 = Enum.to_list(50..150) |> Enum.map(&(&1 * 1.0))

      {p1, p2} = Histogram.align_histograms(s1, s2)
      assert_in_delta Enum.sum(p1), 1.0, 0.01
      assert_in_delta Enum.sum(p2), 1.0, 0.01
    end
  end

  describe "calculate_psi/2" do
    test "PSI is zero for identical proportions" do
      props = [0.2, 0.2, 0.2, 0.2, 0.2]
      assert_in_delta Histogram.calculate_psi(props, props), 0.0, 0.001
    end

    test "PSI increases with distribution shift" do
      baseline = [0.2, 0.2, 0.2, 0.2, 0.2]
      small_shift = [0.22, 0.18, 0.22, 0.18, 0.2]
      large_shift = [0.4, 0.05, 0.4, 0.05, 0.1]

      psi_small = Histogram.calculate_psi(baseline, small_shift)
      psi_large = Histogram.calculate_psi(baseline, large_shift)

      assert psi_small < psi_large
    end

    test "PSI is non-negative" do
      for _ <- 1..20 do
        b = Enum.map(1..5, fn _ -> :rand.uniform() end) |> normalize()
        c = Enum.map(1..5, fn _ -> :rand.uniform() end) |> normalize()
        assert Histogram.calculate_psi(b, c) >= 0.0
      end
    end
  end

  describe "calculate_js_divergence/2" do
    test "JSD is zero for identical proportions" do
      props = [0.25, 0.25, 0.25, 0.25]
      assert_in_delta Histogram.calculate_js_divergence(props, props), 0.0, 0.001
    end

    test "JSD is bounded by ln(2)" do
      for _ <- 1..20 do
        b = Enum.map(1..5, fn _ -> :rand.uniform() end) |> normalize()
        c = Enum.map(1..5, fn _ -> :rand.uniform() end) |> normalize()
        jsd = Histogram.calculate_js_divergence(b, c)
        assert jsd >= 0.0
        assert jsd <= :math.log(2) + 0.01
      end
    end

    test "JSD increases with distribution divergence" do
      baseline = [0.25, 0.25, 0.25, 0.25]
      small_diff = [0.3, 0.2, 0.3, 0.2]
      large_diff = [0.8, 0.05, 0.1, 0.05]

      jsd_small = Histogram.calculate_js_divergence(baseline, small_diff)
      jsd_large = Histogram.calculate_js_divergence(baseline, large_diff)

      assert jsd_small < jsd_large
    end
  end

  defp normalize(values) do
    total = Enum.sum(values)
    Enum.map(values, &(&1 / total))
  end
end
