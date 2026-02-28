defmodule PrismaticBifurcation.Detectors.SaddleNodePropertyTest do
  @moduledoc """
  Property-based tests for Saddle-Node bifurcation detector.

  Tests mathematical invariants, edge cases, and detector robustness across
  wide parameter spaces using property-based testing.

  ARCHER SUPREME Enhancement: Comprehensive property coverage with mathematical rigor.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.SaddleNode

  @moduletag :property

  describe "detector construction properties" do
    property "threshold is always positive" do
      check all threshold <- float(min: 0.001, max: 10.0) do
        detector = SaddleNode.new(threshold: threshold)
        assert detector.threshold == threshold
        assert detector.threshold > 0
      end
    end

    property "window_size is always positive integer" do
      check all window_size <- integer(10..1000) do
        detector = SaddleNode.new(window_size: window_size)
        assert detector.window_size == window_size
        assert detector.window_size > 0
      end
    end

    property "min_samples is less than or equal to window_size" do
      check all window_size <- integer(50..500),
                min_samples <- integer(10..50) do
        detector = SaddleNode.new(window_size: window_size, min_samples: min_samples)
        assert detector.min_samples <= detector.window_size
      end
    end
  end

  describe "detection result properties" do
    property "detected implies positive confidence" do
      check all threshold <- float(min: 0.01, max: 0.5),
                signal <- generate_transition_signal(),
                max_runs: 50 do
        detector = SaddleNode.new(threshold: threshold)
        {:ok, result} = SaddleNode.detect(detector, signal)

        if result.detected do
          assert result.confidence > 0.0
          assert result.confidence <= 1.0
        else
          assert result.confidence == 0.0
        end
      end
    end

    property "confidence bounded [0,1]" do
      check all signal <- list_of(float(min: -100.0, max: 100.0), min_length: 100, max_length: 500),
                max_runs: 100 do
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0

          {:error, _} ->
            # Constant signals expected to error
            :ok
        end
      end
    end

    property "bifurcation_type is always :saddle_node" do
      check all signal <- list_of(float(), min_length: 100, max_length: 300),
                max_runs: 50 do
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            assert result.bifurcation_type == :saddle_node

          {:error, _} ->
            :ok
        end
      end
    end

    property "max_variance_change is non-negative" do
      check all signal <- list_of(float(min: -10.0, max: 10.0), min_length: 100),
                max_runs: 50 do
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            assert result.max_variance_change >= 0.0

          {:error, _} ->
            :ok
        end
      end
    end
  end

  describe "signal invariants" do
    property "constant signal never detects bifurcation" do
      check all value <- float(min: -1000.0, max: 1000.0),
                length <- integer(100..500) do
        signal = List.duplicate(value, length)
        detector = SaddleNode.new()

        # Constant signal should error (insufficient variance)
        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            refute result.detected

          {:error, _} ->
            # Expected for constant signal
            :ok
        end
      end
    end

    property "signal scaling preserves detection (scale invariance)" do
      check all signal <- generate_transition_signal(),
                scale <- float(min: 0.1, max: 10.0),
                max_runs: 30 do
        detector = SaddleNode.new()
        scaled_signal = Enum.map(signal, &(&1 * scale))

        {:ok, result1} = SaddleNode.detect(detector, signal)
        {:ok, result2} = SaddleNode.detect(detector, scaled_signal)

        # Detection should be consistent under scaling
        assert result1.detected == result2.detected
      end
    end

    property "signal reversal preserves detection (time reversal symmetry)" do
      check all signal <- generate_transition_signal(),
                max_runs: 30 do
        detector = SaddleNode.new()
        reversed_signal = Enum.reverse(signal)

        {:ok, result1} = SaddleNode.detect(detector, signal)
        {:ok, result2} = SaddleNode.detect(detector, reversed_signal)

        # Detection should be symmetric under time reversal
        assert result1.detected == result2.detected
      end
    end

    property "signal offset does not affect detection (translation invariance)" do
      check all signal <- generate_transition_signal(),
                offset <- float(min: -100.0, max: 100.0),
                max_runs: 30 do
        detector = SaddleNode.new()
        offset_signal = Enum.map(signal, &(&1 + offset))

        {:ok, result1} = SaddleNode.detect(detector, signal)
        {:ok, result2} = SaddleNode.detect(detector, offset_signal)

        # Variance-based detection should be translation invariant
        assert result1.detected == result2.detected
      end
    end
  end

  describe "threshold sensitivity" do
    property "lower threshold increases detection sensitivity" do
      check all signal <- generate_transition_signal(),
                max_runs: 20 do
        detector_strict = SaddleNode.new(threshold: 0.5)
        detector_loose = SaddleNode.new(threshold: 0.05)

        {:ok, result_strict} = SaddleNode.detect(detector_strict, signal)
        {:ok, result_loose} = SaddleNode.detect(detector_loose, signal)

        # Loose threshold should detect at least as many as strict
        if result_strict.detected do
          assert result_loose.detected
        end
      end
    end
  end

  describe "edge cases" do
    property "minimum length signal is handled" do
      check all signal <- list_of(float(), min_length: 50, max_length: 60),
                max_runs: 50 do
        detector = SaddleNode.new(min_samples: 50)
        result = SaddleNode.detect(detector, signal)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "very long signal is handled" do
      check all signal <- list_of(float(min: -10.0, max: 10.0), min_length: 5000, max_length: 5001),
                max_runs: 5 do
        detector = SaddleNode.new()
        result = SaddleNode.detect(detector, signal)

        assert match?({:ok, _}, result)
      end
    end

    property "near-zero variance signal is handled" do
      check all base <- float(min: -10.0, max: 10.0),
                noise <- list_of(float(min: -0.001, max: 0.001), min_length: 100),
                max_runs: 50 do
        signal = Enum.map(noise, &(&1 + base))
        detector = SaddleNode.new()

        result = SaddleNode.detect(detector, signal)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "evidence structure" do
    property "evidence contains window_variances list" do
      check all signal <- list_of(float(min: -10.0, max: 10.0), min_length: 100),
                max_runs: 50 do
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            assert is_list(result.evidence.window_variances)
            assert Enum.all?(result.evidence.window_variances, &is_float/1)
            assert Enum.all?(result.evidence.window_variances, &(&1 >= 0.0))

          {:error, _} ->
            :ok
        end
      end
    end

    property "evidence contains variance_changes list" do
      check all signal <- list_of(float(min: -10.0, max: 10.0), min_length: 100),
                max_runs: 50 do
        detector = SaddleNode.new()

        case SaddleNode.detect(detector, signal) do
          {:ok, result} ->
            assert is_list(result.evidence.variance_changes)
            assert Enum.all?(result.evidence.variance_changes, &is_float/1)
            assert Enum.all?(result.evidence.variance_changes, &(&1 >= 0.0))

          {:error, _} ->
            :ok
        end
      end
    end
  end

  # Generator helpers

  defp generate_transition_signal do
    gen all pre_length <- integer(50..150),
            post_length <- integer(50..150),
            pre_value <- float(min: -5.0, max: 5.0),
            post_value <- float(min: -5.0, max: 5.0),
            pre_value != post_value do
      List.duplicate(pre_value, pre_length) ++ List.duplicate(post_value, post_length)
    end
  end
end
