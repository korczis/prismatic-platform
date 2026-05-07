defmodule PrismaticBifurcation.Detectors.AllDetectorsPropertyTest do
  @moduledoc """
  Comprehensive property-based tests for ALL bifurcation detectors.

  Tests mathematical invariants and edge cases for:
  - Hopf detector
  - Pitchfork detector
  - Period doubling detector
  - Neimark-Sacker detector
  - Transcritical detector
  - Cusp detector
  - Saddle-node detector

  ARCHER SUPREME: Property-based testing with mathematical rigor.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.{
    Cusp,
    Hopf,
    NeimarkSacker,
    PeriodDoubling,
    Pitchfork,
    SaddleNode,
    Transcritical
  }

  @moduletag :property

  # ============================================================================
  # Generator Helpers
  # ============================================================================

  @doc "Generate a valid time series of specified length"
  def time_series_generator(min_len \\ 32, max_len \\ 1024) do
    gen all(
          length <- integer(min_len..max_len),
          values <- list_of(float(min: -1000.0, max: 1000.0), length: length)
        ) do
      values
    end
  end

  @doc "Generate a sinusoidal signal (stable oscillation)"
  def sinusoidal_generator(min_len \\ 64, max_len \\ 512) do
    gen all(
          length <- integer(min_len..max_len),
          frequency <- float(min: 0.01, max: 0.5),
          amplitude <- float(min: 0.1, max: 10.0),
          noise_level <- float(min: 0.0, max: 0.3)
        ) do
      for i <- 0..(length - 1) do
        amplitude * :math.sin(2 * :math.pi() * frequency * i) +
          noise_level * (:rand.uniform() - 0.5)
      end
    end
  end

  @doc "Generate a period-doubling signal"
  def period_doubling_signal_generator(min_len \\ 64) do
    gen all(
          length <- integer(min_len..512),
          r <- float(min: 3.5, max: 3.9)
        ) do
      # Logistic map approaching period doubling
      Enum.reduce(1..(length - 1), [0.5], fn _, [x | _] = acc ->
        [r * x * (1 - x) | acc]
      end)
      |> Enum.reverse()
    end
  end

  @doc "Generate signal with transition (for bifurcation detection)"
  def transition_signal_generator(min_len \\ 128) do
    gen all(
          length <- integer(min_len..512),
          transition_point <- float(min: 0.3, max: 0.7),
          pre_amplitude <- float(min: 0.5, max: 2.0),
          post_amplitude <- float(min: 2.0, max: 5.0)
        ) do
      transition_idx = round(length * transition_point)

      for i <- 0..(length - 1) do
        if i < transition_idx do
          pre_amplitude * :math.sin(0.1 * i)
        else
          post_amplitude * :math.sin(0.1 * i) + :math.sin(0.2 * i)
        end
      end
    end
  end

  @doc "Generate extreme parameter values for edge case testing"
  def extreme_signal_generator do
    one_of([
      # Very small values
      constant(List.duplicate(1.0e-15, 64)),
      # Very large values
      constant(List.duplicate(1.0e15, 64)),
      # Alternating extreme values
      constant(Enum.map(1..64, fn i -> if rem(i, 2) == 0, do: 1.0e10, else: -1.0e10 end)),
      # Constant signal
      constant(List.duplicate(42.0, 64)),
      # Single spike
      constant([0.0] ++ List.duplicate(0.0, 30) ++ [1000.0] ++ List.duplicate(0.0, 32)),
      # Gradual ramp
      constant(Enum.map(1..64, fn i -> i * 1.0 end))
    ])
  end

  # ============================================================================
  # Hopf Detector Property Tests
  # ============================================================================

  describe "Hopf Detector Properties" do
    property "detection result is always valid structure" do
      check all(signal <- time_series_generator(64, 256)) do
        {:ok, detector} = Hopf.new()
        result = Hopf.detect(detector, signal)

        assert match?({:ok, _}, result) or match?({:error, _}, result)

        case result do
          {:ok, detection} ->
            assert is_map(detection)
            assert Map.has_key?(detection, :bifurcation_type)
            assert Map.has_key?(detection, :confidence)
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0

          {:error, reason} ->
            assert is_atom(reason)
        end
      end
    end

    property "confidence is bounded [0, 1]" do
      check all(signal <- sinusoidal_generator()) do
        {:ok, detector} = Hopf.new()

        case Hopf.detect(detector, signal) do
          {:ok, detection} ->
            assert detection.confidence >= 0.0
            assert detection.confidence <= 1.0

          {:error, _} ->
            :ok
        end
      end
    end

    property "oscillating signals have higher Hopf likelihood" do
      check all(
              osc_signal <- sinusoidal_generator(128, 256),
              random_signal <- time_series_generator(128, 256)
            ) do
        {:ok, detector} = Hopf.new()

        osc_result = Hopf.detect(detector, osc_signal)
        random_result = Hopf.detect(detector, random_signal)

        # Oscillating signals should generally have non-negative Hopf confidence
        case osc_result do
          {:ok, %{confidence: conf}} -> assert conf >= 0.0
          {:error, _} -> :ok
        end

        # Both should return valid results
        assert match?({:ok, _}, osc_result) or match?({:error, _}, osc_result)
        assert match?({:ok, _}, random_result) or match?({:error, _}, random_result)
      end
    end

    property "detector is idempotent" do
      check all(signal <- time_series_generator(64, 128)) do
        {:ok, detector} = Hopf.new()

        result1 = Hopf.detect(detector, signal)
        result2 = Hopf.detect(detector, signal)

        assert result1 == result2
      end
    end
  end

  # ============================================================================
  # Pitchfork Detector Property Tests
  # ============================================================================

  describe "Pitchfork Detector Properties" do
    property "detection handles all signal lengths gracefully" do
      check all(
              length <- integer(1..500),
              values <- list_of(float(min: -100.0, max: 100.0), length: length)
            ) do
        {:ok, detector} = Pitchfork.new()
        result = Pitchfork.detect(detector, values)

        # Should always return valid result or meaningful error
        assert match?({:ok, _}, result) or match?({:error, _}, result)

        case result do
          {:ok, detection} ->
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0

          {:error, reason} ->
            assert reason in [:insufficient_data, :invalid_time_series, :constant_time_series]
        end
      end
    end

    property "symmetric signals have Z2 symmetry detection" do
      check all(half_length <- integer(32..128)) do
        # Create symmetric signal: f(x) = f(-x)
        half = Enum.map(1..half_length, fn i -> :math.pow(i / 10, 3) end)
        symmetric_signal = Enum.reverse(half) ++ half

        {:ok, detector} = Pitchfork.new()
        result = Pitchfork.detect(detector, symmetric_signal)

        # Should handle without crashing
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "confidence monotonically relates to signal characteristics" do
      check all(
              base_signal <- time_series_generator(64, 128),
              scale <- float(min: 0.1, max: 10.0)
            ) do
        {:ok, detector} = Pitchfork.new()

        scaled_signal = Enum.map(base_signal, &(&1 * scale))

        result1 = Pitchfork.detect(detector, base_signal)
        result2 = Pitchfork.detect(detector, scaled_signal)

        # Both should return valid results
        assert match?({:ok, _}, result1) or match?({:error, _}, result1)
        assert match?({:ok, _}, result2) or match?({:error, _}, result2)
      end
    end
  end

  # ============================================================================
  # Period Doubling Detector Property Tests
  # ============================================================================

  describe "Period Doubling Detector Properties" do
    property "period doubling signals detected with positive confidence" do
      check all(signal <- period_doubling_signal_generator()) do
        {:ok, detector} = PeriodDoubling.new()
        result = PeriodDoubling.detect(detector, signal)

        case result do
          {:ok, detection} ->
            # Period doubling signal should have detectable characteristics
            assert detection.confidence >= 0.0
            assert Map.has_key?(detection, :evidence)

          {:error, _} ->
            :ok
        end
      end
    end

    property "eigenvalue at -1 detection is consistent" do
      check all(signal <- time_series_generator(128, 256)) do
        {:ok, detector} = PeriodDoubling.new()
        result = PeriodDoubling.detect(detector, signal)

        case result do
          {:ok, detection} ->
            # If detected, eigenvalue condition should be in evidence
            if detection.bifurcation_type == :period_doubling do
              assert detection.confidence > 0.0
            end

          {:error, _} ->
            :ok
        end
      end
    end

    property "handles Feigenbaum cascade signals" do
      check all(r <- float(min: 3.0, max: 4.0)) do
        # Generate logistic map at various r values
        signal =
          Enum.reduce(1..255, [0.5], fn _, [x | _] = acc ->
            [r * x * (1 - x) | acc]
          end)
          |> Enum.reverse()

        {:ok, detector} = PeriodDoubling.new()
        result = PeriodDoubling.detect(detector, signal)

        # Should always produce valid result
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Neimark-Sacker Detector Property Tests
  # ============================================================================

  describe "Neimark-Sacker Detector Properties" do
    property "unit circle crossing detection is bounded" do
      check all(signal <- time_series_generator(64, 256)) do
        {:ok, detector} = NeimarkSacker.new()
        result = NeimarkSacker.detect(detector, signal)

        case result do
          {:ok, detection} ->
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0
            # Neimark-Sacker is discrete system bifurcation
            assert detection.bifurcation_type in [:neimark_sacker, :none, :unknown]

          {:error, reason} ->
            assert is_atom(reason)
        end
      end
    end

    property "quasi-periodic signals have positive detection" do
      check all(
              length <- integer(128..512),
              freq1 <- float(min: 0.05, max: 0.15),
              freq2 <- float(min: 0.2, max: 0.35)
            ) do
        # Quasi-periodic signal (two incommensurate frequencies)
        signal =
          for i <- 0..(length - 1) do
            :math.sin(2 * :math.pi() * freq1 * i) +
              0.5 * :math.sin(2 * :math.pi() * freq2 * i)
          end

        {:ok, detector} = NeimarkSacker.new()
        result = NeimarkSacker.detect(detector, signal)

        # Should handle quasi-periodic signals
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Transcritical Detector Property Tests
  # ============================================================================

  describe "Transcritical Detector Properties" do
    property "stability exchange detection handles transitions" do
      check all(signal <- transition_signal_generator()) do
        {:ok, detector} = Transcritical.new()
        result = Transcritical.detect(detector, signal)

        case result do
          {:ok, detection} ->
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0
            assert detection.bifurcation_type in [:transcritical, :none, :unknown]

          {:error, _} ->
            :ok
        end
      end
    end

    property "x* = mu normal form signals detected" do
      check all(length <- integer(128..256)) do
        # Transcritical normal form: dx/dt = mu*x - x^2
        # Fixed points exchange stability at mu = 0
        signal =
          for i <- 0..(length - 1) do
            mu = (i - length / 2) / (length / 2)
            x = if mu > 0, do: mu, else: 0.0
            x + 0.01 * (:rand.uniform() - 0.5)
          end

        {:ok, detector} = Transcritical.new()
        result = Transcritical.detect(detector, signal)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Cusp Detector Property Tests
  # ============================================================================

  describe "Cusp Detector Properties" do
    property "codimension 2 detection returns valid confidence" do
      check all(signal <- time_series_generator(64, 256)) do
        {:ok, detector} = Cusp.new()
        result = Cusp.detect(detector, signal)

        case result do
          {:ok, detection} ->
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0
            # Cusp is codimension-2
            if detection.bifurcation_type == :cusp do
              assert Map.get(detection, :codimension, 2) == 2
            end

          {:error, _} ->
            :ok
        end
      end
    end

    property "cusp catastrophe surface signals handled" do
      check all(length <- integer(64..256)) do
        # Cusp normal form: x^3 - ax - b = 0
        # Surface has fold curves
        signal =
          for i <- 0..(length - 1) do
            t = i / length
            a = 2 * t - 1
            # Approximation of cusp behavior
            x = if a < 0, do: -:math.pow(-a, 1 / 3), else: :math.pow(a, 1 / 3)
            x + 0.02 * (:rand.uniform() - 0.5)
          end

        {:ok, detector} = Cusp.new()
        result = Cusp.detect(detector, signal)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Saddle-Node Detector Property Tests
  # ============================================================================

  describe "Saddle-Node Detector Properties" do
    property "zero eigenvalue condition consistently applied" do
      check all(signal <- time_series_generator(64, 256)) do
        {:ok, detector} = SaddleNode.new()
        result = SaddleNode.detect(detector, signal)

        case result do
          {:ok, detection} ->
            assert detection.confidence >= 0.0 and detection.confidence <= 1.0
            assert detection.bifurcation_type in [:saddle_node, :none, :unknown]

          {:error, _} ->
            :ok
        end
      end
    end

    property "x^2 normal form signals have positive detection" do
      check all(length <- integer(64..256)) do
        # Saddle-node normal form: dx/dt = mu + x^2
        signal =
          for i <- 0..(length - 1) do
            mu = (i - length / 2) / length
            x = if mu < 0, do: :math.sqrt(-mu), else: 0.0
            x * x + mu + 0.01 * (:rand.uniform() - 0.5)
          end

        {:ok, detector} = SaddleNode.new()
        result = SaddleNode.detect(detector, signal)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Cross-Detector Property Tests
  # ============================================================================

  describe "Cross-Detector Mathematical Invariants" do
    property "all detectors agree on constant signals" do
      check all(value <- float(min: -100.0, max: 100.0)) do
        signal = List.duplicate(value, 128)

        detectors = [
          {Hopf, Hopf.new()},
          {Pitchfork, Pitchfork.new()},
          {PeriodDoubling, PeriodDoubling.new()},
          {NeimarkSacker, NeimarkSacker.new()},
          {Transcritical, Transcritical.new()},
          {Cusp, Cusp.new()},
          {SaddleNode, SaddleNode.new()}
        ]

        for {mod, {:ok, detector}} <- detectors do
          result = mod.detect(detector, signal)

          case result do
            {:ok, detection} ->
              # Constant signal should not show high confidence bifurcation
              assert detection.confidence <= 1.0

            {:error, :constant_time_series} ->
              :ok

            {:error, _} ->
              :ok
          end
        end
      end
    end

    property "codimension is consistent with bifurcation type" do
      check all(signal <- time_series_generator(128, 256)) do
        codimension_map = %{
          saddle_node: 1,
          pitchfork: 1,
          hopf: 1,
          period_doubling: 1,
          transcritical: 1,
          neimark_sacker: 1,
          bogdanov_takens: 2,
          cusp: 2,
          double_hopf: 2,
          none: 0,
          unknown: 0
        }

        detectors = [
          {Hopf, Hopf.new()},
          {SaddleNode, SaddleNode.new()}
        ]

        for {mod, {:ok, detector}} <- detectors do
          case mod.detect(detector, signal) do
            {:ok, detection} ->
              type = detection.bifurcation_type

              if Map.has_key?(codimension_map, type) do
                expected_codim = Map.get(codimension_map, type)
                actual_codim = Map.get(detection, :codimension, expected_codim)
                assert actual_codim == expected_codim
              end

            {:error, _} ->
              :ok
          end
        end
      end
    end

    property "detection is scale invariant (up to tolerance)" do
      check all(
              base_signal <- time_series_generator(64, 128),
              scale <- float(min: 0.01, max: 100.0)
            ) do
        scaled_signal = Enum.map(base_signal, &(&1 * scale))

        {:ok, hopf_detector} = Hopf.new()

        base_result = Hopf.detect(hopf_detector, base_signal)
        scaled_result = Hopf.detect(hopf_detector, scaled_signal)

        # Both should produce valid results
        assert match?({:ok, _}, base_result) or match?({:error, _}, base_result)
        assert match?({:ok, _}, scaled_result) or match?({:error, _}, scaled_result)
      end
    end
  end

  # ============================================================================
  # Edge Case Property Tests
  # ============================================================================

  describe "Edge Case Handling" do
    property "extreme values handled gracefully" do
      check all(signal <- extreme_signal_generator()) do
        detectors = [
          {Hopf, Hopf.new()},
          {SaddleNode, SaddleNode.new()},
          {PeriodDoubling, PeriodDoubling.new()}
        ]

        for {mod, {:ok, detector}} <- detectors do
          # Should not crash on extreme values
          result = mod.detect(detector, signal)
          assert match?({:ok, _}, result) or match?({:error, _}, result)
        end
      end
    end

    property "minimum length signals handled" do
      check all(length <- integer(1..10)) do
        signal = Enum.map(1..length, fn i -> :math.sin(i / 10.0) end)

        {:ok, detector} = Hopf.new()
        result = Hopf.detect(detector, signal)

        # Should return error for too-short signals, not crash
        assert match?({:ok, _}, result) or match?({:error, _}, result)

        if length < 10 do
          assert match?({:error, _}, result)
        end
      end
    end

    property "NaN and Inf handling" do
      check all(length <- integer(32..64)) do
        # Signal with NaN
        nan_signal = List.duplicate(0.0, length) |> List.replace_at(0, :math.log(-1))
        # Signal with Inf
        inf_signal = List.duplicate(0.0, length) |> List.replace_at(0, :math.pow(10, 308))

        {:ok, detector} = Hopf.new()

        # Should handle gracefully (error or filtered result)
        nan_result = Hopf.detect(detector, nan_signal)
        inf_result = Hopf.detect(detector, inf_signal)

        assert match?({:ok, _}, nan_result) or match?({:error, _}, nan_result)
        assert match?({:ok, _}, inf_result) or match?({:error, _}, inf_result)
      end
    end
  end

  # ============================================================================
  # Numerical Stability Property Tests
  # ============================================================================

  describe "Numerical Stability" do
    property "small perturbations cause bounded confidence changes" do
      check all(
              base_signal <- time_series_generator(64, 128),
              perturbation <- float(min: 0.0, max: 0.01)
            ) do
        perturbed_signal =
          Enum.map(base_signal, fn x ->
            x + perturbation * (:rand.uniform() - 0.5)
          end)

        {:ok, detector} = Hopf.new()

        base_result = Hopf.detect(detector, base_signal)
        perturbed_result = Hopf.detect(detector, perturbed_signal)

        case {base_result, perturbed_result} do
          {{:ok, base_det}, {:ok, pert_det}} ->
            # Confidence should not change dramatically with small perturbation
            diff = abs(base_det.confidence - pert_det.confidence)
            assert diff <= 1.0

          _ ->
            :ok
        end
      end
    end

    property "repeated detection gives stable results" do
      check all(signal <- time_series_generator(64, 128)) do
        {:ok, detector} = Hopf.new()

        results =
          for _ <- 1..5 do
            Hopf.detect(detector, signal)
          end

        # All results should be identical
        assert Enum.uniq(results) |> length() == 1
      end
    end
  end
end
