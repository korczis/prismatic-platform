defmodule AppAiDrift.Detection.DriftDetector do
  @moduledoc """
  Core drift detection engine implementing multivariate statistical analysis.

  Runs per-feature drift detection using multiple statistical tests
  (KS, Anderson-Darling, Cramer-von Mises, PSI, JS divergence) with
  Bonferroni correction across features and Fisher's method across tests.
  """

  use GenServer
  require Logger

  alias AppAiDrift.Detection.{BaselineManager, Signal, WindowManager}
  alias AppAiDrift.Features.Extractor
  alias AppAiDrift.Storage.DriftDetectionStore
  alias AppAiDrift.Core.DriftDetection
  alias AppAiDrift.Statistics.{KolmogorovSmirnov, AndersonDarling, CramerVonMises, Histogram}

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

  # Configuration - P0 HOTFIX: Make thresholds configurable with same defaults
  @window_size 1000
  @detection_threshold Application.compile_env(:app_ai_drift, :detection_threshold, 0.95)
  @significance_level Application.compile_env(:app_ai_drift, :significance_level, 0.05)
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
  Analyzes events for drift detection using multivariate per-feature analysis.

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
        # P0 HOTFIX: Remove dead algorithms (PSI/JS always return 0.0)
        algorithms: [:ks_test, :anderson_darling, :cramer_von_mises],
        significance_level: @significance_level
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
    # Extract rich features for metadata
    features = Extractor.extract_features(events)

    # Extract per-feature value vectors from current events
    current_feature_vectors = Signal.extract_feature_vectors(events)

    # Extract per-feature baseline distributions
    baseline_feature_distributions = get_baseline_features(baseline)

    # Find common features between current and baseline
    common_features =
      MapSet.intersection(
        MapSet.new(Map.keys(current_feature_vectors)),
        MapSet.new(Map.keys(baseline_feature_distributions))
      )
      |> MapSet.to_list()

    num_features = max(length(common_features), 1)

    # Bonferroni-corrected significance level per feature
    corrected_alpha = config.significance_level / num_features

    # Run statistical tests per feature
    per_feature_results =
      Enum.map(common_features, fn feature ->
        current_values = Map.fetch!(current_feature_vectors, feature)
        baseline_values = Map.fetch!(baseline_feature_distributions, feature)

        # Run all algorithms on this feature
        algorithm_results =
          Enum.map(config.algorithms, fn algorithm ->
            result =
              run_algorithm(algorithm, current_values, baseline_values, corrected_alpha)

            {algorithm, result}
          end)

        {feature, algorithm_results}
      end)

    aggregate_multivariate_detections(per_feature_results, config, features)
  end

  defp get_baseline_features(%{distribution: %{"features" => features}}) when is_map(features) do
    Map.new(features, fn {key, values} ->
      {String.to_atom(key), values}
    end)
  end

  defp get_baseline_features(%{distribution: %{"values" => values}}) when is_list(values) do
    # Single-feature fallback: treat as :value feature
    %{value: values}
  end

  defp get_baseline_features(_baseline) do
    %{}
  end

  defp run_algorithm(:ks_test, current_values, baseline_values, significance_level) do
    case KolmogorovSmirnov.test(baseline_values, current_values,
           significance_level: significance_level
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

  defp run_algorithm(:anderson_darling, current_values, baseline_values, significance_level) do
    case AndersonDarling.test(baseline_values, current_values,
           significance_level: significance_level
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

  defp run_algorithm(:cramer_von_mises, current_values, baseline_values, significance_level) do
    case CramerVonMises.test(baseline_values, current_values,
           significance_level: significance_level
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
        Logger.warning("Cramer-von Mises test failed: #{inspect(reason)}")
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_algorithm(:psi, current_values, baseline_values, _significance_level) do
    if length(baseline_values) < 10 or length(current_values) < 10 do
      %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    else
      baseline_sorted = Enum.sort(baseline_values)
      current_sorted = Enum.sort(current_values)

      {baseline_props, current_props} =
        Histogram.build_aligned_quantile_bins(baseline_sorted, current_sorted)

      psi_value = Histogram.calculate_psi(baseline_props, current_props)

      %{
        score: psi_value,
        drift: psi_value > 0.25,
        p_value: psi_to_p_value(psi_value),
        confidence: min(psi_value / 0.25, 1.0),
        severity: psi_severity(psi_value)
      }
    end
  end

  defp run_algorithm(:js_divergence, current_values, baseline_values, _significance_level) do
    if length(baseline_values) < 10 or length(current_values) < 10 do
      %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    else
      {baseline_props, current_props} =
        Histogram.align_histograms(baseline_values, current_values)

      jsd_value = Histogram.calculate_js_divergence(baseline_props, current_props)

      # Normalize to [0, 1] (max JSD = ln(2) ≈ 0.693)
      normalized = jsd_value / :math.log(2)

      %{
        score: jsd_value,
        drift: normalized > 0.1,
        p_value: jsd_to_p_value(normalized),
        confidence: min(normalized, 1.0),
        normalized: normalized
      }
    end
  end

  defp run_algorithm(_, _current, _baseline, _significance_level) do
    %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
  end

  defp aggregate_multivariate_detections(per_feature_results, config, _features) do
    # P0 HOTFIX: Remove dead weights (PSI/JS always return 0.0)
    # Redistributed weights sum to 1.0: 0.33 + 0.37 + 0.30 = 1.00
    weights = %{
      ks_test: 0.33,
      anderson_darling: 0.37,
      cramer_von_mises: 0.30
    }

    # Collect all p-values across features and tests
    all_p_values =
      per_feature_results
      |> Enum.flat_map(fn {_feature, algo_results} ->
        algo_results
        |> Enum.filter(fn {alg, _} ->
          alg in [:ks_test, :anderson_darling, :cramer_von_mises]
        end)
        |> Enum.map(fn {_, r} -> Map.get(r, :p_value, 1.0) end)
      end)

    # Fisher's combined p-value across ALL feature-test combinations
    combined_p_value =
      if length(all_p_values) > 0 do
        calculate_fisher_combined_p_value(all_p_values)
      else
        1.0
      end

    # Per-feature drift summary
    feature_drift_map =
      Map.new(per_feature_results, fn {feature, algo_results} ->
        feature_p_values =
          algo_results
          |> Enum.filter(fn {alg, _} ->
            alg in [:ks_test, :anderson_darling, :cramer_von_mises]
          end)
          |> Enum.map(fn {_, r} -> Map.get(r, :p_value, 1.0) end)

        feature_drift =
          if length(feature_p_values) > 0 do
            feature_combined_p = calculate_fisher_combined_p_value(feature_p_values)
            feature_combined_p < config.significance_level
          else
            false
          end

        {feature, %{drift_detected: feature_drift, algorithms: Map.new(algo_results)}}
      end)

    # Weighted confidence across all features
    weighted_confidence =
      per_feature_results
      |> Enum.flat_map(fn {_feature, algo_results} ->
        Enum.map(algo_results, fn {algorithm, result} ->
          weight = Map.get(weights, algorithm, 0.0)
          confidence = Map.get(result, :confidence, 0.0)
          weight * confidence
        end)
      end)
      |> Enum.sum()
      |> Kernel./(max(length(per_feature_results), 1))

    # Drift decision: Fisher's combined p-value is the primary criterion
    num_features_drifting =
      feature_drift_map
      |> Map.values()
      |> Enum.count(& &1.drift_detected)

    drift_detected =
      combined_p_value < config.significance_level or
        weighted_confidence > config.detection_threshold or
        num_features_drifting > 0

    %{
      drift_detected: drift_detected,
      drift_type: determine_drift_type(per_feature_results),
      confidence: weighted_confidence,
      combined_p_value: combined_p_value,
      metrics: feature_drift_map,
      timestamp: DateTime.utc_now(),
      ensemble_details: %{
        fisher_p_value: combined_p_value,
        individual_p_values: all_p_values,
        features_tested: length(per_feature_results),
        features_drifting: num_features_drifting
      }
    }
  end

  defp calculate_fisher_combined_p_value(p_values) do
    chi_squared =
      p_values
      |> Enum.map(fn p ->
        safe_p = max(p, 1.0e-10)
        -2.0 * :math.log(safe_p)
      end)
      |> Enum.sum()

    df = 2 * length(p_values)
    chi_squared_p_value(chi_squared, df)
  end

  defp chi_squared_p_value(x, df) do
    if x <= 0 do
      1.0
    else
      z = :math.pow(x / df, 1.0 / 3.0) - (1.0 - 2.0 / (9.0 * df))
      z = z / :math.sqrt(2.0 / (9.0 * df))
      0.5 * (1.0 + :math.erf(-z / :math.sqrt(2)))
    end
  end

  defp determine_drift_type(per_feature_results) do
    drifting_features =
      per_feature_results
      |> Enum.filter(fn {_feature, algo_results} ->
        Enum.any?(algo_results, fn {_, r} -> r.drift end)
      end)
      |> Enum.map(fn {feature, _} -> feature end)

    case drifting_features do
      [] -> :none
      [single] -> single
      _multiple -> :multivariate
    end
  end

  defp psi_to_p_value(psi) do
    cond do
      psi < 0.1 -> 0.5
      psi < 0.25 -> 0.1
      psi < 0.5 -> 0.01
      true -> 0.001
    end
  end

  defp jsd_to_p_value(normalized_jsd) do
    cond do
      normalized_jsd < 0.05 -> 0.5
      normalized_jsd < 0.1 -> 0.1
      normalized_jsd < 0.2 -> 0.01
      true -> 0.001
    end
  end

  defp psi_severity(psi) when psi < 0.1, do: :negligible
  defp psi_severity(psi) when psi < 0.25, do: :moderate
  defp psi_severity(_), do: :significant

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
    try do
      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:drift_detected, Map.put(drift_result, :system_id, system_id)}
      )

      metrics = %{
        combined_p_value: drift_result.combined_p_value,
        confidence: drift_result.confidence,
        features_drifting: get_in(drift_result, [:ensemble_details, :features_drifting]) || 0
      }

      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:metrics:#{tenant_id}",
        {:drift_metrics_updated, metrics}
      )

      Logger.info("Broadcast drift event for system #{system_id}, tenant #{tenant_id}")
    rescue
      ArgumentError ->
        Logger.debug(
          "PubSub not available, skipping drift event broadcast for #{system_id}/#{tenant_id}"
        )
    end
  end
