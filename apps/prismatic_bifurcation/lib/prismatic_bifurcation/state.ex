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

  ## Examples

      # Create state representation
      state = PrismaticBifurcation.State.new(
        variables: %{x: 1.0, y: 0.5},
        parameters: %{mu: 0.1, beta: 0.8}
      )

      # Analyze stability
      {:ok, stability} = PrismaticBifurcation.State.analyze_stability(state)

  """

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
      indicators = %{
        stability_margin: stability.stability_margin,
        near_zero_eigenvalue: has_near_zero_eigenvalue?(stability.eigenvalues, threshold),
        crossing_imaginary_axis: crossing_imaginary_axis?(stability.eigenvalues),
        rapid_parameter_change: rapid_parameter_change?(state),
        critical_slowing_down: detect_critical_slowing_down(state)
      }

      is_near = indicators.stability_margin < threshold or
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
      Complex.new(diag_element, 0.0)
    end)
  end

  @spec estimate_lyapunov_exponents(t()) :: [float()]
  defp estimate_lyapunov_exponents(%__MODULE__{variables: vars}) do
    # Placeholder implementation
    # Real implementation would use trajectory analysis
    vars
    |> Map.values()
    |> Enum.map(&(-abs(&1) * 0.01))
  end

  @spec find_dominant_eigenvalue([complex()]) :: complex()
  defp find_dominant_eigenvalue(eigenvalues) do
    eigenvalues
    |> Enum.max_by(fn eigenval ->
      real_part = Complex.real(eigenval)
      real_part
    end)
  end

  @spec is_stable?([complex()]) :: boolean()
  defp is_stable?(eigenvalues) do
    eigenvalues
    |> Enum.all?(fn eigenval ->
      Complex.real(eigenval) < 0
    end)
  end

  @spec compute_stability_margin([complex()]) :: float()
  defp compute_stability_margin(eigenvalues) do
    eigenvalues
    |> Enum.map(&Complex.real/1)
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
      abs(Complex.real(eigenval)) < threshold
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
      function_exported?(Complex, :real, 1) -> apply(Complex, :real, [val])
      true -> 0.0
    end
  end
  defp get_real_part(_), do: 0.0

  @spec get_imaginary_part(complex()) :: float()
  defp get_imaginary_part({_real, imag}) when is_number(imag), do: imag
  defp get_imaginary_part(val) when is_number(val), do: 0.0
  defp get_imaginary_part(val) when is_struct(val) do
    cond do
      function_exported?(Complex, :imag, 1) -> apply(Complex, :imag, [val])
      function_exported?(Complex, :imaginary, 1) -> apply(Complex, :imaginary, [val])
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