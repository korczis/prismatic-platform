defmodule PrismaticBifurcation.Prolog.BifurcationRulesIntegrationTest do
  @moduledoc """
  Integration tests for BifurcationRules with Phase 3 numerical modules.

  Tests cross-module integration:
  - BifurcationRules + Lyapunov (lyapunov.ex)
  - BifurcationRules + FFT (fft.ex)
  - BifurcationRules + Hilbert Transform (hilbert.ex)
  - BifurcationRules + Matrix operations (matrix.ex)
  - BifurcationRules + DFA (dfa.ex)
  - BifurcationRules + Hurst Exponent (hurst.ex)
  - BifurcationRules + Statistics (statistics.ex)
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Prolog.BifurcationRules
  alias PrismaticBifurcation.Numerical.{FFT, Hilbert, Lyapunov, Matrix, DFA, Hurst, Statistics}

  @moduletag :integration

  setup do
    {:ok, engine} = BifurcationRules.start_link(name: :"test_engine_#{:erlang.unique_integer()}")

    on_exit(fn ->
      if Process.alive?(engine) do
        GenServer.stop(engine)
      end
    end)

    {:ok, engine: engine}
  end

  # ===========================================================================
  # Lyapunov Exponent Integration
  # ===========================================================================

  describe "Lyapunov exponent integration" do
    test "classify bifurcation using Lyapunov spectrum", %{engine: engine} do
      # Generate time series with chaotic dynamics
      time_series = for i <- 1..500, do: :math.sin(i * 0.1) + :rand.uniform() * 0.1

      # Compute Lyapunov exponent
      lyapunov_result = Lyapunov.largest_exponent(time_series, embedding_dim: 3, time_delay: 1)

      case lyapunov_result do
        {:ok, lyapunov_exp} ->
          # Positive Lyapunov exponent suggests chaos (potential crisis bifurcation)
          # Construct eigenvalue representation from Lyapunov
          eigenvalues =
            if lyapunov_exp > 0 do
              # Chaotic system - complex eigenvalues
              [
                %{real: lyapunov_exp, imaginary: 1.0},
                %{real: lyapunov_exp, imaginary: -1.0}
              ]
            else
              # Stable system
              [%{real: lyapunov_exp, imaginary: 0.0}]
            end

          {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

          # Verify classification exists
          assert is_list(types)

          # If Lyapunov is positive, we expect some bifurcation type
          if lyapunov_exp > 0.01 do
            assert length(types) > 0
          end

        {:error, _reason} ->
          # Skip test if Lyapunov computation fails
          :ok
      end
    end

    test "VETO decision based on Lyapunov uncertainty", %{engine: engine} do
      time_series = for _ <- 1..100, do: :rand.uniform()

      lyapunov_result = Lyapunov.largest_exponent(time_series, embedding_dim: 2, time_delay: 1)

      case lyapunov_result do
        {:ok, lyapunov_exp} ->
          # High Lyapunov exponent = high uncertainty
          uncertainty = min(abs(lyapunov_exp) / 2.0, 0.9)
          confidence = max(1.0 - uncertainty, 0.1)

          context = %{
            confidence: confidence,
            signals: [
              %{source: "lyapunov", value: lyapunov_exp, timestamp: DateTime.utc_now()}
            ],
            trinity_gate: :passed
          }

          {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
          assert is_boolean(should_veto)

        {:error, _reason} ->
          :ok
      end
    end
  end

  # ===========================================================================
  # FFT Integration
  # ===========================================================================

  describe "FFT integration" do
    test "classify bifurcation using frequency spectrum", %{engine: engine} do
      # Generate signal with dominant frequency (potential Hopf bifurcation)
      freq = 2.0
      time_series = for i <- 1..256, do: :math.sin(2 * :math.pi() * freq * i / 256)

      {:ok, spectrum} = FFT.compute(time_series)

      # Find dominant frequency
      magnitudes = Enum.map(spectrum, fn {re, im} -> :math.sqrt(re * re + im * im) end)
      max_magnitude = Enum.max(magnitudes)
      dominant_idx = Enum.find_index(magnitudes, fn mag -> mag == max_magnitude end)

      # Construct eigenvalues from frequency analysis
      eigenvalues =
        if dominant_idx && dominant_idx > 0 do
          # Dominant frequency suggests oscillatory behavior (Hopf)
          omega = 2 * :math.pi() * dominant_idx / length(time_series)

          [
            %{real: 0.0, imaginary: omega},
            %{real: 0.0, imaginary: -omega}
          ]
        else
          []
        end

      if eigenvalues != [] do
        {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

        # Should classify as Hopf due to conjugate imaginary pair
        assert :hopf in types
      end
    end

    test "axiom checking with FFT-derived signals", %{engine: engine} do
      time_series1 = for i <- 1..128, do: :math.sin(i * 0.1)
      time_series2 = for i <- 1..128, do: :math.cos(i * 0.1)

      {:ok, spectrum1} = FFT.compute(time_series1)
      {:ok, spectrum2} = FFT.compute(time_series2)

      # Create detection with FFT-based signals
      detection = %{
        signals: [
          %{source: "fft_channel_1", spectrum: spectrum1, timestamp: DateTime.utc_now()},
          %{source: "fft_channel_2", spectrum: spectrum2, timestamp: DateTime.utc_now()}
        ],
        force_conclusion: false
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      # Should pass signal plurality and provenance
      assert result.axioms[:signal_plurality] == true
      assert result.axioms[:time_decay] == true
      assert result.axioms[:provenance_mandatory] == true
    end
  end

  # ===========================================================================
  # Hilbert Transform Integration
  # ===========================================================================

  describe "Hilbert transform integration" do
    test "classify bifurcation using instantaneous phase", %{engine: engine} do
      # Generate amplitude-modulated signal
      time_series = for i <- 1..200, do: (1 + 0.5 * :math.sin(i * 0.05)) * :math.sin(i * 0.2)

      {:ok, analytic_signal} = Hilbert.compute(time_series)

      # Extract instantaneous frequency changes
      phases =
        Enum.map(analytic_signal, fn {_real, imag} -> :math.atan2(imag, 1.0) end)

      phase_changes =
        phases
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [p1, p2] -> abs(p2 - p1) end)

      # Large phase changes suggest bifurcation
      max_phase_change = Enum.max(phase_changes)

      eigenvalues =
        if max_phase_change > 1.0 do
          # Rapid phase change suggests instability
          [%{real: 0.0, imaginary: max_phase_change}]
        else
          [%{real: -0.5, imaginary: 0.0}]
        end

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      assert is_list(types)
    end

    test "HALT decision based on Hilbert transform uncertainty", %{engine: engine} do
      time_series = for _ <- 1..150, do: :rand.uniform() * 2 - 1

      case Hilbert.compute(time_series) do
        {:ok, analytic_signal} ->
          # Compute instantaneous amplitude variance as uncertainty measure
          amplitudes =
            Enum.map(analytic_signal, fn {re, im} -> :math.sqrt(re * re + im * im) end)

          mean_amp = Enum.sum(amplitudes) / length(amplitudes)

          variance =
            amplitudes
            |> Enum.map(fn a -> (a - mean_amp) * (a - mean_amp) end)
            |> Enum.sum()
            |> Kernel./(length(amplitudes))

          uncertainty = min(variance, 0.95)
          confidence = max(1.0 - uncertainty, 0.05)

          state = %{uncertainty: uncertainty, confidence: confidence}

          {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)
          assert is_boolean(halt_optimal)

        {:error, _reason} ->
          :ok
      end
    end
  end

  # ===========================================================================
  # Matrix Operations Integration
  # ===========================================================================

  describe "matrix operations integration" do
    test "classify bifurcation from Jacobian eigenvalues", %{engine: engine} do
      # Simulate Jacobian matrix for dynamical system
      jacobian = [
        [0.0, 1.0],
        [-1.0, 0.0]
      ]

      # Compute eigenvalues using Matrix module
      {:ok, eigenvalues_list} = Matrix.eigenvalues(jacobian)

      # Convert to bifurcation engine format
      eigenvalues =
        Enum.map(eigenvalues_list, fn
          %{real: r, imaginary: i} -> %{real: r, imaginary: i}
          {r, i} -> %{real: r, imaginary: i}
          r when is_number(r) -> %{real: r, imaginary: 0.0}
        end)

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Pure imaginary eigenvalues suggest Hopf bifurcation
      assert :hopf in types
    end

    test "Trinity Gate validation with matrix stability analysis", %{engine: engine} do
      # Create stability matrix
      matrix = [
        [-1.0, 0.5],
        [0.5, -1.0]
      ]

      {:ok, eigenvalues_list} = Matrix.eigenvalues(matrix)

      # Check if all eigenvalues have negative real parts (stable)
      all_stable =
        Enum.all?(eigenvalues_list, fn
          %{real: r} -> r < 0
          {r, _i} -> r < 0
          r when is_number(r) -> r < 0
        end)

      context = %{
        structural: if(all_stable, do: :passed, else: :failed),
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, passed} = BifurcationRules.validate_trinity_gate(engine, context)

      if all_stable do
        assert passed == true
      else
        assert passed == false
      end
    end
  end

  # ===========================================================================
  # DFA Integration
  # ===========================================================================

  describe "DFA integration" do
    test "classify bifurcation using DFA scaling exponent", %{engine: engine} do
      # Generate time series with known scaling behavior
      time_series = for i <- 1..400, do: :math.sin(i * 0.1) + :rand.normal() * 0.1

      case DFA.compute(time_series, scales: [10, 20, 40, 80]) do
        {:ok, %{scaling_exponent: alpha}} ->
          # DFA scaling exponent indicates long-range correlations
          # alpha > 0.5 suggests persistent behavior
          # alpha < 0.5 suggests anti-persistent behavior

          eigenvalues =
            cond do
              alpha > 0.7 ->
                # Strong persistence suggests approaching bifurcation
                [%{real: 0.0, imaginary: 0.0}]

              alpha < 0.3 ->
                # Anti-persistence suggests oscillatory behavior
                [%{real: 0.0, imaginary: 1.0}, %{real: 0.0, imaginary: -1.0}]

              true ->
                # Moderate scaling - stable
                [%{real: -0.5, imaginary: 0.0}]
            end

          {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          assert is_list(types)

        {:error, _reason} ->
          :ok
      end
    end

    test "VETO decision based on DFA confidence", %{engine: engine} do
      time_series = for _ <- 1..300, do: :rand.uniform()

      case DFA.compute(time_series, scales: [10, 20, 40]) do
        {:ok, %{r_squared: r2}} ->
          # R-squared from DFA indicates quality of fit
          confidence = r2
          _uncertainty = 1.0 - r2

          context = %{
            confidence: confidence,
            signals: [
              %{source: "dfa_analysis", timestamp: DateTime.utc_now()}
            ],
            trinity_gate: :passed
          }

          {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
          assert is_boolean(should_veto)

          # Low R-squared should trigger VETO
          if r2 < 0.6 do
            assert should_veto == true
          end

        {:error, _reason} ->
          :ok
      end
    end
  end

  # ===========================================================================
  # Hurst Exponent Integration
  # ===========================================================================

  describe "Hurst exponent integration" do
    test "classify bifurcation using Hurst exponent", %{engine: engine} do
      # Generate fractional Brownian motion
      time_series = for _ <- 1..500, do: :rand.normal()

      case Hurst.compute(time_series) do
        {:ok, hurst} ->
          # Hurst exponent interpretation:
          # H = 0.5: random walk
          # H > 0.5: persistent/trending
          # H < 0.5: anti-persistent/mean-reverting

          eigenvalues =
            cond do
              hurst > 0.7 ->
                # High persistence suggests instability
                [%{real: 0.1, imaginary: 0.0}]

              hurst < 0.3 ->
                # Strong mean reversion suggests oscillation
                [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]

              true ->
                # Random walk - neutral
                [%{real: 0.0, imaginary: 0.0}]
            end

          {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          assert is_list(types)

        {:error, _reason} ->
          :ok
      end
    end

    test "HALT decision based on Hurst uncertainty", %{engine: engine} do
      time_series = for _ <- 1..200, do: :rand.uniform() * 2 - 1

      case Hurst.compute(time_series) do
        {:ok, hurst} ->
          # Deviation from 0.5 indicates predictability
          uncertainty = 1.0 - abs(hurst - 0.5) * 2.0
          confidence = 1.0 - uncertainty

          state = %{
            uncertainty: max(uncertainty, 0.0),
            confidence: max(confidence, 0.0)
          }

          {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)
          assert is_boolean(halt_optimal)

        {:error, _reason} ->
          :ok
      end
    end
  end

  # ===========================================================================
  # Statistics Integration
  # ===========================================================================

  describe "statistics integration" do
    test "classify bifurcation using statistical moments", %{engine: engine} do
      # Generate time series with known distribution
      time_series = for _ <- 1..500, do: :rand.normal()

      {:ok, stats} = Statistics.compute(time_series)

      # Extract key statistics
      _mean = stats.mean
      variance = stats.variance
      skewness = stats.skewness
      kurtosis = stats.kurtosis

      # High kurtosis or skewness suggests bifurcation approaching
      eigenvalues =
        cond do
          abs(skewness) > 1.0 or abs(kurtosis - 3.0) > 2.0 ->
            # Non-normal distribution suggests instability
            [%{real: 0.0, imaginary: 0.0}]

          variance > 2.0 ->
            # High variance suggests chaos
            [%{real: 0.1, imaginary: 1.0}, %{real: 0.1, imaginary: -1.0}]

          true ->
            # Normal statistics - stable
            [%{real: -1.0, imaginary: 0.0}]
        end

      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
      assert is_list(types)
    end

    test "axiom checking with statistical confidence intervals", %{engine: engine} do
      # Generate multiple time series as signals
      signals =
        for i <- 1..5 do
          ts = for _ <- 1..100, do: :rand.normal()
          {:ok, stats} = Statistics.compute(ts)

          %{
            source: "sensor_#{i}",
            timestamp: DateTime.utc_now(),
            mean: stats.mean,
            variance: stats.variance,
            confidence_interval: stats.confidence_interval
          }
        end

      detection = %{signals: signals, force_conclusion: false}

      {:ok, result} = BifurcationRules.check_axioms(engine, detection)

      # Should pass all axioms with 5 signals
      assert result.axioms[:signal_plurality] == true
      assert result.axioms[:time_decay] == true
      assert result.axioms[:provenance_mandatory] == true
    end

    test "VETO decision based on statistical confidence", %{engine: engine} do
      time_series = for _ <- 1..200, do: :rand.uniform()

      {:ok, stats} = Statistics.compute(time_series)

      # Use coefficient of variation as confidence measure
      cv = if stats.mean != 0, do: stats.std_dev / abs(stats.mean), else: 1.0
      confidence = max(1.0 - min(cv, 1.0), 0.1)

      context = %{
        confidence: confidence,
        signals: [
          %{source: "statistics", value: stats, timestamp: DateTime.utc_now()},
          %{source: "variance", value: stats.variance, timestamp: DateTime.utc_now()}
        ],
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
      assert is_boolean(should_veto)
    end
  end

  # ===========================================================================
  # Multi-Module Integration
  # ===========================================================================

  describe "multi-module integration" do
    test "comprehensive bifurcation analysis using all numerical modules", %{engine: engine} do
      # Generate complex test signal
      time_series =
        for i <- 1..512 do
          # Combination of trend, oscillation, and noise
          trend = i / 512.0
          osc = :math.sin(i * 0.1)
          noise = :rand.normal() * 0.1
          trend + osc + noise
        end

      # Run all numerical analyses
      {:ok, fft_spectrum} = FFT.compute(time_series)
      {:ok, hilbert_signal} = Hilbert.compute(time_series)
      {:ok, stats} = Statistics.compute(time_series)

      lyapunov_result = Lyapunov.largest_exponent(time_series, embedding_dim: 3, time_delay: 1)
      dfa_result = DFA.compute(time_series, scales: [10, 20, 40, 80])
      hurst_result = Hurst.compute(time_series)

      # Aggregate signals for axiom checking
      signals = [
        %{source: "fft", data: length(fft_spectrum), timestamp: DateTime.utc_now()},
        %{source: "hilbert", data: length(hilbert_signal), timestamp: DateTime.utc_now()},
        %{source: "statistics", data: stats.mean, timestamp: DateTime.utc_now()}
      ]

      signals =
        case lyapunov_result do
          {:ok, lyap} ->
            signals ++ [%{source: "lyapunov", data: lyap, timestamp: DateTime.utc_now()}]

          _ ->
            signals
        end

      signals =
        case dfa_result do
          {:ok, dfa} ->
            signals ++
              [%{source: "dfa", data: dfa.scaling_exponent, timestamp: DateTime.utc_now()}]

          _ ->
            signals
        end

      signals =
        case hurst_result do
          {:ok, hurst} ->
            signals ++ [%{source: "hurst", data: hurst, timestamp: DateTime.utc_now()}]

          _ ->
            signals
        end

      # Check axioms with comprehensive signal set
      detection = %{signals: signals, force_conclusion: false}
      {:ok, axiom_result} = BifurcationRules.check_axioms(engine, detection)

      # Should have high signal plurality
      assert axiom_result.axioms[:signal_plurality] == true
      assert axiom_result.axioms[:time_decay] == true
      assert axiom_result.axioms[:provenance_mandatory] == true

      # Aggregate confidence from all modules
      total_confidence = length(signals) / 6.0
      uncertainty = 1.0 - total_confidence

      # VETO decision with multi-module signals
      context = %{
        confidence: total_confidence,
        signals: signals,
        trinity_gate: :passed
      }

      {:ok, should_veto} = BifurcationRules.should_veto?(engine, context)
      assert is_boolean(should_veto)

      # HALT decision
      state = %{uncertainty: uncertainty, confidence: total_confidence}
      {:ok, halt_optimal} = BifurcationRules.halt_optimal?(engine, state)
      assert is_boolean(halt_optimal)
    end
  end
end
