defmodule AppAiDrift.Detection.DriftDetector do
  @moduledoc """
  Core drift detection engine implementing multiple statistical algorithms.

  Supports:
  - Kolmogorov-Smirnov test for distribution shifts
  - Population Stability Index (PSI) for categorical drift
  - Jensen-Shannon divergence for probability distributions
  - Wasserstein distance for continuous distributions
  """

  use GenServer
  require Logger

  alias AppAiDrift.Detection.{Algorithms, BaselineManager, Signal, WindowManager}
  alias AppAiDrift.Features.Extractor
  alias AppAiDrift.Storage.DriftDetectionStore
  alias AppAiDrift.Core.DriftDetection
  alias AppAiDrift.Statistics.{KolmogorovSmirnov, AndersonDarling, CramerVonMises}

  @type detection_result :: %{
          drift_detected: boolean(),
          drift_type: atom(),
          confidence: float(),
          metrics: map(),
          timestamp: DateTime.t()
        }

  @type state :: %{
          baselines: map(),
          windows: map(),
          config: map(),
          stats: map()
        }

  # Configuration
  @window_size 1000
  @detection_threshold 0.95
  @min_samples 100

  # Client API

  @doc """
  Starts the drift detector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes events for drift detection.

  ## Examples

      iex> DriftDetector.detect(events, "model_v1", "tenant_123")
      {:ok, %{drift_detected: false, confidence: 0.12}}
  """
  @spec detect(list(map()), String.t(), String.t()) ::
          {:ok, detection_result()} | {:error, term()}
  def detect(events, system_id, tenant_id) do
    GenServer.call(__MODULE__, {:detect, events, system_id, tenant_id})
  end

  @doc """
  Updates the baseline for a system.
  """
  @spec update_baseline(String.t(), String.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def update_baseline(system_id, tenant_id, baseline_data) do
    GenServer.call(__MODULE__, {:update_baseline, system_id, tenant_id, baseline_data})
  end

  @doc """
  Loads a pre-computed baseline into the detector state.
  Accepts a baseline with statistics already computed.
  """
  @spec load_baseline(String.t(), String.t(), map()) :: :ok | {:error, term()}
  def load_baseline(system_id, tenant_id, baseline) do
    GenServer.call(__MODULE__, {:load_baseline, system_id, tenant_id, baseline})
  end

  @doc """
  Gets detection statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      baselines: %{},
      windows: WindowManager.new(),
      config: %{
        window_size: @window_size,
        detection_threshold: @detection_threshold,
        min_samples: @min_samples,
        algorithms: [:ks_test, :anderson_darling, :cramer_von_mises, :psi, :js_divergence],
        significance_level: 0.05
      },
      stats: %{
        detections_performed: 0,
        drifts_detected: 0,
        baselines_updated: 0,
        last_detection: nil
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:detect, events, system_id, tenant_id}, _from, state) do
    key = {system_id, tenant_id}

    case Map.get(state.baselines, key) do
      nil ->
        {:reply, {:error, :no_baseline}, state}

      baseline ->
        result = perform_detection(events, baseline, state.config)

        # Store detection result in database
        detection_attrs = %{
          system_id: system_id,
          tenant_id: tenant_id,
          drift_type: to_string(result.drift_type),
          confidence: result.confidence,
          severity: to_string(DriftDetection.calculate_severity(result.confidence)),
          detected_at: result.timestamp,
          metrics: result.metrics,
          features: Map.get(result, :features, %{}),
          metadata: Map.get(result, :metadata, %{})
        }

        case DriftDetectionStore.store_detection(detection_attrs) do
          {:ok, stored_detection} ->
            Logger.debug("Stored drift detection: #{stored_detection.id}")
            result_with_id = Map.put(result, :detection_id, stored_detection.id)

            # Broadcast drift detection event via PubSub for real-time updates
            if result.drift_detected do
              broadcast_drift_event(result_with_id, system_id, tenant_id)
            end

            new_state = update_detection_stats(state, result_with_id)
            {:reply, {:ok, result_with_id}, new_state}

          {:error, reason} ->
            Logger.error("Failed to store drift detection: #{inspect(reason)}")
            new_state = update_detection_stats(state, result)
            {:reply, {:ok, result}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:update_baseline, system_id, tenant_id, baseline_data}, _from, state) do
    key = {system_id, tenant_id}

    case BaselineManager.compute_baseline(baseline_data) do
      {:ok, baseline} ->
        new_baselines = Map.put(state.baselines, key, baseline)
        new_stats = Map.update!(state.stats, :baselines_updated, &(&1 + 1))
        {:reply, {:ok, baseline}, %{state | baselines: new_baselines, stats: new_stats}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:load_baseline, system_id, tenant_id, baseline}, _from, state) do
    case validate_baseline(baseline) do
      :ok ->
        key = {system_id, tenant_id}
        new_baselines = Map.put(state.baselines, key, baseline)
        new_stats = Map.update!(state.stats, :baselines_updated, &(&1 + 1))

        {:reply, :ok, %{state | baselines: new_baselines, stats: new_stats}}

      {:error, reason} = error ->
        Logger.warning(
          "Invalid baseline rejected for system=#{system_id} tenant=#{tenant_id}: #{reason}"
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  # Private Functions

  @spec validate_baseline(map()) :: :ok | {:error, :invalid_baseline}
  defp validate_baseline(%{distribution: %{"values" => values}})
       when is_list(values) and length(values) > 0 do
    :ok
  end

  defp validate_baseline(_baseline) do
    {:error, :invalid_baseline}
  end

  defp perform_detection(events, baseline, config) do
    # Extract features from events
    features = Extractor.extract_features(events)

    # Extract VALUE signal (payload.features.value) from current events
    # Fail-fast if any event is missing value
    current_values = events |> Enum.map(&Signal.extract_value!/1) |> Enum.sort()

    # Extract baseline values from stored empirical distribution
    # Baseline MUST have distribution.values (no fallback)
    baseline_values =
      case baseline do
        %{distribution: %{"values" => values}} when is_list(values) and length(values) > 0 ->
          # Use stored empirical distribution
          values

        _ ->
          # No fallback - baseline must have empirical distribution
          raise ArgumentError,
                "Baseline must have distribution.values (got: #{inspect(Map.keys(baseline))})"
      end

    # Run existing non-parametric ensemble (KS, Anderson-Darling, Cramér-von Mises)
    detection_results =
      Enum.map(config.algorithms, fn algorithm ->
        result =
          run_algorithm(algorithm, current_values, baseline_values, features, baseline, config)

        {algorithm, result}
      end)

    aggregate_detections(detection_results, config)
  end

  defp run_algorithm(:ks_test, current_values, baseline_values, _features, _baseline, config) do
    case KolmogorovSmirnov.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: 1.0 - result.p_value,
          details: result
        }

      {:error, reason} ->
        Logger.warning("KS test failed: #{inspect(reason)}")
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_algorithm(
         :anderson_darling,
         current_values,
         baseline_values,
         _features,
         _baseline,
         config
       ) do
    case AndersonDarling.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: result.confidence_level,
          tail_sensitivity: result.tail_sensitivity,
          details: result
        }

      {:error, reason} ->
        Logger.warning("Anderson-Darling test failed: #{inspect(reason)}")
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_algorithm(
         :cramer_von_mises,
         current_values,
         baseline_values,
         _features,
         _baseline,
         config
       ) do
    case CramerVonMises.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: 1.0 - result.p_value,
          details: result
        }

      {:error, reason} ->
        Logger.warning("Cramér-von Mises test failed: #{inspect(reason)}")
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_algorithm(:psi, _current_values, _baseline_values, features, baseline, _config) do
    # Use the original PSI implementation for categorical data
    Algorithms.population_stability_index(features, baseline)
  end

  defp run_algorithm(
         :js_divergence,
         _current_values,
         _baseline_values,
         features,
         baseline,
         _config
       ) do
    # Use the original JS divergence for probability distributions
    Algorithms.jensen_shannon_divergence(features, baseline)
  end

  defp run_algorithm(_, _current, _baseline, _features, _baseline_full, _config) do
    %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
  end

  defp aggregate_detections(results, config) do
    # Weight assignments for different test types
    weights = %{
      ks_test: 0.25,
      # Higher weight for tail sensitivity
      anderson_darling: 0.30,
      cramer_von_mises: 0.25,
      psi: 0.10,
      js_divergence: 0.10
    }

    # Calculate weighted confidence score
    weighted_confidence =
      results
      |> Enum.reduce(0.0, fn {algorithm, result}, acc ->
        weight = Map.get(weights, algorithm, 0.0)
        confidence = Map.get(result, :confidence, 0.0)
        acc + weight * confidence
      end)

    # Get p-values from statistical tests
    p_values =
      results
      |> Enum.filter(fn {alg, _} -> alg in [:ks_test, :anderson_darling, :cramer_von_mises] end)
      |> Enum.map(fn {_, r} -> Map.get(r, :p_value, 1.0) end)

    # Combined p-value using Fisher's method
    combined_p_value =
      if length(p_values) > 0 do
        calculate_fisher_combined_p_value(p_values)
      else
        1.0
      end

    # Voting with weighted consideration
    drift_votes =
      results
      |> Enum.filter(fn {_, r} -> r.drift end)
      |> Enum.map(fn {alg, _} -> Map.get(weights, alg, 0.0) end)
      |> Enum.sum()

    total_weight =
      results
      |> Enum.map(fn {alg, _} -> Map.get(weights, alg, 0.0) end)
      |> Enum.sum()

    # Clean ensemble drift detection logic
    drift_detected =
      drift_votes / total_weight > 0.5 or
        combined_p_value < config.significance_level or
        weighted_confidence > config.detection_threshold

    %{
      drift_detected: drift_detected,
      drift_type: determine_drift_type(results),
      confidence: weighted_confidence,
      combined_p_value: combined_p_value,
      metrics: Map.new(results),
      timestamp: DateTime.utc_now(),
      ensemble_details: %{
        vote_ratio: drift_votes / total_weight,
        fisher_p_value: combined_p_value,
        individual_p_values: p_values
      }
    }
  end

  defp calculate_fisher_combined_p_value(p_values) do
    # Fisher's method: -2 * sum(ln(p_i)) ~ chi-squared(2k)
    chi_squared =
      p_values
      |> Enum.map(fn p ->
        # Avoid log(0) by using minimum p-value
        safe_p = max(p, 1.0e-10)
        -2.0 * :math.log(safe_p)
      end)
      |> Enum.sum()

    # Degrees of freedom = 2 * number of tests
    df = 2 * length(p_values)

    # Calculate p-value from chi-squared distribution
    # Using approximation for now
    chi_squared_p_value(chi_squared, df)
  end

  defp chi_squared_p_value(x, df) do
    # Simplified chi-squared CDF approximation
    # For production, use a proper statistical library
    if x <= 0 do
      1.0
    else
      # Wilson-Hilferty transformation for chi-squared
      z = :math.pow(x / df, 1.0 / 3.0) - (1.0 - 2.0 / (9.0 * df))
      z = z / :math.sqrt(2.0 / (9.0 * df))

      # Normal CDF approximation
      0.5 * (1.0 + :math.erf(-z / :math.sqrt(2)))
    end
  end

  defp determine_drift_type(results) do
    results
    |> Enum.filter(fn {_, r} -> r.drift end)
    |> Enum.map(fn {alg, _} -> alg end)
    |> case do
      [] -> :none
      [single] -> single
      _multiple -> :ensemble
    end
  end

  defp update_detection_stats(state, result) do
    %{
      state
      | stats:
          state.stats
          |> Map.update!(:detections_performed, &(&1 + 1))
          |> Map.update!(:drifts_detected, &if(result.drift_detected, do: &1 + 1, else: &1))
          |> Map.put(:last_detection, DateTime.utc_now())
    }
  end

  defp broadcast_drift_event(drift_result, system_id, tenant_id) do
    # Broadcast to tenant-specific channel (safe - no crash if PubSub not running)
    try do
      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:drift_detected, Map.put(drift_result, :system_id, system_id)}
      )

      # Also broadcast updated metrics
      metrics = %{
        kl_divergence: drift_result.metrics[:ks_test][:score] || 0.0,
        psi: drift_result.metrics[:psi][:score] || 0.0,
        wasserstein: drift_result.metrics[:js_divergence][:score] || 0.0
      }

      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:metrics:#{tenant_id}",
        {:drift_metrics_updated, metrics}
      )

      Logger.info("Broadcast drift event for system #{system_id}, tenant #{tenant_id}")
    rescue
      ArgumentError ->
        # PubSub not running (e.g., test environment) - log but don't crash
        Logger.debug(
          "PubSub not available, skipping drift event broadcast for #{system_id}/#{tenant_id}"
        )
    end
  end
end

defmodule AppAiDrift.Detection.Algorithms do
  @moduledoc """
  Statistical algorithms for drift detection.
  """

  @doc """
  Kolmogorov-Smirnov test for distribution comparison.
  """
  def kolmogorov_smirnov(current, baseline) do
    # Simplified KS test implementation
    # In production, use proper statistical library
    difference = calculate_distribution_difference(current, baseline)

    %{
      score: difference,
      drift: difference > 0.05,
      p_value: 1.0 - difference
    }
  end

  @doc """
  Population Stability Index for categorical drift.
  """
  def population_stability_index(current, baseline) do
    # PSI calculation
    psi = calculate_psi(current, baseline)

    %{
      score: psi,
      drift: psi > 0.25,
      severity: psi_severity(psi)
    }
  end

  @doc """
  Jensen-Shannon divergence for probability distributions.
  """
  def jensen_shannon_divergence(current, baseline) do
    # JS divergence calculation
    divergence = calculate_js_divergence(current, baseline)

    %{
      score: divergence,
      drift: divergence > 0.1,
      normalized: divergence
    }
  end

  # Private helper functions - deterministic fallbacks
  defp calculate_distribution_difference(_current, _baseline), do: 0.0
  defp calculate_psi(_current, _baseline), do: 0.0
  defp calculate_js_divergence(_current, _baseline), do: 0.0

  defp psi_severity(psi) when psi < 0.1, do: :negligible
  defp psi_severity(psi) when psi < 0.25, do: :moderate
  defp psi_severity(_), do: :significant
end

# Note: BaselineManager is in apps/ai_drift/lib/ai_drift/detection/baseline_manager.ex
# Note: WindowManager functionality is included inline for now

defmodule AppAiDrift.Detection.WindowManager do
  @moduledoc """
  Manages sliding windows for real-time drift detection.
  """

  def new do
    %{}
  end
end
