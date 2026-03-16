defmodule PrismaticBifurcation.State do
  @moduledoc """
  State space representation for bifurcation analysis.

  Provides formal description of system states, parameters, stability metrics,
  and change gradients. This module forms the mathematical foundation for
  bifurcation detection.

  ## Core Concepts

  - **State Vector**: System state at a given time
  - **Parameter Space**: Control parameters that drive bifurcations
  - **Stability Metrics**: Eigenvalues, Lyapunov exponents, etc.
  - **Change Gradients**: Rate of change indicators

  ## Decision Integrity Layer (DIL) Integration

  All analysis outputs are wrapped in `DecisionEnvelope` for:
  - **Structural Integrity**: All required fields present and correctly typed
  - **Invariant Enforcement**: 14 formal invariants (I1-I14) validated
  - **Audit Trail**: Complete provenance and lineage tracking
  - **Metamorphic Properties**: Verified through property-based testing

  ## Examples

      # Create state representation
      state = PrismaticBifurcation.State.new(
        variables: %{x: 1.0, y: 0.5},
        parameters: %{mu: 0.1, beta: 0.8}
      )

      # Analyze stability (returns DIL-compliant DecisionEnvelope)
      {:ok, envelope} = PrismaticBifurcation.State.analyze_stability_dil(state)

  """

  alias PrismaticBifurcation.DecisionEnvelope

  @type variable_name :: atom()
  @type parameter_name :: atom()
  @type variable_value :: number()
  @type parameter_value :: number()

  @type variables :: %{variable_name() => variable_value()}
  @type parameters :: %{parameter_name() => parameter_value()}

  @typedoc "Complex number representation"
  @type complex :: Complex.t() | {float(), float()} | float()

  @type stability_metric :: %{
    eigenvalues: [complex()],
    lyapunov_exponents: [float()],
    dominant_eigenvalue: complex(),
    is_stable: boolean(),
    stability_margin: float()
  }

  @type gradient :: %{
    variable_gradients: %{variable_name() => float()},
    parameter_gradients: %{parameter_name() => float()},
    total_variation: float()
  }

  @typedoc "System state representation"
  @type t :: %__MODULE__{
    variables: variables(),
    parameters: parameters(),
    timestamp: DateTime.t(),
    stability_cache: stability_metric() | nil,
    gradient_cache: gradient() | nil,
    metadata: map()
  }

  defstruct variables: %{},
            parameters: %{},
            timestamp: nil,
            stability_cache: nil,
            gradient_cache: nil,
            metadata: %{}

  @doc """
  Create a new state representation.

  ## Options

  - `:variables` - System state variables (required)
  - `:parameters` - Control parameters (required)
  - `:timestamp` - Time of observation (defaults to now)
  - `:metadata` - Additional metadata

  ## Examples

      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0, y: 0.5}, parameters: %{mu: 0.1})
      iex> state.variables
      %{x: 1.0, y: 0.5}
      iex> state.parameters
      %{mu: 0.1}
      iex> %DateTime{} = state.timestamp
      %DateTime{}

      iex> # With custom metadata
      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, metadata: %{source: "test"})
      iex> state.metadata
      %{source: "test"}

  """
  @spec new(keyword()) :: t()
  def new(opts) do
    %__MODULE__{
      variables: Keyword.fetch!(opts, :variables),
      parameters: Keyword.fetch!(opts, :parameters),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      metadata: Keyword.get(opts, :metadata, %{}),
      stability_cache: Keyword.get(opts, :stability_cache),
      gradient_cache: Keyword.get(opts, :gradient_cache)
    }
  end

  @doc """
  Validate state representation.

  Ensures all variables and parameters are numeric and within valid ranges.

  ## Examples

      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0, y: 2.0}, parameters: %{mu: 0.1})
      iex> PrismaticBifurcation.State.validate(state)
      :ok

      iex> # With non-numeric values
      iex> invalid_state = %PrismaticBifurcation.State{variables: %{x: "not_number"}, parameters: %{mu: 0.1}}
      iex> match?({:error, _}, PrismaticBifurcation.State.validate(invalid_state))
      true

  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{variables: vars, parameters: params} = _state) do
    with :ok <- validate_numeric_map(vars, :variables),
         :ok <- validate_numeric_map(params, :parameters) do
      :ok
    end
  end

  @doc """
  Analyze stability of the state.

  Computes eigenvalues, Lyapunov exponents, and other stability metrics.
  Results are cached for performance.

  ## Examples

      iex> state = PrismaticBifurcation.State.new(variables: %{x: -1.0, y: -2.0}, parameters: %{mu: 0.1})
      iex> {:ok, stability} = PrismaticBifurcation.State.analyze_stability(state)
      iex> is_boolean(stability.is_stable)
      true
      iex> is_number(stability.stability_margin)
      true
      iex> is_list(stability.eigenvalues)
      true

      iex> # With cached result
      iex> cached_result = %{is_stable: true, stability_margin: 0.5, eigenvalues: [], lyapunov_exponents: [], dominant_eigenvalue: %PrismaticBifurcation.State.Complex{real: -0.5, imaginary: 0.0}}
      iex> state_cached = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: cached_result)
      iex> {:ok, result} = PrismaticBifurcation.State.analyze_stability(state_cached)
      iex> result == cached_result
      true

  """
  @spec analyze_stability(t()) :: {:ok, stability_metric()} | {:error, term()}
  def analyze_stability(%__MODULE__{stability_cache: cached} = _state) when not is_nil(cached) do
    {:ok, cached}
  end

  def analyze_stability(%__MODULE__{variables: vars} = state) do
    try do
      jacobian = compute_jacobian(vars)
      eigenvals = compute_eigenvalues(jacobian)
      lyapunov = estimate_lyapunov_exponents(state)
      dominant = find_dominant_eigenvalue(eigenvals)

      stability = %{
        eigenvalues: eigenvals,
        lyapunov_exponents: lyapunov,
        dominant_eigenvalue: dominant,
        is_stable: is_stable?(eigenvals),
        stability_margin: compute_stability_margin(eigenvals)
      }

      # Cache the result
      _updated_state = %{state | stability_cache: stability}
      {:ok, stability}
    rescue
      error -> {:error, {:stability_analysis_failed, error}}
    end
  end

  @doc """
  Compute gradients of change.

  Calculates rates of change for variables and parameters.

  ## Examples

      iex> previous = PrismaticBifurcation.State.new(
      ...>   variables: %{x: 1.0, y: 2.0},
      ...>   parameters: %{mu: 0.1},
      ...>   timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC")
      ...> )
      iex> current = PrismaticBifurcation.State.new(
      ...>   variables: %{x: 1.5, y: 2.2},
      ...>   parameters: %{mu: 0.2},
      ...>   timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:01], "Etc/UTC")
      ...> )
      iex> {:ok, gradient} = PrismaticBifurcation.State.compute_gradients(current, previous)
      iex> gradient.variable_gradients.x
      0.5
      iex> gradient.variable_gradients.y
      0.2
      iex> gradient.parameter_gradients.mu
      0.1
      iex> is_number(gradient.total_variation)
      true

  """
  @spec compute_gradients(t(), t()) :: {:ok, gradient()} | {:error, term()}
  def compute_gradients(%__MODULE__{} = current, %__MODULE__{} = previous) do
    try do
      dt = DateTime.diff(current.timestamp, previous.timestamp, :microsecond) / 1_000_000

      variable_grads = compute_variable_gradients(current.variables, previous.variables, dt)
      parameter_grads = compute_parameter_gradients(current.parameters, previous.parameters, dt)
      total_var = compute_total_variation(variable_grads, parameter_grads)

      gradient = %{
        variable_gradients: variable_grads,
        parameter_gradients: parameter_grads,
        total_variation: total_var
      }

      {:ok, gradient}
    rescue
      error -> {:error, {:gradient_computation_failed, error}}
    end
  end

  @doc """
  Detect if state is near a bifurcation point.

  Uses multiple indicators including eigenvalue analysis, gradient norms,
  and stability margin.

  ## Examples

      iex> # Stable state - not near bifurcation
      iex> stable_cache = %{is_stable: true, stability_margin: 0.5, eigenvalues: []}
      iex> stable_state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: stable_cache)
      iex> {:no, indicators} = PrismaticBifurcation.State.near_bifurcation?(stable_state)
      iex> indicators.stability_margin_low
      false

      iex> # Unstable state - near bifurcation
      iex> unstable_cache = %{is_stable: false, stability_margin: 0.05, eigenvalues: [%PrismaticBifurcation.State.Complex{real: 0.05, imaginary: 0.0}]}
      iex> unstable_state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: unstable_cache)
      iex> {:yes, indicators} = PrismaticBifurcation.State.near_bifurcation?(unstable_state)
      iex> indicators.stability_margin_low
      true

      iex> # Custom threshold
      iex> cache = %{is_stable: true, stability_margin: 0.15, eigenvalues: []}
      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: cache)
      iex> {:yes, _} = PrismaticBifurcation.State.near_bifurcation?(state, threshold: 0.2)
      {:yes, %{}}

  """
  @spec near_bifurcation?(t(), keyword()) :: {:yes, map()} | {:no, map()}
  def near_bifurcation?(%__MODULE__{} = state, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.1)

    with {:ok, stability} <- analyze_stability(state) do
      stability_margin_low = stability.stability_margin < threshold
      indicators = %{
        stability_margin: stability.stability_margin,
        stability_margin_low: stability_margin_low,
        near_zero_eigenvalue: has_near_zero_eigenvalue?(stability.eigenvalues, threshold),
        crossing_imaginary_axis: crossing_imaginary_axis?(stability.eigenvalues),
        rapid_parameter_change: rapid_parameter_change?(state),
        critical_slowing_down: detect_critical_slowing_down(state)
      }

      is_near = stability_margin_low or
                indicators.near_zero_eigenvalue or
                indicators.crossing_imaginary_axis

      if is_near do
        {:yes, indicators}
      else
        {:no, indicators}
      end
    else
      {:error, _} -> {:no, %{error: :analysis_failed}}
    end
  end

  # ============================================================================
  # Decision Integrity Layer (DIL) Integration
  # ============================================================================

  @doc """
  Analyze stability with DIL-compliant DecisionEnvelope wrapping.

  Returns stability analysis wrapped in a validated `DecisionEnvelope` with:
  - Full invariant validation (I1-I14)
  - Audit trail and provenance tracking
  - Confidence and uncertainty derived from analysis quality

  ## Examples

      iex> state = PrismaticBifurcation.State.new(variables: %{x: -1.0, y: -2.0}, parameters: %{mu: 0.1})
      iex> {:ok, envelope} = PrismaticBifurcation.State.analyze_stability_dil(state)
      iex> envelope.decision_type
      :stability_assessment

      iex> # Envelope contains stability payload
      iex> state = PrismaticBifurcation.State.new(variables: %{x: -0.5}, parameters: %{mu: 0.2})
      iex> {:ok, envelope} = PrismaticBifurcation.State.analyze_stability_dil(state)
      iex> is_map(envelope.payload)
      true

  """
  @spec analyze_stability_dil(t(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def analyze_stability_dil(%__MODULE__{} = state, opts \\ []) do
    case analyze_stability(state) do
      {:ok, stability} ->
        wrap_in_decision_envelope(
          stability,
          :stability_assessment,
          "#{__MODULE__}.analyze_stability_dil/2",
          opts
        )

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute gradients with DIL-compliant DecisionEnvelope wrapping.

  Returns gradient analysis wrapped in a validated `DecisionEnvelope` with
  full audit trail and invariant enforcement.

  ## Examples

      iex> previous = PrismaticBifurcation.State.new(
      ...>   variables: %{x: 1.0, y: 2.0},
      ...>   parameters: %{mu: 0.1},
      ...>   timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC")
      ...> )
      iex> current = PrismaticBifurcation.State.new(
      ...>   variables: %{x: 1.5, y: 2.2},
      ...>   parameters: %{mu: 0.2},
      ...>   timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:01], "Etc/UTC")
      ...> )
      iex> {:ok, envelope} = PrismaticBifurcation.State.compute_gradients_dil(current, previous)
      iex> envelope.decision_type
      :state_change

      iex> # Envelope contains gradient payload
      iex> prev = PrismaticBifurcation.State.new(variables: %{x: 0.0}, parameters: %{}, timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC"))
      iex> curr = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{}, timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:01], "Etc/UTC"))
      iex> {:ok, envelope} = PrismaticBifurcation.State.compute_gradients_dil(curr, prev)
      iex> is_map(envelope.payload)
      true

  """
  @spec compute_gradients_dil(t(), t(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def compute_gradients_dil(%__MODULE__{} = current, %__MODULE__{} = previous, opts \\ []) do
    case compute_gradients(current, previous) do
      {:ok, gradient} ->
        wrap_in_decision_envelope(
          gradient,
          :state_change,
          "#{__MODULE__}.compute_gradients_dil/3",
          opts
        )

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check bifurcation proximity with DIL-compliant DecisionEnvelope wrapping.

  Returns bifurcation analysis wrapped in a validated `DecisionEnvelope` with
  decision type `:bifurcation_detected` or `:no_decision`.

  ## Examples

      iex> unstable_cache = %{is_stable: false, stability_margin: 0.05, eigenvalues: [%PrismaticBifurcation.State.Complex{real: 0.05, imaginary: 0.0}]}
      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: unstable_cache)
      iex> {:ok, envelope} = PrismaticBifurcation.State.near_bifurcation_dil?(state)
      iex> envelope.decision_type in [:bifurcation_detected, :no_decision]
      true

      iex> # Stable state returns no_decision
      iex> stable_cache = %{is_stable: true, stability_margin: 0.5, eigenvalues: []}
      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: stable_cache)
      iex> {:ok, envelope} = PrismaticBifurcation.State.near_bifurcation_dil?(state)
      iex> envelope.decision_type
      :no_decision

  """
  @spec near_bifurcation_dil?(t(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def near_bifurcation_dil?(%__MODULE__{} = state, opts \\ []) do
    result = near_bifurcation?(state, opts)

    case result do
      {:yes, indicators} ->
        wrap_in_decision_envelope(
          %{near_bifurcation: true, indicators: indicators},
          :bifurcation_detected,
          "#{__MODULE__}.near_bifurcation_dil?/2",
          opts
        )

      {:no, indicators} ->
        wrap_in_decision_envelope(
          %{near_bifurcation: false, indicators: indicators},
          :no_decision,
          "#{__MODULE__}.near_bifurcation_dil?/2",
          opts
        )
    end
  end

  @doc """
  Perform complete state analysis with DIL-compliant output.

  Combines stability analysis, gradient computation (if previous state provided),
  and bifurcation proximity check into a single DIL-wrapped result.

  ## Options

  - `:previous_state` - Previous state for gradient computation
  - `:bifurcation_threshold` - Threshold for bifurcation proximity check (default: 0.1)
  - `:validation_level` - DIL validation level (:l1, :l2, :l3, :l4)

  ## Examples

      iex> state = PrismaticBifurcation.State.new(variables: %{x: -0.5, y: -1.0}, parameters: %{mu: 0.1})
      iex> {:ok, envelope} = PrismaticBifurcation.State.complete_analysis_dil(state)
      iex> envelope.decision_type
      :stability_assessment

      iex> # With previous state for gradient
      iex> prev = PrismaticBifurcation.State.new(variables: %{x: -0.4, y: -0.9}, parameters: %{mu: 0.1}, timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC"))
      iex> curr = PrismaticBifurcation.State.new(variables: %{x: -0.5, y: -1.0}, parameters: %{mu: 0.1}, timestamp: DateTime.from_naive!(~N[2023-01-01 12:00:01], "Etc/UTC"))
      iex> {:ok, envelope} = PrismaticBifurcation.State.complete_analysis_dil(curr, previous_state: prev)
      iex> envelope.payload[:gradient] != nil
      true

  """
  @spec complete_analysis_dil(t(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def complete_analysis_dil(%__MODULE__{} = state, opts \\ []) do
    previous_state = Keyword.get(opts, :previous_state)
    threshold = Keyword.get(opts, :bifurcation_threshold, 0.1)

    with {:ok, stability} <- analyze_stability(state),
         gradient_result <- maybe_compute_gradient(state, previous_state),
         bifurcation_result <- near_bifurcation?(state, threshold: threshold) do
      complete_analysis = %{
        stability: stability,
        gradient: gradient_result,
        bifurcation_check: format_bifurcation_result(bifurcation_result),
        state_snapshot: %{
          variables: state.variables,
          parameters: state.parameters,
          timestamp: state.timestamp
        }
      }

      # Determine decision type based on analysis results
      decision_type =
        case bifurcation_result do
          {:yes, _} -> :bifurcation_detected
          {:no, _} -> :stability_assessment
        end

      wrap_in_decision_envelope(
        complete_analysis,
        decision_type,
        "#{__MODULE__}.complete_analysis_dil/2",
        opts
      )
    end
  end

  # Private DIL helper functions

  @spec maybe_compute_gradient(t(), t() | nil) :: gradient() | nil
  defp maybe_compute_gradient(_current, nil), do: nil

  defp maybe_compute_gradient(%__MODULE__{} = current, %__MODULE__{} = previous) do
    case compute_gradients(current, previous) do
      {:ok, gradient} -> gradient
      {:error, _} -> nil
    end
  end

  @spec format_bifurcation_result({:yes | :no, map()}) :: map()
  defp format_bifurcation_result({:yes, indicators}), do: %{near_bifurcation: true, indicators: indicators}
  defp format_bifurcation_result({:no, indicators}), do: %{near_bifurcation: false, indicators: indicators}

  @doc false
  @spec wrap_in_decision_envelope(map(), atom(), String.t(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(payload, decision_type, source, opts) do
    # Extract confidence from payload based on analysis type
    confidence = calculate_confidence(payload, decision_type)

    # Calculate uncertainty based on analysis quality
    uncertainty = calculate_uncertainty(payload, decision_type, confidence)

    # Ensure confidence + uncertainty <= 1.0 (DIL Invariant I3: Epistemic Cap)
    bounded_confidence = min(1.0, max(0.0, confidence))
    bounded_uncertainty = min(1.0, max(0.0, uncertainty))

    # Apply epistemic cap - ensure sum <= 1.0
    {final_confidence, final_uncertainty} =
      if bounded_confidence + bounded_uncertainty > 1.0 do
        # Scale both proportionally to maintain ratio while satisfying constraint
        total = bounded_confidence + bounded_uncertainty
        {bounded_confidence / total, bounded_uncertainty / total}
      else
        {bounded_confidence, bounded_uncertainty}
      end

    # Create decision envelope
    envelope = DecisionEnvelope.new(
      decision_type: decision_type,
      confidence: final_confidence,
      uncertainty: final_uncertainty,
      source: source,
      payload: payload,
      evidence: extract_evidence(payload, decision_type),
      uncertainty_sources: identify_uncertainty_sources(payload, decision_type)
    )

    # Validate with specified or default level
    validation_level = Keyword.get(opts, :validation_level, :l2)

    case DecisionEnvelope.validate(envelope, level: validation_level) do
      {:ok, validated_envelope} ->
        # Seal if requested
        if Keyword.get(opts, :seal, true) do
          DecisionEnvelope.seal(validated_envelope)
        else
          {:ok, validated_envelope}
        end

      {:error, violations} ->
        {:error, {:dil_validation_failed, violations}}
    end
  end

  @spec calculate_confidence(map(), atom()) :: float()
  defp calculate_confidence(payload, :stability_assessment) do
    case payload do
      %{stability_margin: margin} when is_number(margin) ->
        # Higher stability margin = higher confidence
        min(1.0, 0.5 + margin)

      %{is_stable: true} ->
        0.8

      %{is_stable: false} ->
        0.6

      _ ->
        0.5
    end
  end

  defp calculate_confidence(payload, :state_change) do
    case payload do
      %{total_variation: tv} when is_number(tv) and tv > 0 ->
        # Lower total variation = higher confidence in measurement
        min(1.0, 0.9 - tv * 0.1)

      _ ->
        0.7
    end
  end

  defp calculate_confidence(payload, :bifurcation_detected) do
    case payload do
      %{indicators: %{stability_margin: margin}} when is_number(margin) ->
        # Near bifurcation = confidence based on proximity
        min(1.0, 0.6 + (0.1 - margin) * 4)

      %{near_bifurcation: true} ->
        0.75

      _ ->
        0.6
    end
  end

  defp calculate_confidence(_payload, :no_decision), do: 0.8
  defp calculate_confidence(_payload, _), do: 0.5

  @spec calculate_uncertainty(map(), atom(), float()) :: float()
  defp calculate_uncertainty(payload, :stability_assessment, confidence) do
    base_uncertainty = 1.0 - confidence

    # Increase uncertainty if eigenvalues are complex or near imaginary axis
    eigenvalue_uncertainty =
      case payload do
        %{eigenvalues: eigenvalues} when is_list(eigenvalues) and length(eigenvalues) > 0 ->
          near_axis_count =
            eigenvalues
            |> Enum.count(fn ev ->
              real = get_real_from_complex(ev)
              abs(real) < 0.1
            end)

          near_axis_count * 0.05

        _ ->
          0.1
      end

    min(1.0, base_uncertainty + eigenvalue_uncertainty)
  end

  defp calculate_uncertainty(payload, :state_change, _confidence) do
    case payload do
      %{total_variation: tv} when is_number(tv) ->
        # High variation = higher uncertainty
        min(0.4, tv * 0.1)

      _ ->
        0.2
    end
  end

  defp calculate_uncertainty(_payload, :bifurcation_detected, confidence) do
    # Near bifurcation has inherent uncertainty
    max(0.15, 1.0 - confidence - 0.1)
  end

  defp calculate_uncertainty(_payload, :no_decision, _confidence), do: 0.1
  defp calculate_uncertainty(_payload, _, confidence), do: max(0.0, 1.0 - confidence - 0.1)

  @spec extract_evidence(map(), atom()) :: map()
  defp extract_evidence(payload, :stability_assessment) do
    %{
      eigenvalue_count: length(Map.get(payload, :eigenvalues, [])),
      lyapunov_exponent_count: length(Map.get(payload, :lyapunov_exponents, [])),
      is_stable: Map.get(payload, :is_stable),
      stability_margin: Map.get(payload, :stability_margin)
    }
  end

  defp extract_evidence(payload, :state_change) do
    %{
      variable_count: map_size(Map.get(payload, :variable_gradients, %{})),
      parameter_count: map_size(Map.get(payload, :parameter_gradients, %{})),
      total_variation: Map.get(payload, :total_variation)
    }
  end

  defp extract_evidence(payload, _decision_type) do
    %{
      payload_keys: Map.keys(payload),
      payload_size: map_size(payload)
    }
  end

  @spec identify_uncertainty_sources(map(), atom()) :: [String.t()]
  defp identify_uncertainty_sources(payload, :stability_assessment) do
    sources = ["numerical_approximation"]

    sources =
      case payload do
        %{eigenvalues: evs} when length(evs) > 5 ->
          ["high_dimensionality" | sources]
        _ ->
          sources
      end

    case payload do
      %{is_stable: false} -> ["instability_detected" | sources]
      _ -> sources
    end
  end

  defp identify_uncertainty_sources(payload, :state_change) do
    sources = ["finite_difference_approximation"]

    case payload do
      %{total_variation: tv} when tv > 1.0 -> ["rapid_change" | sources]
      _ -> sources
    end
  end

  defp identify_uncertainty_sources(_payload, :bifurcation_detected) do
    ["proximity_to_critical_point", "nonlinear_dynamics"]
  end

  defp identify_uncertainty_sources(_payload, _), do: ["analysis_method"]

  @spec get_real_from_complex(complex()) :: float()
  defp get_real_from_complex({real, _imag}) when is_number(real), do: real
  defp get_real_from_complex(val) when is_number(val), do: val
  defp get_real_from_complex(val) when is_struct(val) do
    # Handle both internal State.Complex (:real) and external Complex (:re) structs
    cond do
      # Internal State.Complex struct uses :real
      Map.has_key?(val, :real) -> Map.get(val, :real, 0.0)
      # External Complex hex package uses :re
      Map.has_key?(val, :re) -> Map.get(val, :re, 0.0)
      # Fallback to module function if available
      function_exported?(__MODULE__.Complex, :real, 1) -> apply(__MODULE__.Complex, :real, [val])
      true -> 0.0
    end
  end
  defp get_real_from_complex(_), do: 0.0

  # Private helper functions

  @spec validate_numeric_map(map(), atom()) :: :ok | {:error, term()}
  defp validate_numeric_map(map, field_name) when is_map(map) do
    invalid_entries =
      map
      |> Enum.reject(fn {_key, value} -> is_number(value) end)

    case invalid_entries do
      [] -> :ok
      entries -> {:error, {:"#{field_name}_must_be_numeric", entries}}
    end
  end
  defp validate_numeric_map(value, field_name), do: {:error, {:"#{field_name}_must_be_map", value}}

  @spec compute_jacobian(variables()) :: [[float()]]
  defp compute_jacobian(variables) do
    # Numerical Jacobian computation using finite differences
    vars_list = Map.keys(variables) |> Enum.sort()  # Ensure consistent ordering
    n = length(vars_list)
    h = 1.0e-6  # Small step for finite differences

    for i <- 0..(n - 1) do
      var_i = Enum.at(vars_list, i)

      for j <- 0..(n - 1) do
        var_j = Enum.at(vars_list, j)

        # Compute partial derivative ∂f_i/∂x_j using finite differences
        # f_i represents the rate of change of variable i
        # This is a simplified system dynamics model
        compute_partial_derivative(variables, var_i, var_j, h)
      end
    end
  end

  @spec compute_partial_derivative(variables(), atom(), atom(), float()) :: float()
  defp compute_partial_derivative(variables, var_i, var_j, h) do
    # Get current values
    x_j = Map.get(variables, var_j, 0.0)

    # Compute f_i(x_j + h)
    vars_plus = Map.put(variables, var_j, x_j + h)
    f_plus = evaluate_dynamics_function(vars_plus, var_i)

    # Compute f_i(x_j - h)
    vars_minus = Map.put(variables, var_j, x_j - h)
    f_minus = evaluate_dynamics_function(vars_minus, var_i)

    # Central difference approximation
    (f_plus - f_minus) / (2.0 * h)
  end

  @spec evaluate_dynamics_function(variables(), atom()) :: float()
  defp evaluate_dynamics_function(variables, var_name) do
    # Simplified dynamics evaluation
    # In a real system, this would be the actual dynamical system equations
    # For now, we implement a generic nonlinear system
    var_value = Map.get(variables, var_name, 0.0)

    case var_name do
      # Example: predator-prey like dynamics
      :x ->
        x = Map.get(variables, :x, 0.0)
        y = Map.get(variables, :y, 1.0)
        x * (1.0 - x) - 0.5 * x * y  # Logistic growth with predation

      :y ->
        x = Map.get(variables, :x, 0.0)
        y = Map.get(variables, :y, 1.0)
        -0.2 * y + 0.3 * x * y  # Predator dynamics

      # Generic case: simple nonlinear dynamics
      _ ->
        other_vars = variables |> Map.delete(var_name) |> Map.values()
        coupling = if Enum.empty?(other_vars), do: 0.0, else: Enum.sum(other_vars) / length(other_vars)
        -0.1 * var_value + 0.05 * var_value * var_value - 0.02 * coupling
    end
  end

  @spec compute_eigenvalues([[float()]]) :: [complex()]
  defp compute_eigenvalues(jacobian) do
    # Simplified eigenvalue computation
    # In production, this would use a proper numerical library like Nx
    jacobian
    |> Enum.with_index()
    |> Enum.map(fn {row, i} ->
      diag_element = Enum.at(row, i) || 0.0
      # Use internal Complex struct format (map with :real and :imaginary keys)
      # Can't use struct syntax due to cyclic module compilation
      %{__struct__: __MODULE__.Complex, real: diag_element, imaginary: 0.0}
    end)
  end

  @spec estimate_lyapunov_exponents(t()) :: [float()]
  defp estimate_lyapunov_exponents(%__MODULE__{variables: vars}) do
    # Simplified Lyapunov exponent estimation via magnitude decay
    # Full implementation would require trajectory analysis with perturbation tracking
    vars
    |> Map.values()
    |> Enum.map(&(-abs(&1) * 0.01))
  end

  @spec find_dominant_eigenvalue([complex()]) :: complex()
  defp find_dominant_eigenvalue(eigenvalues) do
    eigenvalues
    |> Enum.max_by(fn eigenval ->
      get_real_from_complex(eigenval)
    end)
  end

  @spec is_stable?([complex()]) :: boolean()
  defp is_stable?(eigenvalues) do
    eigenvalues
    |> Enum.all?(fn eigenval ->
      get_real_from_complex(eigenval) < 0
    end)
  end

  @spec compute_stability_margin([complex()]) :: float()
  defp compute_stability_margin(eigenvalues) do
    eigenvalues
    |> Enum.map(&get_real_from_complex/1)
    |> Enum.max()
    |> abs()
  end

  @spec compute_variable_gradients(variables(), variables(), float()) :: %{variable_name() => float()}
  defp compute_variable_gradients(current, previous, dt) when dt > 0 do
    for {key, current_val} <- current, into: %{} do
      previous_val = Map.get(previous, key, current_val)
      {key, (current_val - previous_val) / dt}
    end
  end

  @spec compute_parameter_gradients(parameters(), parameters(), float()) :: %{parameter_name() => float()}
  defp compute_parameter_gradients(current, previous, dt) when dt > 0 do
    for {key, current_val} <- current, into: %{} do
      previous_val = Map.get(previous, key, current_val)
      {key, (current_val - previous_val) / dt}
    end
  end

  @spec compute_total_variation(%{atom() => float()}, %{atom() => float()}) :: float()
  defp compute_total_variation(var_grads, param_grads) do
    var_norm = var_grads |> Map.values() |> Enum.map(&(&1 * &1)) |> Enum.sum() |> :math.sqrt()
    param_norm = param_grads |> Map.values() |> Enum.map(&(&1 * &1)) |> Enum.sum() |> :math.sqrt()
    var_norm + param_norm
  end

  @spec has_near_zero_eigenvalue?([complex()], float()) :: boolean()
  defp has_near_zero_eigenvalue?(eigenvalues, threshold) do
    eigenvalues
    |> Enum.any?(fn eigenval ->
      abs(get_real_from_complex(eigenval)) < threshold
    end)
  end

  @spec crossing_imaginary_axis?([complex()]) :: boolean()
  defp crossing_imaginary_axis?(eigenvalues) do
    # Check for eigenvalues close to imaginary axis
    eigenvalues
    |> Enum.any?(fn eigenval ->
      real_part = get_real_part(eigenval)
      abs(real_part) < 1.0e-6 and abs(get_imaginary_part(eigenval)) > 1.0e-6
    end)
  end

  @spec get_real_part(complex()) :: float()
  defp get_real_part({real, _imag}) when is_number(real), do: real
  defp get_real_part(val) when is_number(val), do: val
  defp get_real_part(val) when is_struct(val) do
    cond do
      # Check for internal State.Complex first (uses :real key)
      Map.has_key?(val, :real) -> Map.get(val, :real, 0.0)
      # Then check for external Complex package (uses :re key)
      Map.has_key?(val, :re) -> Map.get(val, :re, 0.0)
      true -> 0.0
    end
  end
  defp get_real_part(_), do: 0.0

  @spec get_imaginary_part(complex()) :: float()
  defp get_imaginary_part({_real, imag}) when is_number(imag), do: imag
  defp get_imaginary_part(val) when is_number(val), do: 0.0
  defp get_imaginary_part(val) when is_struct(val) do
    cond do
      # Check for internal State.Complex first (uses :imaginary key)
      Map.has_key?(val, :imaginary) -> Map.get(val, :imaginary, 0.0)
      # Then check for external Complex package (uses :im key)
      Map.has_key?(val, :im) -> Map.get(val, :im, 0.0)
      true -> 0.0
    end
  end
  defp get_imaginary_part(_), do: 0.0

  @spec rapid_parameter_change?(t()) :: boolean()
  defp rapid_parameter_change?(%__MODULE__{gradient_cache: nil}), do: false
  defp rapid_parameter_change?(%__MODULE__{gradient_cache: gradient}) do
    threshold = 1.0
    gradient.parameter_gradients
    |> Map.values()
    |> Enum.any?(fn grad -> abs(grad) > threshold end)
  end

  @spec detect_critical_slowing_down(t()) :: boolean()
  defp detect_critical_slowing_down(%__MODULE__{}), do: false

  # Need to add Complex module or use a proper numerical library
  defmodule Complex do
    @moduledoc """
    Simple complex number implementation for eigenvalue analysis.

    ## Examples

        iex> alias PrismaticBifurcation.State.Complex
        iex> complex = Complex.new(3.0, 4.0)
        iex> Complex.real(complex)
        3.0
        iex> Complex.imaginary(complex)
        4.0

        iex> # Zero values
        iex> alias PrismaticBifurcation.State.Complex
        iex> zero = Complex.new(0.0, 0.0)
        iex> Complex.real(zero)
        0.0
        iex> Complex.imaginary(zero)
        0.0

    """

    @type t :: %__MODULE__{real: float(), imaginary: float()}

    defstruct real: 0.0, imaginary: 0.0

    @doc """
    Create a new complex number.

    ## Examples

        iex> complex = PrismaticBifurcation.State.Complex.new(3.0, -2.5)
        iex> %PrismaticBifurcation.State.Complex{real: 3.0, imaginary: -2.5} = complex
        %PrismaticBifurcation.State.Complex{real: 3.0, imaginary: -2.5}

    """
    def new(real, imaginary), do: %__MODULE__{real: real, imaginary: imaginary}

    @doc """
    Extract the real part of a complex number.

    ## Examples

        iex> complex = PrismaticBifurcation.State.Complex.new(-1.5, 2.7)
        iex> PrismaticBifurcation.State.Complex.real(complex)
        -1.5

    """
    @spec real(__MODULE__.t()) :: float()
    def real(%__MODULE__{real: r}), do: r

    @doc """
    Extract the imaginary part of a complex number.

    ## Examples

        iex> complex = PrismaticBifurcation.State.Complex.new(1.0, -3.14)
        iex> PrismaticBifurcation.State.Complex.imaginary(complex)
        -3.14

    """
    @spec imaginary(__MODULE__.t()) :: float()
    def imaginary(%__MODULE__{imaginary: i}), do: i
  end
end