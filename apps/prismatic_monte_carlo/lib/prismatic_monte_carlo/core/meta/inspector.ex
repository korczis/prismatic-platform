defmodule PrismaticMonteCarlo.Core.Meta.Inspector do
  @moduledoc """
  Runtime introspection for distributions.

  Provides deep inspection capabilities for distribution instances:
  - Parameter extraction and analysis
  - Capability detection (sampling, PDF, CDF, quantile, etc.)
  - Validation status
  - Type inference
  - Module introspection

  ## Usage

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> Inspector.info(dist)
      %{module: PrismaticMonteCarlo.Distributions.Normal, type: :continuous, ...}

      iex> Inspector.capabilities(dist)
      [:sampling, :pdf, :cdf, :quantile, :statistics]

      iex> Inspector.validate(dist)
      :ok

  ## Introspection Levels

  - **Basic**: Module, type, parameters
  - **Capabilities**: Available functions (PDF, CDF, quantile, etc.)
  - **Validation**: Parameter validity checking
  - **Deep**: Full analysis including statistics and numerical properties
  """

  alias PrismaticMonteCarlo.Core.Meta.Registry

  @typedoc "Capability type"
  @type capability ::
          :sampling
          | :batch_sampling
          | :pdf
          | :cdf
          | :quantile
          | :statistics
          | :entropy
          | :moment_generating
          | :characteristic
          | :validation

  @typedoc "Inspection result map"
  @type inspection_result :: %{
          module: module(),
          type: atom(),
          params: map(),
          valid: :ok | {:error, term()},
          capabilities: [capability()]
        }

  # ============================================================================
  # Public API - Basic Introspection
  # ============================================================================

  @doc """
  Get comprehensive information about a distribution.

  ## Parameters

  - `dist` - Distribution name atom or distribution struct

  ## Returns

  Map containing:
  - `:module` - Implementation module
  - `:type` - Distribution type (:continuous, :discrete, etc.)
  - `:params` - Parameter values (for structs) or parameter names (for atoms)
  - `:valid` - Validation result
  - `:capabilities` - List of available capabilities

  ## Examples

      iex> Inspector.info(:normal)
      %{module: PrismaticMonteCarlo.Distributions.Normal, type: :continuous, params: [:mean, :std], ...}

      iex> dist = Normal.new(mean: 100.0, std: 15.0)
      iex> info = Inspector.info(dist)
      iex> info.params
      %{mean: 100.0, std: 15.0}
  """
  @spec info(atom() | struct()) :: map()
  def info(dist) when is_atom(dist) do
    case Registry.get(dist) do
      nil ->
        %{
          error: :unknown_distribution,
          name: dist,
          suggestion: suggest_similar(dist)
        }

      meta ->
        Map.merge(meta, %{
          name: dist,
          capabilities: capabilities(dist)
        })
    end
  end

  def info(%{__struct__: module} = dist) do
    name = infer_name(module)

    %{
      module: module,
      name: name,
      type: infer_type(module),
      params: extract_params(dist),
      valid: validate(dist),
      capabilities: capabilities(dist),
      description: Registry.description_for(name),
      support: Registry.support_for(name)
    }
  end

  @doc """
  Extract parameters from a distribution struct.

  ## Examples

      iex> dist = Normal.new(mean: 5.0, std: 2.0)
      iex> Inspector.extract_params(dist)
      %{mean: 5.0, std: 2.0}
  """
  @spec extract_params(struct()) :: map()
  def extract_params(%{__struct__: _} = dist) do
    dist
    |> Map.from_struct()
    |> Map.drop([:__meta__, :__struct__])
  end

  @doc """
  Get the module of a distribution struct.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> Inspector.get_module(dist)
      PrismaticMonteCarlo.Distributions.Normal
  """
  @spec get_module(struct()) :: module()
  def get_module(%{__struct__: module}), do: module

  # ============================================================================
  # Public API - Validation
  # ============================================================================

  @doc """
  Validate a distribution's parameters.

  Checks if:
  - All required parameters are present
  - Parameters satisfy their constraints
  - Module-specific validation passes

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> Inspector.validate(dist)
      :ok

      iex> dist = Normal.new(mean: 0.0, std: -1.0)
      iex> Inspector.validate(dist)
      {:error, :std_must_be_positive}
  """
  @spec validate(struct()) :: :ok | {:error, term()}
  def validate(%{__struct__: module} = dist) do
    cond do
      function_exported?(module, :validate, 1) ->
        module.validate(dist)

      function_exported?(module, :valid?, 1) ->
        if module.valid?(dist), do: :ok, else: {:error, :invalid_parameters}

      true ->
        validate_with_registry(dist)
    end
  end

  @doc """
  Check if a distribution is valid.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> Inspector.valid?(dist)
      true
  """
  @spec valid?(struct()) :: boolean()
  def valid?(dist) do
    validate(dist) == :ok
  end

  @doc """
  Get detailed validation errors for a distribution.

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: -1.0)
      iex> Inspector.validation_errors(dist)
      [{:std, :must_be_positive}]
  """
  @spec validation_errors(struct()) :: [{atom(), atom()}]
  def validation_errors(%{__struct__: _module} = dist) do
    name = infer_name(dist)
    params = extract_params(dist)
    constraints = Registry.constraints_for(name) || []

    Enum.flat_map(constraints, fn {param, constraint} ->
      value = Map.get(params, param)

      case check_constraint(value, constraint) do
        :ok -> []
        {:error, reason} -> [{param, reason}]
      end
    end)
  end

  # ============================================================================
  # Public API - Capabilities
  # ============================================================================

  @doc """
  Detect capabilities of a distribution.

  Inspects the module to determine which operations are available.

  ## Capability Types

  - `:sampling` - Can generate random samples
  - `:batch_sampling` - Optimized batch sampling
  - `:pdf` - Probability density/mass function
  - `:cdf` - Cumulative distribution function
  - `:quantile` - Inverse CDF
  - `:statistics` - Mean, variance, etc.
  - `:entropy` - Shannon entropy
  - `:moment_generating` - Moment generating function
  - `:characteristic` - Characteristic function
  - `:validation` - Parameter validation

  ## Examples

      iex> Inspector.capabilities(:normal)
      [:sampling, :batch_sampling, :pdf, :cdf, :quantile, :statistics, :validation]
  """
  @spec capabilities(atom() | struct()) :: [capability()]
  def capabilities(dist) when is_atom(dist) do
    case Registry.module_for(dist) do
      nil -> []
      module -> inspect_module_capabilities(module)
    end
  end

  def capabilities(%{__struct__: module}) do
    inspect_module_capabilities(module)
  end

  @doc """
  Check if a distribution has a specific capability.

  ## Examples

      iex> Inspector.has_capability?(:normal, :pdf)
      true

      iex> Inspector.has_capability?(:normal, :moment_generating)
      false
  """
  @spec has_capability?(atom() | struct(), capability()) :: boolean()
  def has_capability?(dist, capability) do
    capability in capabilities(dist)
  end

  @doc """
  Get all distributions that have a specific capability.

  ## Examples

      iex> Inspector.with_capability(:entropy) |> length() > 0
      true
  """
  @spec with_capability(capability()) :: [atom()]
  def with_capability(capability) do
    Registry.list_all()
    |> Enum.filter(&has_capability?(&1, capability))
  end

  # ============================================================================
  # Public API - Deep Inspection
  # ============================================================================

  @doc """
  Perform deep inspection of a distribution instance.

  Includes all basic info plus:
  - Computed statistics (if valid)
  - Numerical properties
  - Memory footprint estimate

  ## Examples

      iex> dist = Normal.new(mean: 0.0, std: 1.0)
      iex> deep = Inspector.deep_inspect(dist)
      iex> deep.statistics.mean
      0.0
  """
  @spec deep_inspect(struct()) :: map()
  def deep_inspect(%{__struct__: module} = dist) do
    base_info = info(dist)

    statistics =
      if base_info.valid == :ok and has_capability?(dist, :statistics) do
        try do
          if function_exported?(module, :statistics, 1) do
            module.statistics(dist)
          else
            compute_basic_statistics(dist, module)
          end
        rescue
          _ -> %{error: :statistics_computation_failed}
        end
      else
        nil
      end

    numerical_properties = compute_numerical_properties(dist, module, base_info.valid)

    Map.merge(base_info, %{
      statistics: statistics,
      numerical_properties: numerical_properties,
      memory_bytes: estimate_memory(dist),
      struct_fields: Map.keys(Map.from_struct(dist))
    })
  end

  @doc """
  Compare two distributions.

  ## Examples

      iex> d1 = Normal.new(mean: 0.0, std: 1.0)
      iex> d2 = Normal.new(mean: 0.0, std: 2.0)
      iex> Inspector.compare(d1, d2)
      %{same_type: true, same_module: true, param_diff: %{std: {1.0, 2.0}}, ...}
  """
  @spec compare(struct(), struct()) :: map()
  def compare(%{__struct__: mod1} = dist1, %{__struct__: mod2} = dist2) do
    params1 = extract_params(dist1)
    params2 = extract_params(dist2)

    param_diff =
      if mod1 == mod2 do
        Map.keys(params1)
        |> Enum.map(fn k -> {k, {Map.get(params1, k), Map.get(params2, k)}} end)
        |> Enum.filter(fn {_k, {v1, v2}} -> v1 != v2 end)
        |> Enum.into(%{})
      else
        %{incompatible: true}
      end

    %{
      same_type: infer_type(mod1) == infer_type(mod2),
      same_module: mod1 == mod2,
      param_diff: param_diff,
      capabilities_diff: %{
        only_in_first: capabilities(dist1) -- capabilities(dist2),
        only_in_second: capabilities(dist2) -- capabilities(dist1)
      }
    }
  end

  @doc """
  Get the function arity map for a distribution module.

  ## Examples

      iex> arities = Inspector.function_arities(Normal)
      iex> Map.get(arities, :sample)
      1
  """
  @spec function_arities(module()) :: %{atom() => non_neg_integer()}
  def function_arities(module) do
    module.__info__(:functions)
    |> Enum.into(%{})
  end

  # ============================================================================
  # Public API - Module Introspection
  # ============================================================================

  @doc """
  Introspect a distribution module directly.

  ## Examples

      iex> Inspector.introspect_module(PrismaticMonteCarlo.Distributions.Normal)
      %{behaviours: [...], exports: [...], ...}
  """
  @spec introspect_module(module()) :: map()
  def introspect_module(module) do
    exports = module.__info__(:functions)

    behaviours =
      try do
        module.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()
      rescue
        _ -> []
      end

    %{
      module: module,
      exports: exports,
      behaviours: behaviours,
      callbacks: detect_callbacks(module),
      has_struct: function_exported?(module, :__struct__, 0),
      documented: has_moduledoc?(module)
    }
  end

  # ============================================================================
  # Private Functions - Inference
  # ============================================================================

  defp infer_type(module) do
    name = infer_name(module)
    Registry.type_for(name) || infer_type_from_module_name(module)
  end

  defp infer_name(module) when is_atom(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.to_existing_atom()
  end

  defp infer_name(%{__struct__: module}), do: infer_name(module)

  defp infer_type_from_module_name(module) do
    name = Module.split(module) |> List.last() |> String.downcase()

    cond do
      String.contains?(name, [
        "bernoulli",
        "binomial",
        "poisson",
        "geometric",
        "hypergeometric",
        "zipf"
      ]) ->
        :discrete

      String.contains?(name, ["multinomial", "dirichlet"]) ->
        :multivariate

      String.contains?(name, ["von_mises", "vonmises"]) ->
        :circular

      true ->
        :continuous
    end
  end

  defp suggest_similar(name) do
    name_str = Atom.to_string(name)

    Registry.list_all()
    |> Enum.map(fn dist ->
      dist_str = Atom.to_string(dist)
      {dist, String.jaro_distance(name_str, dist_str)}
    end)
    |> Enum.filter(fn {_dist, score} -> score > 0.6 end)
    |> Enum.sort_by(fn {_dist, score} -> score end, :desc)
    |> Enum.take(3)
    |> Enum.map(&elem(&1, 0))
  end

  # ============================================================================
  # Private Functions - Capabilities
  # ============================================================================

  defp inspect_module_capabilities(module) do
    exports = module.__info__(:functions)

    []
    |> maybe_add(:sampling, has_export?(exports, :sample, 1))
    |> maybe_add(:batch_sampling, has_export?(exports, :sample_n, 2))
    |> maybe_add(:pdf, has_export?(exports, :pdf, 2))
    |> maybe_add(:cdf, has_export?(exports, :cdf, 2))
    |> maybe_add(:quantile, has_export?(exports, :quantile, 2))
    |> maybe_add(
      :statistics,
      has_export?(exports, :mean, 1) or has_export?(exports, :statistics, 1)
    )
    |> maybe_add(:entropy, has_export?(exports, :entropy, 1))
    |> maybe_add(:moment_generating, has_export?(exports, :mgf, 2))
    |> maybe_add(:characteristic, has_export?(exports, :cf, 2))
    |> maybe_add(
      :validation,
      has_export?(exports, :validate, 1) or has_export?(exports, :valid?, 1)
    )
  end

  defp has_export?(exports, name, arity) do
    Enum.any?(exports, fn {n, a} -> n == name and a == arity end)
  end

  defp maybe_add(list, cap, true), do: [cap | list]
  defp maybe_add(list, _cap, false), do: list

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_with_registry(%{__struct__: _} = dist) do
    errors = validation_errors(dist)

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  defp check_constraint(_value, :any), do: :ok

  defp check_constraint(value, {:gt, 0}) do
    if is_number(value) and value > 0, do: :ok, else: {:error, :must_be_positive}
  end

  defp check_constraint(value, {:gt, threshold}) do
    if is_number(value) and value > threshold,
      do: :ok,
      else: {:error, {:must_be_greater_than, threshold}}
  end

  defp check_constraint(value, {:gte, threshold}) do
    if is_number(value) and value >= threshold,
      do: :ok,
      else: {:error, {:must_be_at_least, threshold}}
  end

  defp check_constraint(value, {:in, min, max}) do
    if is_number(value) and value >= min and value <= max,
      do: :ok,
      else: {:error, {:must_be_in_range, min, max}}
  end

  defp check_constraint(value, {:between, :min, :max}) do
    # Special case for mode in triangular - needs context
    if is_number(value), do: :ok, else: {:error, :must_be_numeric}
  end

  defp check_constraint(value, {:integer, inner_constraint}) do
    if is_integer(value) do
      check_constraint(value, inner_constraint)
    else
      {:error, :must_be_integer}
    end
  end

  defp check_constraint(value, :probability_vector) do
    if is_list(value) and Enum.all?(value, &is_number/1) do
      sum = Enum.sum(value)
      if abs(sum - 1.0) < 1.0e-10, do: :ok, else: {:error, :must_sum_to_one}
    else
      {:error, :must_be_numeric_list}
    end
  end

  defp check_constraint(value, :positive_vector) do
    if is_list(value) and Enum.all?(value, fn v -> is_number(v) and v > 0 end) do
      :ok
    else
      {:error, :all_values_must_be_positive}
    end
  end

  defp check_constraint(_value, _constraint), do: :ok

  # ============================================================================
  # Private Functions - Deep Inspection
  # ============================================================================

  defp compute_basic_statistics(dist, module) do
    stats = %{}

    stats =
      if function_exported?(module, :mean, 1) do
        Map.put(stats, :mean, module.mean(dist))
      else
        stats
      end

    stats =
      if function_exported?(module, :variance, 1) do
        Map.put(stats, :variance, module.variance(dist))
      else
        stats
      end

    stats =
      if function_exported?(module, :std_dev, 1) do
        Map.put(stats, :std_dev, module.std_dev(dist))
      else
        case Map.get(stats, :variance) do
          nil -> stats
          var -> Map.put(stats, :std_dev, :math.sqrt(var))
        end
      end

    stats
  end

  defp compute_numerical_properties(dist, module, :ok) do
    %{
      is_symmetric: check_symmetry(dist, module),
      is_bounded: check_bounded(dist),
      is_unimodal: check_unimodal(dist, module),
      has_finite_moments: check_finite_moments(dist, module)
    }
  end

  defp compute_numerical_properties(_dist, _module, _invalid) do
    %{error: :invalid_distribution}
  end

  defp check_symmetry(dist, module) do
    if function_exported?(module, :skewness, 1) do
      try do
        skew = module.skewness(dist)
        abs(skew) < 1.0e-10
      rescue
        _ -> nil
      end
    else
      nil
    end
  end

  defp check_bounded(dist) do
    name = infer_name(dist)

    case Registry.support_for(name) do
      {a, b} when is_number(a) and is_number(b) -> true
      {:param, :param} -> true
      _ -> false
    end
  end

  defp check_unimodal(dist, module) do
    if function_exported?(module, :mode, 1) do
      try do
        mode = module.mode(dist)
        not is_nil(mode) and not is_list(mode)
      rescue
        _ -> nil
      end
    else
      nil
    end
  end

  defp check_finite_moments(_dist, _module) do
    # Cauchy and some heavy-tailed distributions don't have finite moments
    # This would require deeper analysis
    nil
  end

  defp estimate_memory(dist) do
    # Rough estimate based on struct size
    params = extract_params(dist)
    # Base struct overhead + per-field overhead
    base = 64
    per_field = 16

    base + map_size(params) * per_field
  end

  defp detect_callbacks(module) do
    try do
      module.__info__(:attributes)
      |> Keyword.get_values(:callback)
      |> List.flatten()
    rescue
      _ -> []
    end
  end

  defp has_moduledoc?(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, :elixir, _, %{"en" => _}, _, _} -> true
      _ -> false
    end
  rescue
    _ -> false
  end
end
