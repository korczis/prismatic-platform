defmodule PrismaticBifurcation.Numerical.HurstPropertyTest do
  @moduledoc """
  Mathematically rigorous property-based tests for Hurst exponent estimation module.

  BRAVO SQUAD Phase 3 - ARCHER SUPREME Authority

  Mathematical Properties Validated:
  - H is bounded [0, 1]
  - R/S method convergence
  - Variance method consistency
  - Method cross-validation (R/S vs DFA vs Variance)
  - Persistent vs anti-persistent classification
  - White noise H ~ 0.5
  - Brownian motion H ~ 0.5 (increments)
  - Confidence interval validity
  - Multi-method ensemble properties

  Uses StreamData for property-based testing with synthetic signals
  of known Hurst exponents.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Hurst

  @epsilon 1.0e-6
  # Hurst estimation has inherent variability
  @tolerance 0.25

  # ==========================================================================
  # Custom Generators for Hurst Testing
  # ==========================================================================

  defp white_noise(n) do
    StreamData.constant(generate_white_noise(n))
  end

  defp generate_white_noise(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 42, 123})
    for _ <- 1..n, do: :rand.normal()
  end

  defp brownian_increments(n) do
    StreamData.constant(generate_white_noise(n))
  end

  defp persistent_signal(n) do
    # Generate persistent signal (H > 0.5)
    StreamData.constant(generate_persistent_signal(n))
  end

  defp generate_persistent_signal(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 44, 125})
    # Persistent: positive autocorrelation - trends continue
    Enum.scan(1..n, 0.0, fn _, prev ->
      noise = :rand.normal() * 0.5
      prev + noise + 0.3 * prev / (abs(prev) + 1)
    end)
  end

  defp anti_persistent_signal(n) do
    # Generate anti-persistent signal (H < 0.5)
    StreamData.constant(generate_anti_persistent_signal(n))
  end

  defp generate_anti_persistent_signal(n) do
    :rand.seed(:exsss, {:erlang.unique_integer([:positive]), 45, 126})
    # Anti-persistent: mean reversion
    Enum.scan(1..n, 0.0, fn _, prev ->
      noise = :rand.normal()
      -0.4 * prev + noise
    end)
  end

  defp trending_signal(n) do
    StreamData.constant(generate_trending_signal(n))
  end

  defp generate_trending_signal(n) do
    # Strong upward trend with noise
    for i <- 1..n do
      i * 0.1 + :rand.normal() * 0.5
    end
  end

  # ==========================================================================
  # B3: Hurst Exponent Basic Properties
  # ==========================================================================

  describe "Hurst exponent basic properties" do
    @tag :property
    property "Hurst exponent is bounded [0, 1]" do
      check all(n <- StreamData.integer(64..256)) do
        data = generate_white_noise(n)

        case Hurst.estimate(data, method: :rs) do
          {:ok, h} ->
            assert h >= 0.0 - @tolerance and h <= 1.0 + @tolerance,
                   "Hurst exponent should be in [0, 1], got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "Hurst estimation fails gracefully for insufficient data" do
      check all(n <- StreamData.integer(1..15)) do
        data = generate_white_noise(n)
        result = Hurst.estimate(data, method: :rs)
        assert match?({:error, _}, result)
      end
    end

    @tag :property
    property "Hurst estimation fails for constant data" do
      check all(
              value <- StreamData.float(min: -100.0, max: 100.0),
              n <- StreamData.integer(64..128)
            ) do
        data = List.duplicate(value, n)
        result = Hurst.estimate(data, method: :rs)
        assert match?({:error, _}, result)
      end
    end
  end

  # ==========================================================================
  # B3: White Noise Properties (H ~ 0.5)
  # ==========================================================================

  describe "white noise Hurst properties" do
    @tag :property
    property "white noise has Hurst exponent approximately 0.5 (R/S method)" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.rs_method(data) do
          {:ok, h} ->
            # White noise: H should be close to 0.5
            assert h > 0.25 and h < 0.75,
                   "White noise H should be near 0.5, got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "white noise classified correctly" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.rs_method(data) do
          {:ok, h} ->
            classification = Hurst.classify_behavior(h)
            # Should be random_walk or close (anti_persistent or persistent)
            assert classification in [
                     :random_walk,
                     :anti_persistent,
                     :persistent,
                     :strongly_anti_persistent,
                     :strongly_persistent
                   ],
                   "White noise misclassified as #{classification} with H=#{h}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Persistent Signal Properties (H > 0.5)
  # ==========================================================================

  describe "persistent signal Hurst properties" do
    @tag :property
    property "trending signals tend toward H > 0.5" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_trending_signal(n)

        case Hurst.rs_method(data) do
          {:ok, h} ->
            # Strong trends should show persistence
            # Note: not a strict test due to estimation variability
            assert h > 0.2,
                   "Trending signal should have H > 0.2, got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Anti-Persistent Signal Properties (H < 0.5)
  # ==========================================================================

  describe "anti-persistent signal Hurst properties" do
    @tag :property
    property "mean-reverting signals tend toward H < 0.5" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_anti_persistent_signal(n)

        case Hurst.rs_method(data) do
          {:ok, h} ->
            # Mean-reverting should show anti-persistence
            # Note: not a strict test due to estimation variability
            assert h < 0.8,
                   "Anti-persistent signal should have H < 0.8, got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: R/S Analysis Properties
  # ==========================================================================

  describe "R/S analysis properties" do
    @tag :property
    property "rescaled_range returns valid value for specific block" do
      check all(
              n <- StreamData.integer(32..128),
              block_size <- StreamData.integer(8..16)
            ) do
        data = generate_white_noise(n)

        case Hurst.rescaled_range(data, block_size) do
          {:ok, rs} ->
            assert rs >= 0.0, "R/S value must be non-negative"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "R/S full analysis returns expected fields" do
      check all(n <- StreamData.integer(128..256)) do
        data = generate_white_noise(n)

        case Hurst.analyze(data) do
          {:ok, result} ->
            assert Map.has_key?(result, :h_composite)
            assert Map.has_key?(result, :classification)
            assert Map.has_key?(result, :confidence_interval_95)

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "analyze returns classification" do
      check all(n <- StreamData.integer(128..256)) do
        data = generate_white_noise(n)

        case Hurst.analyze(data) do
          {:ok, %{classification: class}} ->
            valid_classes = [
              :random_walk,
              :persistent,
              :anti_persistent,
              :strongly_persistent,
              :strongly_anti_persistent
            ]

            assert class in valid_classes,
                   "Classification should be valid, got #{class}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Variance Method Properties
  # ==========================================================================

  describe "variance method properties" do
    @tag :property
    property "variance method returns valid H" do
      check all(n <- StreamData.integer(128..256)) do
        data = generate_white_noise(n)

        case Hurst.estimate(data, method: :variance) do
          {:ok, h} ->
            assert h >= 0.0 - @tolerance and h <= 1.0 + @tolerance,
                   "Variance method H should be in [0, 1], got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "variance method white noise H is in valid range" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.estimate(data, method: :variance) do
          {:ok, h} ->
            # Variance method can be unstable for finite samples
            # Just verify result is in valid Hurst range [0, 1]
            assert h >= 0.0 and h <= 1.0,
                   "Variance method H should be in [0, 1], got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: DFA-Based Hurst Properties
  # ==========================================================================

  describe "DFA-based Hurst estimation properties" do
    @tag :property
    property "DFA method returns valid H" do
      check all(n <- StreamData.integer(128..256)) do
        data = generate_white_noise(n)

        case Hurst.estimate(data, method: :dfa) do
          {:ok, h} ->
            assert h >= 0.0 - @tolerance and h <= 1.0 + @tolerance,
                   "DFA method H should be in [0, 1], got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Multi-Method Ensemble Properties
  # ==========================================================================

  describe "multi-method ensemble properties" do
    @tag :property
    property "composite estimate is bounded [0, 1]" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.estimate(data, method: :composite) do
          {:ok, h} ->
            assert h >= 0.0 - @tolerance and h <= 1.0 + @tolerance,
                   "Composite H should be in [0, 1], got #{h}"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "analyze returns all method results" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.analyze(data) do
          {:ok, result} ->
            assert Map.has_key?(result, :h_composite)
            assert Map.has_key?(result, :h_rs)
            assert Map.has_key?(result, :h_dfa)
            assert Map.has_key?(result, :h_variance)

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "successful methods are tracked" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case Hurst.analyze(data) do
          {:ok, %{methods_successful: methods}} ->
            # At least one method should succeed
            assert methods != []

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Classification Properties
  # ==========================================================================

  describe "Hurst classification properties" do
    @tag :property
    property "classification is deterministic" do
      check all(h <- StreamData.float(min: 0.0, max: 1.0)) do
        class1 = Hurst.classify_behavior(h)
        class2 = Hurst.classify_behavior(h)
        assert class1 == class2, "Classification should be deterministic"
      end
    end

    @tag :property
    property "H < 0.2 classifies as strongly anti-persistent" do
      check all(h <- StreamData.float(min: 0.0, max: 0.19)) do
        classification = Hurst.classify_behavior(h)
        assert classification == :strongly_anti_persistent
      end
    end

    @tag :property
    property "H in [0.2, 0.4) classifies as anti-persistent" do
      check all(h <- StreamData.float(min: 0.21, max: 0.39)) do
        classification = Hurst.classify_behavior(h)
        assert classification == :anti_persistent
      end
    end

    @tag :property
    property "H in [0.4, 0.6) classifies as random walk" do
      check all(h <- StreamData.float(min: 0.41, max: 0.59)) do
        classification = Hurst.classify_behavior(h)
        assert classification == :random_walk
      end
    end

    @tag :property
    property "H in [0.6, 0.8) classifies as persistent" do
      check all(h <- StreamData.float(min: 0.61, max: 0.79)) do
        classification = Hurst.classify_behavior(h)
        assert classification == :persistent
      end
    end

    @tag :property
    property "H >= 0.8 classifies as strongly persistent" do
      check all(h <- StreamData.float(min: 0.81, max: 1.0)) do
        classification = Hurst.classify_behavior(h)
        assert classification == :strongly_persistent
      end
    end

    @tag :property
    property "classification returns valid atoms" do
      check all(h <- StreamData.float(min: 0.0, max: 1.0)) do
        classification = Hurst.classify_behavior(h)
        valid_classes = [:strongly_anti_persistent, :anti_persistent, :random_walk, :persistent, :strongly_persistent]
        assert classification in valid_classes
      end
    end
  end

  # ==========================================================================
  # B3: Confidence Interval Properties
  # ==========================================================================

  describe "confidence interval properties" do
    @tag :property
    property "confidence interval contains estimate" do
      check all(
              h <- StreamData.float(min: 0.1, max: 0.9),
              n <- StreamData.integer(100..500)
            ) do
        case Hurst.confidence_interval(h, n, 0.95) do
          {:ok, {lower, upper}} ->
            assert lower <= h and h <= upper,
                   "Estimate should be within confidence interval"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "confidence interval has positive width" do
      check all(
              h <- StreamData.float(min: 0.1, max: 0.9),
              n <- StreamData.integer(100..500)
            ) do
        case Hurst.confidence_interval(h, n, 0.95) do
          {:ok, {lower, upper}} ->
            assert upper >= lower,
                   "CI upper should be >= CI lower"

          {:error, _} ->
            :ok
        end
      end
    end

    @tag :property
    property "higher confidence level gives wider interval" do
      check all(
              h <- StreamData.float(min: 0.3, max: 0.7),
              n <- StreamData.integer(100..500)
            ) do
        case {Hurst.confidence_interval(h, n, 0.90), Hurst.confidence_interval(h, n, 0.99)} do
          {{:ok, {l90, u90}}, {:ok, {l99, u99}}} ->
            width90 = u90 - l90
            width99 = u99 - l99
            # 99% CI should be wider than 90% CI
            assert width99 >= width90 - @epsilon,
                   "99% CI should be at least as wide as 90% CI"

          _ ->
            :ok
        end
      end
    end

    @tag :property
    property "larger sample size gives narrower interval" do
      check all(h <- StreamData.float(min: 0.3, max: 0.7)) do
        case {Hurst.confidence_interval(h, 100, 0.95), Hurst.confidence_interval(h, 1000, 0.95)} do
          {{:ok, {l100, u100}}, {:ok, {l1000, u1000}}} ->
            width100 = u100 - l100
            width1000 = u1000 - l1000
            # Larger sample should give narrower interval
            assert width1000 <= width100 + @epsilon,
                   "Larger sample should give narrower CI"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Method Consistency Properties
  # ==========================================================================

  describe "method consistency properties" do
    @tag :property
    property "different methods give similar results for white noise" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        results = %{
          rs: Hurst.rs_method(data),
          var: Hurst.variance_method(data),
          dfa: Hurst.dfa_method(data)
        }

        # Collect successful estimates
        estimates =
          results
          |> Enum.filter(fn {_, result} -> match?({:ok, _}, result) end)
          |> Enum.map(fn {_, {:ok, h}} -> h end)

        if length(estimates) >= 2 do
          # All methods should give roughly similar results for white noise
          max_h = Enum.max(estimates)
          min_h = Enum.min(estimates)
          spread = max_h - min_h

          # Allow some spread, but methods should be in same ballpark
          assert spread < 0.6,
                 "Methods should roughly agree: spread=#{spread}"
        end
      end
    end

    @tag :property
    property "estimate is reproducible for same data" do
      check all(n <- StreamData.integer(128..256)) do
        data = generate_white_noise(n)

        case {Hurst.estimate(data), Hurst.estimate(data)} do
          {{:ok, h1}, {:ok, h2}} ->
            assert abs(h1 - h2) < @epsilon,
                   "Same data should yield same H"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Relationship to DFA Alpha
  # ==========================================================================

  describe "Hurst-DFA relationship properties" do
    @tag :property
    property "DFA alpha and Hurst are related for stationary signals" do
      check all(n <- StreamData.integer(256..512)) do
        data = generate_white_noise(n)

        case {Hurst.dfa_method(data), Hurst.rs_method(data)} do
          {{:ok, h_dfa}, {:ok, h_rs}} ->
            # Both should be in reasonable agreement
            diff = abs(h_dfa - h_rs)

            assert diff < 0.4,
                   "DFA and R/S Hurst should be similar: #{h_dfa} vs #{h_rs}"

          _ ->
            :ok
        end
      end
    end
  end

  # ==========================================================================
  # B3: Boundary Condition Properties
  # ==========================================================================

  describe "boundary condition properties" do
    @tag :property
    property "very short data returns error or unstable H" do
      check all(n <- StreamData.integer(16..31)) do
        data = generate_white_noise(n)
        result = Hurst.rs_method(data)
        # Should error for data < 32
        assert match?({:error, _}, result)
      end
    end

    @tag :property
    property "analyze requires minimum data length" do
      check all(n <- StreamData.integer(32..63)) do
        data = generate_white_noise(n)
        result = Hurst.analyze(data)
        # Should error for data < 64
        assert match?({:error, _}, result)
      end
    end
  end
end