end

defmodule AppAiDrift.Detection.Algorithms do
  @moduledoc """
  Statistical algorithms for drift detection.

  NOTE: The primary detection pipeline in DriftDetector now uses the proper
  statistical test modules (KolmogorovSmirnov, AndersonDarling, CramerVonMises)
  and Histogram-based PSI/JS divergence directly.

  These functions are retained for any direct callers.
  """

  alias AppAiDrift.Statistics.Histogram

  @doc """
  Kolmogorov-Smirnov test for distribution comparison.
  """
  def kolmogorov_smirnov(current, baseline) do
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
  def population_stability_index(current_features, baseline) do
    current_values = extract_values(current_features)
    baseline_values = extract_values(baseline)

    psi =
      if length(current_values) >= 10 and length(baseline_values) >= 10 do
        {bp, cp} =
          Histogram.build_aligned_quantile_bins(
            Enum.sort(baseline_values),
            Enum.sort(current_values)
          )

        Histogram.calculate_psi(bp, cp)
      else
        0.0
      end

    %{
      score: psi,
      drift: psi > 0.25,
      severity: psi_severity(psi)
    }
  end

  @doc """
  Jensen-Shannon divergence for probability distributions.
  """
  def jensen_shannon_divergence(current_features, baseline) do
    current_values = extract_values(current_features)
    baseline_values = extract_values(baseline)

    divergence =
      if length(current_values) >= 10 and length(baseline_values) >= 10 do
        {bp, cp} = Histogram.align_histograms(baseline_values, current_values)
        Histogram.calculate_js_divergence(bp, cp)
      else
        0.0
      end

    %{
      score: divergence,
      drift: divergence > 0.1,
      normalized: divergence
    }
  end

  defp extract_values(%{distribution: %{"values" => values}}) when is_list(values), do: values
  defp extract_values(%{values: values}) when is_list(values), do: values

  defp extract_values(%{statistical: %{mean: mean}}) when is_number(mean) do
    # Generate synthetic sample from statistical features for comparison
    [mean]
  end

  defp extract_values(_), do: []

  defp calculate_distribution_difference(current, baseline) do
    current_values = extract_values(current)
    baseline_values = extract_values(baseline)

    if length(current_values) >= 2 and length(baseline_values) >= 2 do
      case AppAiDrift.Statistics.KolmogorovSmirnov.test(baseline_values, current_values) do
        {:ok, result} -> result.statistic
        _ -> 0.0
      end
    else
      0.0
    end
  end

  defp psi_severity(psi) when psi < 0.1, do: :negligible
  defp psi_severity(psi) when psi < 0.25, do: :moderate
  defp psi_severity(_), do: :significant
end

defmodule AppAiDrift.Detection.WindowManager do
  @moduledoc """
  Manages sliding windows for real-time drift detection.
  """

  def new do
    %{}
  end
end
