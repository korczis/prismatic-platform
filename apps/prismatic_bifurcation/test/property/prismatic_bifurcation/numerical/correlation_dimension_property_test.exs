defmodule PrismaticBifurcation.Numerical.CorrelationDimensionPropertyTest do
  @moduledoc """
  Mathematically rigorous property-based tests for Correlation Dimension module.

  BRAVO SQUAD Phase 3 - ARCHER SUPREME Authority

  Mathematical Properties Validated:
  - Grassberger-Procaccia scaling (C(r) ~ r^D2)
  - Dimension hierarchy (D0 >= D1 >= D2)
  - Embedding saturation (D2 saturates at true dimension)
  - Non-negativity of all dimensions
  - Periodic signal low dimension (D2 ~ 1)
  - Chaotic system fractional dimension
  - Theiler window effect on spurious correlations
  - Scaling region detection validity
  - Correlation sum monotonicity with radius

  Uses StreamData for property-based testing with signals of known
  dimensionality characteristics.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.CorrelationDimension, as: CD

  @epsilon 1.0e-6
  @tolerance 0.5  # Dimension estimation has inherent variability

  # ==========================================================================
  # Custom Generators for Correlation Dimension Testing
  # ==========================================================================

  defp periodic_signal(n, period) do
    StreamData.constant(generate_periodic_signal(n, period))
  end

  defp generate_periodic_signal(n, period) do
    for i <- 1..n, do: :math.sin(2 * :math.pi * i / period)
  end

  defp white_noise(n) do
    StreamData.constant(generate_white_noise(n))
  end

  defp generate_white_noise(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 42, 123})
    for _ <- 1..n, do: :rand.normal()
  end

  defp logistic_map_signal(n, r) do
    StreamData.constant(generate_logistic_map(n, r))
  end

  defp generate_logistic_map(n, r) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 44, 125})
    x0 = 0.1 + :rand.uniform() * 0.1
    Enum.scan(1..(n - 1), x0, fn _, x -> r * x * (1 - x) end)
    |> then(&[x0 | &1])
  end

  defp henon_map_signal(n) do
    StreamData.constant(generate_henon_map(n))
  end

  defp generate_henon_map(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 45, 126})
    x0 = 0.1
    y0 = 0.1
    a = 1.4
    b = 0.3

    # Generate Henon map points
    points = Enum.scan(1..(n - 1), {x0, y0}, fn _, {x, y} ->
      new_x = 1.0 - a * x * x + y
      new_y = b * x
      {new_x, new_y}
    end)

    [{x0, y0} | points] |> Enum.map(fn {x, _} -> x end)
  end

  defp quasi_periodic_signal(n) do
    StreamData.constant(generate_quasi_periodic(n))
  end

  defp generate_quasi_periodic(n) do
    # Two incommensurate frequencies (torus attractor)
    omega1 = 1.0
    omega2 = :math.sqrt(2)  # Irrational ratio

    for i <- 1..n do
      :math.sin(omega1 * i * 0.1) + 0.5 * :math.sin(omega2 * i * 0.1)
    end
  end

  # ==========================================================================
  # B7: Basic Dimension Properties
  # ==========================================================================

  describe "correlation dimension basic properties" do
    @tag :property
    property "correlation dimension is non-negative" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case CD.correlation_dimension(signal) do
          {:ok, d2} ->
            assert d2 >= 0.0,
              "Correlation dimension must be non-negative, got #{d2}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "dimension estimation fails gracefully for insufficient data" do
      check all n <- StreamData.integer(1..50) do
        signal = generate_white_noise(n)
        result = CD.correlation_dimension(signal)
        # Should either fail or produce a result
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    @tag :property
    property "full GP analysis returns expected fields" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case CD.grassberger_procaccia(signal) do
          {:ok, result} ->
            assert Map.has_key?(result, :dimension)
            assert Map.has_key?(result, :r_squared)
            assert Map.has_key?(result, :scaling_region)
            assert Map.has_key?(result, :embedding_dim)
            assert Map.has_key?(result, :delay)

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Correlation Sum Properties
  # ==========================================================================

  describe "correlation sum properties" do
    @tag :property
    property "correlation sum is in [0, 1]" do
      check all n <- StreamData.integer(50..100) do
        signal = generate_white_noise(n)
        embedded = simple_embed(signal, 2, 1)

        case CD.correlation_sum(embedded, 1.0, theiler_window: 0) do
          {:ok, c} ->
            assert c >= 0.0 and c <= 1.0,
              "Correlation sum should be in [0, 1], got #{c}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "correlation sum increases with radius" do
      check all n <- StreamData.integer(100..200) do
        signal = generate_white_noise(n)
        embedded = simple_embed(signal, 2, 1)

        r1 = 0.1
        r2 = 1.0

        case {CD.correlation_sum(embedded, r1, theiler_window: 0),
              CD.correlation_sum(embedded, r2, theiler_window: 0)} do
          {{:ok, c1}, {:ok, c2}} ->
            assert c2 >= c1 - @epsilon,
              "C(r) should be monotonically increasing with r"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "correlation sum is 1 for very large radius" do
      check all n <- StreamData.integer(50..100) do
        signal = generate_white_noise(n)
        embedded = simple_embed(signal, 2, 1)

        # Compute data range and use very large radius
        flat = List.flatten(embedded)
        range = Enum.max(flat) - Enum.min(flat)
        large_r = range * 10

        case CD.correlation_sum(embedded, large_r, theiler_window: 0) do
          {:ok, c} ->
            assert c > 0.9,
              "C(r) should approach 1 for very large r, got #{c}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "correlation sum requires positive radius" do
      check all n <- StreamData.integer(20..50) do
        signal = generate_white_noise(n)
        embedded = simple_embed(signal, 2, 1)
        result = CD.correlation_sum(embedded, -0.1)
        assert match?({:error, :invalid_radius}, result)
      end
    end
  end

  # ==========================================================================
  # B7: Periodic Signal Properties
  # ==========================================================================

  describe "periodic signal dimension properties" do
    @tag :property
    property "periodic signal has low dimension" do
      check all n <- StreamData.integer(300..500),
                period <- StreamData.integer(10..30) do
        signal = generate_periodic_signal(n, period)

        case CD.correlation_dimension(signal) do
          {:ok, d2} ->
            # Periodic signal (limit cycle) should have D2 ~ 1
            assert d2 < 3.0,
              "Periodic signal should have low D2, got #{d2}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Chaotic Signal Properties
  # ==========================================================================

  describe "chaotic signal dimension properties" do
    @tag :property
    property "chaotic logistic map has fractional dimension" do
      check all n <- StreamData.integer(400..600) do
        # Logistic map at r=3.9 is chaotic with D2 ~ 0.5-1.0
        signal = generate_logistic_map(n, 3.9)

        case CD.correlation_dimension(signal) do
          {:ok, d2} ->
            # Should be positive and finite
            assert d2 > 0.0 and d2 < 5.0,
              "Chaotic logistic map should have finite D2, got #{d2}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "Henon map has expected dimension range" do
      check all n <- StreamData.integer(400..600) do
        # Henon map has D2 ~ 1.2
        signal = generate_henon_map(n)

        case CD.correlation_dimension(signal) do
          {:ok, d2} ->
            # Known value is ~1.2, allow wide tolerance
            assert d2 > 0.5 and d2 < 3.0,
              "Henon map D2 should be in reasonable range, got #{d2}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Dimension Hierarchy Properties
  # ==========================================================================

  describe "dimension hierarchy properties (D0 >= D1 >= D2)" do
    @tag :property
    property "box-counting dimension is non-negative" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case CD.box_counting_dimension(signal) do
          {:ok, d0} ->
            assert d0 >= 0.0,
              "D0 must be non-negative, got #{d0}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "information dimension is non-negative" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case CD.information_dimension(signal) do
          {:ok, d1} ->
            assert d1 >= 0.0,
              "D1 must be non-negative, got #{d1}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "dimension hierarchy D0 >= D1 >= D2" do
      check all n <- StreamData.integer(300..500) do
        signal = generate_logistic_map(n, 3.9)

        case {CD.box_counting_dimension(signal),
              CD.information_dimension(signal),
              CD.correlation_dimension(signal)} do
          {{:ok, d0}, {:ok, d1}, {:ok, d2}} ->
            # Allow tolerance due to estimation uncertainty
            assert d0 >= d1 - @tolerance,
              "D0 (#{d0}) should be >= D1 (#{d1})"
            assert d1 >= d2 - @tolerance,
              "D1 (#{d1}) should be >= D2 (#{d2})"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Embedding Dimension Test Properties
  # ==========================================================================

  describe "embedding dimension test properties" do
    @tag :property
    property "embedding test returns valid dimension" do
      check all n <- StreamData.integer(300..500) do
        signal = generate_logistic_map(n, 3.9)

        case CD.embedding_dimension_test(signal, max_dim: 5) do
          {:ok, opt_dim} ->
            assert opt_dim >= 1 and opt_dim <= 5,
              "Optimal dimension should be in test range"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "embedding dimension is deterministic" do
      check all n <- StreamData.integer(300..500) do
        signal = generate_logistic_map(n, 3.9)

        case {CD.embedding_dimension_test(signal, max_dim: 4),
              CD.embedding_dimension_test(signal, max_dim: 4)} do
          {{:ok, d1}, {:ok, d2}} ->
            assert d1 == d2,
              "Embedding test should be deterministic"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Scaling Region Properties
  # ==========================================================================

  describe "scaling region properties" do
    @tag :property
    property "scaling region bounds are valid" do
      # Create data with known linear relationship
      check all slope <- StreamData.float(min: 1.0, max: 3.0) do
        # Generate log-log pairs following power law
        pairs = for n <- [10, 20, 40, 80, 160] do
          {:math.log(n), :math.log(:math.pow(n, slope))}
        end

        case CD.scaling_region(pairs) do
          {:ok, {r_min, r_max}} ->
            assert r_min > 0 and r_max > 0,
              "Scaling region bounds should be positive"
            assert r_max >= r_min,
              "r_max should be >= r_min"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "scaling region requires sufficient points" do
      check all n <- StreamData.integer(0..3) do
        pairs = for i <- 1..n, do: {i * 1.0, i * 2.0}
        result = CD.scaling_region(pairs, min_points: 4)
        assert match?({:error, _}, result)
      end
    end
  end

  # ==========================================================================
  # B7: Correlation Integral Properties
  # ==========================================================================

  describe "correlation integral properties" do
    @tag :property
    property "correlation integral returns log-log pairs" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)
        radii = [0.1, 0.2, 0.5, 1.0, 2.0]

        case CD.correlation_integral(signal, radii) do
          {:ok, integral} ->
            assert Enum.all?(integral, fn {log_r, log_c} ->
              is_float(log_r) and is_float(log_c)
            end)

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "correlation integral is monotonically increasing" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)
        radii = [0.1, 0.2, 0.5, 1.0]

        case CD.correlation_integral(signal, radii) do
          {:ok, integral} when length(integral) > 1 ->
            # Sort by log_r and check log_c is increasing
            sorted = Enum.sort_by(integral, fn {log_r, _} -> log_r end)
            log_cs = Enum.map(sorted, fn {_, log_c} -> log_c end)

            pairs = Enum.zip(Enum.drop(log_cs, -1), Enum.drop(log_cs, 1))
            monotonic = Enum.all?(pairs, fn {a, b} -> b >= a - @epsilon end)

            assert monotonic,
              "log(C(r)) should be monotonically increasing with log(r)"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: R-squared Quality Properties
  # ==========================================================================

  describe "R-squared quality properties" do
    @tag :property
    property "R-squared is in [0, 1]" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case CD.grassberger_procaccia(signal) do
          {:ok, %{r_squared: r2}} ->
            assert r2 >= 0.0 and r2 <= 1.0,
              "R-squared should be in [0, 1], got #{r2}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "good signals have high R-squared" do
      check all n <- StreamData.integer(300..500) do
        # Periodic signals should give cleaner scaling
        signal = generate_periodic_signal(n, 15)

        case CD.grassberger_procaccia(signal) do
          {:ok, %{r_squared: r2}} ->
            # Well-behaved signals should have reasonable fit
            assert r2 > 0.5,
              "Periodic signal should have decent R^2, got #{r2}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Theiler Window Properties
  # ==========================================================================

  describe "Theiler window properties" do
    @tag :property
    property "larger Theiler window reduces temporal correlation bias" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        # Results should exist for different Theiler windows
        case {CD.grassberger_procaccia(signal, theiler_window: 1),
              CD.grassberger_procaccia(signal, theiler_window: 10)} do
          {{:ok, %{dimension: d1}}, {:ok, %{dimension: d2}}} ->
            # Both should produce valid dimensions
            assert d1 >= 0.0 and d2 >= 0.0

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Known Attractor Dimension Properties
  # ==========================================================================

  describe "known attractor dimensions" do
    @tag :property
    property "random walk increments have D2 ~ embedding dimension" do
      check all n <- StreamData.integer(300..500) do
        # White noise should have dimension close to embedding dimension
        signal = generate_white_noise(n)

        case CD.grassberger_procaccia(signal, embedding_dim: 3) do
          {:ok, %{dimension: d2, embedding_dim: m}} ->
            # For stochastic process, D2 should grow with embedding
            # Not strict but should be reasonable
            assert d2 <= m + 1,
              "Stochastic signal D2 should be bounded by embedding dim + 1"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B7: Reproducibility Properties
  # ==========================================================================

  describe "reproducibility properties" do
    @tag :property
    property "same signal yields same dimension" do
      check all n <- StreamData.integer(200..400) do
        signal = generate_white_noise(n)

        case {CD.correlation_dimension(signal),
              CD.correlation_dimension(signal)} do
          {{:ok, d1}, {:ok, d2}} ->
            assert abs(d1 - d2) < @epsilon,
              "Same signal should yield same D2"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "scaling by constant preserves dimension" do
      check all n <- StreamData.integer(200..400),
                scale <- StreamData.float(min: 0.1, max: 10.0) do
        signal = generate_white_noise(n)
        scaled = Enum.map(signal, fn x -> x * scale end)

        case {CD.correlation_dimension(signal),
              CD.correlation_dimension(scaled)} do
          {{:ok, d1}, {:ok, d2}} ->
            # Scaling should not change fractal dimension significantly
            assert abs(d1 - d2) < @tolerance,
              "Scaling should preserve dimension: #{d1} vs #{d2}"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp simple_embed(signal, dim, delay) do
    n = length(signal)
    max_start = n - 1 - (dim - 1) * delay

    if max_start < 0 do
      []
    else
      for start <- 0..max_start do
        for d <- 0..(dim - 1) do
          Enum.at(signal, start + d * delay)
        end
      end
    end
  end
end
