defmodule PrismaticBifurcation.Infrastructure.RealtimeValidator do
  @moduledoc """
  Real-time Validation Layer for Bifurcation Detection.

  Provides continuous validation of detection results with:
  - Input data quality validation
  - Detection consistency checks
  - Cross-detector validation
  - Temporal coherence verification
  - Statistical anomaly detection

  ## Architecture

  The validator operates as a GenServer that can be started as
  part of a supervision tree for production deployments.

  ## Validation Levels

  - **L1 - Input Validation**: Data quality, format, completeness
  - **L2 - Detection Validation**: Result consistency, confidence bounds
  - **L3 - Cross-Validation**: Multi-detector agreement
  - **L4 - Temporal Validation**: Historical coherence

  ## Examples

      # Start validator
      {:ok, pid} = RealtimeValidator.start_link(name: :bifurcation_validator)

      # Validate detection result
      {:ok, validated} = RealtimeValidator.validate(result, level: :l3)

      # Get validation statistics
      stats = RealtimeValidator.get_stats()

  """

  use GenServer
  require Logger

  alias PrismaticBifurcation.Types
  alias PrismaticBifurcation.Detection

  @typedoc "Validation level"
  @type validation_level :: :l1 | :l2 | :l3 | :l4

  @typedoc "Validation result"
  @type validation_result :: %{
          valid: boolean(),
          level: validation_level(),
          issues: [map()],
          warnings: [map()],
          confidence: float(),
          validation_time_us: non_neg_integer()
        }

  @typedoc "Validator state"
  @type state :: %{
          validation_count: non_neg_integer(),
          valid_count: non_neg_integer(),
          invalid_count: non_neg_integer(),
          issue_histogram: map(),
          recent_validations: [map()],
          config: map()
        }

  # Default configuration
  @default_config %{
    max_recent_validations: 1000,
    confidence_threshold: 0.3,
    consistency_threshold: 0.8,
    temporal_window_seconds: 300,
    enable_cross_validation: true,
    enable_anomaly_detection: true
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the real-time validator GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:config` - Custom configuration map

  ## Examples

      # Start with default configuration
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :test_validator_1)
      iex> is_pid(pid)
      true
      iex> GenServer.stop(pid)
      :ok

      # Start with custom configuration
      iex> config = %{confidence_threshold: 0.5, enable_cross_validation: false}
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :test_validator_2, config: config)
      iex> is_pid(pid)
      true
      iex> GenServer.stop(pid)
      :ok

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    config = Keyword.get(opts, :config, @default_config)
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Validate a detection result.

  ## Options

  - `:level` - Validation level (:l1, :l2, :l3, :l4)
  - `:historical_data` - Previous detections for temporal validation
  - `:cross_detectors` - Other detector results for cross-validation

  ## Validation Levels

  - **L1 - Input Validation**: Data quality, format, completeness
  - **L2 - Detection Validation**: Result consistency, confidence bounds
  - **L3 - Cross-Validation**: Multi-detector agreement
  - **L4 - Temporal Validation**: Historical coherence

  ## Examples

      # L1 validation - basic input checks
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :validate_test_1)
      iex> detection = %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{eigenvalues: [0.0, 1.0]}}
      iex> {:ok, result} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(detection, server: pid, level: :l1)
      iex> result.valid
      true
      iex> result.level
      :l1
      iex> GenServer.stop(pid)
      :ok

      # L2 validation - detection consistency
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :validate_test_2)
      iex> detection = %{bifurcation_type: :saddle_node, confidence: 0.7, evidence: %{eigenvalue: 0.0}}
      iex> {:ok, result} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(detection, server: pid, level: :l2)
      iex> result.level
      :l2
      iex> GenServer.stop(pid)
      :ok

      # Validation with missing fields fails
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :validate_test_3)
      iex> incomplete = %{bifurcation_type: :hopf}
      iex> {:ok, result} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(incomplete, server: pid, level: :l1)
      iex> result.valid
      false
      iex> Enum.any?(result.issues, fn i -> i.type == :missing_fields end)
      true
      iex> GenServer.stop(pid)
      :ok

      # Invalid confidence range detection
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :validate_test_4)
      iex> bad_conf = %{bifurcation_type: :hopf, confidence: 1.5, evidence: %{}}
      iex> {:ok, result} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(bad_conf, server: pid, level: :l1)
      iex> result.valid
      false
      iex> GenServer.stop(pid)
      :ok

  """
  @spec validate(map(), keyword()) :: {:ok, validation_result()} | {:error, term()}
  def validate(detection_result, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    level = Keyword.get(opts, :level, :l2)
    GenServer.call(server, {:validate, detection_result, level, opts})
  end

  @doc """
  Validate a batch of detection results.

  More efficient than individual validation for processing
  multiple results at once. Useful for real-time systems that
  accumulate detections and need periodic bulk validation.

  ## Options

  - `:level` - Validation level (:l1, :l2, :l3, :l4)
  - `:server` - Validator server name

  ## Examples

      # Batch validation of multiple detections
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :batch_test_1)
      iex> detections = [
      ...>   %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
      ...>   %{bifurcation_type: :saddle_node, confidence: 0.7, evidence: %{}},
      ...>   %{bifurcation_type: :none, confidence: 0.9, evidence: %{}}
      ...> ]
      iex> {:ok, results} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate_batch(detections, server: pid, level: :l1)
      iex> length(results)
      3
      iex> Enum.all?(results, fn r -> is_map(r) and Map.has_key?(r, :valid) end)
      true
      iex> GenServer.stop(pid)
      :ok

      # Batch with mixed valid/invalid detections
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :batch_test_2)
      iex> mixed = [
      ...>   %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
      ...>   %{bifurcation_type: :invalid_type, confidence: 0.5, evidence: %{}}
      ...> ]
      iex> {:ok, results} = PrismaticBifurcation.Infrastructure.RealtimeValidator.validate_batch(mixed, server: pid, level: :l1)
      iex> Enum.count(results, fn r -> r.valid end)
      1
      iex> GenServer.stop(pid)
      :ok

  """
  @spec validate_batch([map()], keyword()) :: {:ok, [validation_result()]} | {:error, term()}
  def validate_batch(detection_results, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    level = Keyword.get(opts, :level, :l2)
    GenServer.call(server, {:validate_batch, detection_results, level, opts})
  end

  @doc """
  Get validation statistics.

  Returns aggregate statistics about validation performance
  and common issues, including total validations, validity rate,
  and issue histogram.

  ## Statistics Fields

  - `:total_validations` - Total number of validations performed
  - `:valid_count` - Number of successful validations
  - `:invalid_count` - Number of failed validations
  - `:validity_rate` - Ratio of valid to total (0.0 to 1.0)
  - `:issue_histogram` - Map of issue types to occurrence counts
  - `:recent_validation_count` - Size of recent validation buffer
  - `:config` - Current validator configuration

  ## Examples

      # Get stats after some validations
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :stats_test_1)
      iex> PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}}, server: pid)
      iex> PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(%{bifurcation_type: :invalid, confidence: 0.5, evidence: %{}}, server: pid)
      iex> stats = PrismaticBifurcation.Infrastructure.RealtimeValidator.get_stats(server: pid)
      iex> stats.total_validations
      2
      iex> stats.valid_count >= 0 and stats.invalid_count >= 0
      true
      iex> is_float(stats.validity_rate)
      true
      iex> GenServer.stop(pid)
      :ok

      # Initial stats should be zero
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :stats_test_2)
      iex> stats = PrismaticBifurcation.Infrastructure.RealtimeValidator.get_stats(server: pid)
      iex> stats.total_validations
      0
      iex> stats.validity_rate
      0.0
      iex> GenServer.stop(pid)
      :ok

  """
  @spec get_stats(keyword()) :: map()
  def get_stats(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :get_stats)
  end

  @doc """
  Reset validation statistics.

  Clears all accumulated statistics including validation counts,
  issue histogram, and recent validations buffer. Configuration
  is preserved.

  ## Examples

      # Reset after accumulating stats
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :reset_test_1)
      iex> PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}}, server: pid)
      iex> PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.9, evidence: %{}}, server: pid)
      iex> stats_before = PrismaticBifurcation.Infrastructure.RealtimeValidator.get_stats(server: pid)
      iex> stats_before.total_validations
      2
      iex> :ok = PrismaticBifurcation.Infrastructure.RealtimeValidator.reset_stats(server: pid)
      iex> stats_after = PrismaticBifurcation.Infrastructure.RealtimeValidator.get_stats(server: pid)
      iex> stats_after.total_validations
      0
      iex> GenServer.stop(pid)
      :ok

  """
  @spec reset_stats(keyword()) :: :ok
  def reset_stats(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :reset_stats)
  end

  @doc """
  Register a validation callback.

  Callbacks are invoked after each validation with the result.
  Useful for logging, metrics collection, or alerting. Callbacks
  are executed in try/rescue blocks to prevent failures from
  affecting validation.

  ## Callback Signature

  The callback receives a validation result map with fields:
  - `:valid` - boolean indicating validation success
  - `:level` - validation level used
  - `:issues` - list of validation issues
  - `:warnings` - list of warnings
  - `:confidence` - validation confidence score
  - `:validation_time_us` - time taken in microseconds

  ## Examples

      # Register a callback to track validations
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.RealtimeValidator.start_link(name: :callback_test_1)
      iex> test_pid = self()
      iex> callback = fn result -> send(test_pid, {:validation, result.valid}) end
      iex> :ok = PrismaticBifurcation.Infrastructure.RealtimeValidator.register_callback(callback, server: pid)
      iex> PrismaticBifurcation.Infrastructure.RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}}, server: pid)
      iex> receive do {:validation, valid} -> valid after 1000 -> :timeout end
      true
      iex> GenServer.stop(pid)
      :ok

  """
  @spec register_callback(function(), keyword()) :: :ok
  def register_callback(callback_fn, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:register_callback, callback_fn})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(config) do
    state = %{
      validation_count: 0,
      valid_count: 0,
      invalid_count: 0,
      issue_histogram: %{},
      recent_validations: [],
      config: Map.merge(@default_config, config),
      callbacks: []
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:validate, detection_result, level, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    {result, new_state} = perform_validation(detection_result, level, opts, state)

    end_time = System.monotonic_time(:microsecond)
    result = Map.put(result, :validation_time_us, end_time - start_time)

    # Invoke callbacks
    Enum.each(state.callbacks, fn callback ->
      try do
        callback.(result)
      rescue
        _ -> :ok
      end
    end)

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:validate_batch, detection_results, level, opts}, _from, state) do
    {results, new_state} =
      Enum.reduce(detection_results, {[], state}, fn result, {acc, st} ->
        start_time = System.monotonic_time(:microsecond)
        {validated, updated_state} = perform_validation(result, level, opts, st)
        end_time = System.monotonic_time(:microsecond)

        validated = Map.put(validated, :validation_time_us, end_time - start_time)
        {[validated | acc], updated_state}
      end)

    {:reply, {:ok, Enum.reverse(results)}, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_validations: state.validation_count,
      valid_count: state.valid_count,
      invalid_count: state.invalid_count,
      validity_rate:
        if(state.validation_count > 0,
          do: state.valid_count / state.validation_count,
          else: 0.0
        ),
      issue_histogram: state.issue_histogram,
      recent_validation_count: length(state.recent_validations),
      config: state.config
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    new_state = %{
      state
      | validation_count: 0,
        valid_count: 0,
        invalid_count: 0,
        issue_histogram: %{},
        recent_validations: []
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:register_callback, callback_fn}, _from, state) do
    new_state = %{state | callbacks: [callback_fn | state.callbacks]}
    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Implementation - Validation
  # ============================================================================

  defp perform_validation(detection_result, level, opts, state) do
    issues = []
    warnings = []

    # L1: Input validation
    {l1_issues, l1_warnings} = validate_input(detection_result)
    issues = issues ++ l1_issues
    warnings = warnings ++ l1_warnings

    # L2: Detection validation (if level >= :l2)
    {l2_issues, l2_warnings} =
      if level in [:l2, :l3, :l4] do
        validate_detection(detection_result, state.config)
      else
        {[], []}
      end

    issues = issues ++ l2_issues
    warnings = warnings ++ l2_warnings

    # L3: Cross-validation (if level >= :l3)
    {l3_issues, l3_warnings} =
      if level in [:l3, :l4] and state.config.enable_cross_validation do
        historical = Keyword.get(opts, :historical_data, state.recent_validations)
        cross_validate(detection_result, historical, state.config)
      else
        {[], []}
      end

    issues = issues ++ l3_issues
    warnings = warnings ++ l3_warnings

    # L4: Temporal validation
    {l4_issues, l4_warnings} =
      if level == :l4 do
        temporal_validate(detection_result, state.recent_validations, state.config)
      else
        {[], []}
      end

    issues = issues ++ l4_issues
    warnings = warnings ++ l4_warnings

    # Determine validity
    valid = Enum.empty?(issues)

    # Compute validation confidence
    confidence = compute_validation_confidence(detection_result, issues, warnings)

    result = %{
      valid: valid,
      level: level,
      issues: issues,
      warnings: warnings,
      confidence: confidence,
      validation_time_us: 0
    }

    # Update state
    new_state = update_validation_state(state, result, detection_result)

    {result, new_state}
  end

  defp validate_input(detection_result) do
    issues = []
    warnings = []

    # Check required fields
    required_fields = [:bifurcation_type, :confidence, :evidence]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(detection_result, field)
      end)

    issues =
      if Enum.empty?(missing_fields) do
        issues
      else
        [
          %{
            type: :missing_fields,
            severity: :error,
            fields: missing_fields,
            message: "Required fields missing: #{inspect(missing_fields)}"
          }
          | issues
        ]
      end

    # Check bifurcation type validity
    issues =
      case Map.get(detection_result, :bifurcation_type) do
        nil ->
          issues

        type ->
          if Types.supported?(type) do
            issues
          else
            [
              %{
                type: :invalid_bifurcation_type,
                severity: :error,
                value: type,
                message: "Unsupported bifurcation type: #{inspect(type)}"
              }
              | issues
            ]
          end
      end

    # Check confidence range
    {issues, warnings} =
      case Map.get(detection_result, :confidence) do
        nil ->
          {issues, warnings}

        conf when is_number(conf) and conf >= 0.0 and conf <= 1.0 ->
          warnings =
            if conf < 0.1 do
              [
                %{
                  type: :very_low_confidence,
                  severity: :warning,
                  value: conf,
                  message: "Detection confidence is very low: #{conf}"
                }
                | warnings
              ]
            else
              warnings
            end

          {issues, warnings}

        conf ->
          issues = [
            %{
              type: :invalid_confidence,
              severity: :error,
              value: conf,
              message: "Confidence must be between 0 and 1, got: #{inspect(conf)}"
            }
            | issues
          ]

          {issues, warnings}
      end

    # Check evidence structure
    warnings =
      case Map.get(detection_result, :evidence) do
        nil ->
          warnings

        evidence when is_map(evidence) ->
          if map_size(evidence) == 0 do
            [
              %{
                type: :empty_evidence,
                severity: :warning,
                message: "Detection has no supporting evidence"
              }
              | warnings
            ]
          else
            warnings
          end

        _ ->
          [
            %{
              type: :invalid_evidence_format,
              severity: :warning,
              message: "Evidence should be a map"
            }
            | warnings
          ]
      end

    {issues, warnings}
  end

  defp validate_detection(detection_result, config) do
    issues = []
    warnings = []

    confidence = Map.get(detection_result, :confidence, 0.0)
    bifurcation_type = Map.get(detection_result, :bifurcation_type)

    # Check confidence threshold
    issues =
      if confidence < config.confidence_threshold and bifurcation_type != :none do
        [
          %{
            type: :low_confidence,
            severity: :error,
            value: confidence,
            threshold: config.confidence_threshold,
            message:
              "Confidence #{confidence} below threshold #{config.confidence_threshold} for non-none detection"
          }
          | issues
        ]
      else
        issues
      end

    # Validate detection using Types module
    {issues, warnings} =
      case Detection.validate_result(detection_result) do
        {:valid, validation_conf} ->
          warnings =
            if validation_conf < 0.8 do
              [
                %{
                  type: :marginal_validation,
                  severity: :warning,
                  value: validation_conf,
                  message: "Detection validation confidence is marginal: #{validation_conf}"
                }
                | warnings
              ]
            else
              warnings
            end

          {issues, warnings}

        {:invalid, reasons} ->
          new_issues =
            Enum.map(reasons, fn reason ->
              %{
                type: :validation_failed,
                severity: :error,
                reason: reason,
                message: "Detection validation failed: #{inspect(reason)}"
              }
            end)

          {issues ++ new_issues, warnings}

        _ ->
          {issues, warnings}
      end

    # Check for anomalous patterns
    warnings =
      if config.enable_anomaly_detection do
        detect_anomalies(detection_result) ++ warnings
      else
        warnings
      end

    {issues, warnings}
  end

  defp cross_validate(detection_result, historical_data, config) do
    issues = []
    warnings = []

    # Need at least some historical data for cross-validation
    if length(historical_data) < 3 do
      {issues, warnings}
    else
      # Check consistency with recent detections
      recent_types =
        historical_data
        |> Enum.take(10)
        |> Enum.map(fn h ->
          case h do
            %{detection: %{bifurcation_type: t}} -> t
            %{bifurcation_type: t} -> t
            _ -> :unknown
          end
        end)
        |> Enum.reject(&(&1 == :unknown))

      current_type = Map.get(detection_result, :bifurcation_type)

      # Check for sudden type changes
      {issues, warnings} =
        if not Enum.empty?(recent_types) do
          type_counts = Enum.frequencies(recent_types)
          dominant_type = type_counts |> Enum.max_by(fn {_, c} -> c end) |> elem(0)

          if current_type != dominant_type and current_type != :none do
            consistency = Map.get(type_counts, current_type, 0) / length(recent_types)

            if consistency < config.consistency_threshold do
              warnings = [
                %{
                  type: :type_inconsistency,
                  severity: :warning,
                  current: current_type,
                  dominant: dominant_type,
                  consistency: consistency,
                  message:
                    "Detection type #{current_type} inconsistent with recent #{dominant_type}"
                }
                | warnings
              ]

              {issues, warnings}
            else
              {issues, warnings}
            end
          else
            {issues, warnings}
          end
        else
          {issues, warnings}
        end

      # Check confidence trajectory
      recent_confidences =
        historical_data
        |> Enum.take(10)
        |> Enum.map(fn h ->
          case h do
            %{detection: %{confidence: c}} -> c
            %{confidence: c} -> c
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      current_confidence = Map.get(detection_result, :confidence, 0.0)

      warnings =
        if length(recent_confidences) >= 3 do
          avg_confidence = Enum.sum(recent_confidences) / length(recent_confidences)

          if abs(current_confidence - avg_confidence) > 0.3 do
            [
              %{
                type: :confidence_jump,
                severity: :warning,
                current: current_confidence,
                average: avg_confidence,
                message:
                  "Significant confidence deviation: #{current_confidence} vs avg #{Float.round(avg_confidence, 3)}"
              }
              | warnings
            ]
          else
            warnings
          end
        else
          warnings
        end

      {issues, warnings}
    end
  end

  defp temporal_validate(_detection_result, historical_data, config) do
    issues = []
    warnings = []

    # Filter to temporal window
    now = DateTime.utc_now()
    window_seconds = config.temporal_window_seconds

    recent =
      historical_data
      |> Enum.filter(fn h ->
        timestamp =
          case h do
            %{timestamp: t} -> t
            %{detection: %{analysis_timestamp: t}} -> t
            _ -> nil
          end

        if timestamp do
          DateTime.diff(now, timestamp, :second) <= window_seconds
        else
          false
        end
      end)

    if length(recent) < 2 do
      {issues, warnings}
    else
      # Check for rapid oscillation between types
      types =
        recent
        |> Enum.map(fn h ->
          case h do
            %{detection: %{bifurcation_type: t}} -> t
            %{bifurcation_type: t} -> t
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      type_changes =
        types
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.count(fn [t1, t2] -> t1 != t2 end)

      warnings =
        if type_changes > length(types) / 2 do
          [
            %{
              type: :rapid_type_oscillation,
              severity: :warning,
              changes: type_changes,
              total: length(types),
              message:
                "Rapid oscillation detected: #{type_changes} type changes in #{length(types)} detections"
            }
            | warnings
          ]
        else
          warnings
        end

      {issues, warnings}
    end
  end

  defp detect_anomalies(detection_result) do
    anomalies = []

    # Check for suspicious confidence patterns
    confidence = Map.get(detection_result, :confidence, 0.0)

    anomalies =
      cond do
        confidence == 1.0 ->
          [
            %{
              type: :perfect_confidence,
              severity: :warning,
              message: "Perfect confidence (1.0) is suspicious and may indicate calibration issues"
            }
            | anomalies
          ]

        confidence > 0.99 ->
          [
            %{
              type: :near_perfect_confidence,
              severity: :warning,
              value: confidence,
              message: "Near-perfect confidence may indicate overconfidence"
            }
            | anomalies
          ]

        true ->
          anomalies
      end

    # Check for unusual evidence patterns
    evidence = Map.get(detection_result, :evidence, %{})

    anomalies =
      if is_map(evidence) do
        evidence_values =
          evidence
          |> Map.values()
          |> Enum.filter(&is_number/1)

        if not Enum.empty?(evidence_values) do
          max_evidence = Enum.max(evidence_values)

          if max_evidence > 1.0e10 do
            [
              %{
                type: :extreme_evidence_value,
                severity: :warning,
                value: max_evidence,
                message: "Evidence contains extremely large values"
              }
              | anomalies
            ]
          else
            anomalies
          end
        else
          anomalies
        end
      else
        anomalies
      end

    anomalies
  end

  defp compute_validation_confidence(detection_result, issues, warnings) do
    base_confidence = Map.get(detection_result, :confidence, 0.5)

    # Reduce confidence based on issues and warnings
    issue_penalty = length(issues) * 0.2
    warning_penalty = length(warnings) * 0.05

    adjusted = base_confidence - issue_penalty - warning_penalty
    max(0.0, min(1.0, adjusted))
  end

  defp update_validation_state(state, result, detection_result) do
    # Update counts
    new_valid = if result.valid, do: state.valid_count + 1, else: state.valid_count
    new_invalid = if result.valid, do: state.invalid_count, else: state.invalid_count + 1

    # Update issue histogram
    new_histogram =
      Enum.reduce(result.issues, state.issue_histogram, fn issue, hist ->
        issue_type = Map.get(issue, :type, :unknown)
        Map.update(hist, issue_type, 1, &(&1 + 1))
      end)

    # Update recent validations
    validation_record = %{
      timestamp: DateTime.utc_now(),
      detection: detection_result,
      result: result
    }

    max_recent = state.config.max_recent_validations

    new_recent =
      [validation_record | state.recent_validations]
      |> Enum.take(max_recent)

    %{
      state
      | validation_count: state.validation_count + 1,
        valid_count: new_valid,
        invalid_count: new_invalid,
        issue_histogram: new_histogram,
        recent_validations: new_recent
    }
  end
end
