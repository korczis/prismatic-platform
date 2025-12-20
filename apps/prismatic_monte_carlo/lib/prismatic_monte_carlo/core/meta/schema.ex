defmodule PrismaticMonteCarlo.Core.Meta.Schema do
  @moduledoc """
  Schema definitions for distribution validation.

  Provides a declarative schema system for defining and validating
  distribution parameters with type constraints and custom rules.

  ## Features

  - Declarative schema definitions with `defschema/2` macro
  - Type-based validation (number, integer, probability, vector, etc.)
  - Constraint validation (greater than, less than, range, etc.)
  - Custom validation functions
  - Nested schema support
  - Error aggregation

  ## Usage

      defmodule MyDistribution do
        use PrismaticMonteCarlo.Core.Meta.Schema

        defschema :normal, [
          {:mean, :number, []},
          {:std, :number, [gt: 0]}
        ]
      end

      # Validate parameters
      Schema.validate_params(:normal, [mean: 0.0, std: 1.0])
      #=> :ok

      Schema.validate_params(:normal, [mean: 0.0, std: -1.0])
      #=> {:error, {:invalid_param, :std, :must_be_greater_than_0}}

  ## Schema Field Types

  - `:number` - Any numeric value
  - `:integer` - Integer only
  - `:positive` - Positive number (> 0)
  - `:non_negative` - Non-negative number (>= 0)
  - `:probability` - Value in [0, 1]
  - `:vector` - List of numbers
  - `:probability_vector` - List summing to 1
  - `:positive_vector` - List of positive numbers

  ## Constraints

  - `gt: value` - Greater than
  - `gte: value` - Greater than or equal
  - `lt: value` - Less than
  - `lte: value` - Less than or equal
  - `in: {min, max}` - Within range (inclusive)
  - `length: n` - Exact length (for vectors)
  - `min_length: n` - Minimum length
  - `custom: fn` - Custom validation function
  """

  alias PrismaticMonteCarlo.Core.Meta.Registry

  @typedoc "Field type specification"
  @type field_type ::
          :number
          | :integer
          | :positive
          | :non_negative
          | :probability
          | :vector
          | :probability_vector
          | :positive_vector
          | :any

  @typedoc "Constraint specification"
  @type constraint ::
          {:gt, number()}
          | {:gte, number()}
          | {:lt, number()}
          | {:lte, number()}
          | {:in, {number(), number()}}
          | {:length, non_neg_integer()}
          | {:min_length, non_neg_integer()}
          | {:custom, (term() -> :ok | {:error, term()})}

  @typedoc "Field definition"
  @type field_def :: {atom(), field_type(), [constraint()]}

  @typedoc "Schema definition"
  @type schema_def :: [field_def()]

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, term()}

  # ============================================================================
  # Schema Definition Macro
  # ============================================================================

  @doc """
  Define a distribution schema.

  This macro creates a function that returns the schema definition,
  enabling runtime introspection and validation.

  ## Parameters

  - `name` - Schema name atom
  - `fields` - List of field definitions as `{name, type, constraints}`

  ## Examples

      defschema :beta, [
        {:alpha, :positive, []},
        {:beta, :positive, []}
      ]

      defschema :binomial, [
        {:n, :integer, [gt: 0]},
        {:p, :probability, []}
      ]
  """
  defmacro defschema(name, fields) do
    quote do
      def unquote(:"schema_#{name}")() do
        unquote(fields)
      end

      def unquote(:"validate_#{name}")(params) do
        PrismaticMonteCarlo.Core.Meta.Schema.validate_schema(
          unquote(fields),
          params
        )
      end
    end
  end

  @doc """
  Use macro to import schema definition capabilities.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticMonteCarlo.Core.Meta.Schema, only: [defschema: 2]
    end
  end

  # ============================================================================
  # Built-in Schemas
  # ============================================================================

  @schemas %{
    uniform: [
      {:min, :number, []},
      {:max, :number, [gt: :min]}
    ],
    normal: [
      {:mean, :number, []},
      {:std, :positive, []}
    ],
    exponential: [
      {:rate, :positive, []}
    ],
    gamma: [
      {:shape, :positive, []},
      {:scale, :positive, []}
    ],
    beta: [
      {:alpha, :positive, []},
      {:beta, :positive, []}
    ],
    log_normal: [
      {:mu, :number, []},
      {:sigma, :positive, []}
    ],
    weibull: [
      {:shape, :positive, []},
      {:scale, :positive, []}
    ],
    cauchy: [
      {:location, :number, []},
      {:scale, :positive, []}
    ],
    pareto: [
      {:scale, :positive, []},
      {:shape, :positive, []}
    ],
    chi_squared: [
      {:df, :positive, []}
    ],
    student_t: [
      {:df, :positive, []}
    ],
    f_distribution: [
      {:df1, :positive, []},
      {:df2, :positive, []}
    ],
    triangular: [
      {:min, :number, []},
      {:mode, :number, [gte: :min, lte: :max]},
      {:max, :number, [gt: :min]}
    ],
    laplace: [
      {:location, :number, []},
      {:scale, :positive, []}
    ],
    gumbel: [
      {:location, :number, []},
      {:scale, :positive, []}
    ],
    bernoulli: [
      {:p, :probability, []}
    ],
    binomial: [
      {:n, :integer, [gt: 0]},
      {:p, :probability, []}
    ],
    poisson: [
      {:lambda, :positive, []}
    ],
    geometric: [
      {:p, :probability, [gt: 0]}
    ],
    negative_binomial: [
      {:r, :positive, []},
      {:p, :probability, [gt: 0]}
    ],
    hypergeometric: [
      {:population, :integer, [gt: 0]},
      {:successes, :integer, [gte: 0, lte: :population]},
      {:draws, :integer, [gte: 0, lte: :population]}
    ],
    multinomial: [
      {:n, :integer, [gt: 0]},
      {:probs, :probability_vector, []}
    ],
    dirichlet: [
      {:alpha, :positive_vector, []}
    ],
    von_mises: [
      {:mu, :number, [in: {-:math.pi(), :math.pi()}]},
      {:kappa, :non_negative, []}
    ],
    zipf: [
      {:s, :positive, []},
      {:n, :integer, [gt: 0]}
    ]
  }

  # ============================================================================
  # Public API - Schema Retrieval
  # ============================================================================

  @doc """
  Get schema definition for a distribution.

  ## Examples

      iex> Schema.get_schema(:normal)
      [{:mean, :number, []}, {:std, :positive, []}]

      iex> Schema.get_schema(:nonexistent)
      nil
  """
  @spec get_schema(atom()) :: schema_def() | nil
  def get_schema(distribution) do
    Map.get(@schemas, distribution)
  end

  @doc """
  List all distributions with defined schemas.

  ## Examples

      iex> Schema.list_schemas() |> length() >= 25
      true
  """
  @spec list_schemas() :: [atom()]
  def list_schemas do
    Map.keys(@schemas)
  end

  @doc """
  Check if a schema exists for a distribution.

  ## Examples

      iex> Schema.has_schema?(:normal)
      true
  """
  @spec has_schema?(atom()) :: boolean()
  def has_schema?(distribution) do
    Map.has_key?(@schemas, distribution)
  end

  # ============================================================================
  # Public API - Validation
  # ============================================================================

  @doc """
  Validate parameters against a distribution's schema.

  ## Parameters

  - `distribution` - Distribution name atom
  - `params` - Parameters as keyword list or map

  ## Returns

  - `:ok` - All parameters valid
  - `{:error, {:missing_params, [atom()]}}` - Required parameters missing
  - `{:error, {:invalid_param, atom(), reason}}` - Parameter validation failed

  ## Examples

      iex> Schema.validate_params(:normal, [mean: 0.0, std: 1.0])
      :ok

      iex> Schema.validate_params(:normal, [mean: 0.0])
      {:error, {:missing_params, [:std]}}

      iex> Schema.validate_params(:normal, [mean: 0.0, std: -1.0])
      {:error, {:invalid_param, :std, :must_be_positive}}
  """
  @spec validate_params(atom(), keyword() | map()) :: validation_result()
  def validate_params(distribution, params) do
    case get_schema(distribution) do
      nil ->
        # Fall back to registry-based validation
        validate_with_registry(distribution, params)

      schema ->
        validate_schema(schema, params)
    end
  end

  @doc """
  Validate parameters against a schema definition.

  ## Examples

      iex> schema = [{:x, :positive, []}]
      iex> Schema.validate_schema(schema, [x: 5.0])
      :ok
  """
  @spec validate_schema(schema_def(), keyword() | map()) :: validation_result()
  def validate_schema(schema, params) when is_map(params) do
    validate_schema(schema, Enum.to_list(params))
  end

  def validate_schema(schema, params) when is_list(params) do
    # Check for missing required parameters
    required = Enum.map(schema, &elem(&1, 0))
    provided = Keyword.keys(params)
    missing = required -- provided

    if not Enum.empty?(missing) do
      {:error, {:missing_params, missing}}
    else
      # Validate each parameter
      validate_all_fields(schema, params)
    end
  end

  @doc """
  Validate a single field against its type and constraints.

  ## Examples

      iex> Schema.validate_field(:positive, 5.0, [])
      :ok

      iex> Schema.validate_field(:positive, -1.0, [])
      {:error, :must_be_positive}
  """
  @spec validate_field(field_type(), term(), [constraint()]) :: validation_result()
  def validate_field(type, value, constraints) do
    with :ok <- validate_type(type, value),
         :ok <- validate_constraints(constraints, value) do
      :ok
    end
  end

  # ============================================================================
  # Public API - Introspection
  # ============================================================================

  @doc """
  Get the required parameter names for a distribution.

  ## Examples

      iex> Schema.required_params(:normal)
      [:mean, :std]

      iex> Schema.required_params(:triangular)
      [:min, :mode, :max]
  """
  @spec required_params(atom()) :: [atom()] | nil
  def required_params(distribution) do
    case get_schema(distribution) do
      nil ->
        Registry.params_for(distribution)

      schema ->
        Enum.map(schema, &elem(&1, 0))
    end
  end

  @doc """
  Get type information for a parameter.

  ## Examples

      iex> Schema.param_type(:normal, :std)
      :positive

      iex> Schema.param_type(:bernoulli, :p)
      :probability
  """
  @spec param_type(atom(), atom()) :: field_type() | nil
  def param_type(distribution, param) do
    case get_schema(distribution) do
      nil ->
        nil

      schema ->
        case Enum.find(schema, fn {name, _type, _constraints} -> name == param end) do
          {_name, type, _constraints} -> type
          nil -> nil
        end
    end
  end

  @doc """
  Get constraints for a parameter.

  ## Examples

      iex> Schema.param_constraints(:binomial, :n)
      [gt: 0]
  """
  @spec param_constraints(atom(), atom()) :: [constraint()] | nil
  def param_constraints(distribution, param) do
    case get_schema(distribution) do
      nil ->
        nil

      schema ->
        case Enum.find(schema, fn {name, _type, _constraints} -> name == param end) do
          {_name, _type, constraints} -> constraints
          nil -> nil
        end
    end
  end

  @doc """
  Generate a human-readable description of a schema.

  ## Examples

      iex> Schema.describe(:normal)
      "normal(mean: number, std: positive > 0)"
  """
  @spec describe(atom()) :: String.t()
  def describe(distribution) do
    case get_schema(distribution) do
      nil ->
        "Unknown distribution: #{distribution}"

      schema ->
        params_desc =
          schema
          |> Enum.map(&describe_field/1)
          |> Enum.join(", ")

        "#{distribution}(#{params_desc})"
    end
  end

  # ============================================================================
  # Private Functions - Type Validation
  # ============================================================================

  defp validate_type(:any, _value), do: :ok

  defp validate_type(:number, value) when is_number(value), do: :ok
  defp validate_type(:number, _), do: {:error, :must_be_number}

  defp validate_type(:integer, value) when is_integer(value), do: :ok
  defp validate_type(:integer, _), do: {:error, :must_be_integer}

  defp validate_type(:positive, value) when is_number(value) and value > 0, do: :ok
  defp validate_type(:positive, value) when is_number(value), do: {:error, :must_be_positive}
  defp validate_type(:positive, _), do: {:error, :must_be_number}

  defp validate_type(:non_negative, value) when is_number(value) and value >= 0, do: :ok

  defp validate_type(:non_negative, value) when is_number(value),
    do: {:error, :must_be_non_negative}

  defp validate_type(:non_negative, _), do: {:error, :must_be_number}

  defp validate_type(:probability, value) when is_number(value) and value >= 0 and value <= 1,
    do: :ok

  defp validate_type(:probability, value) when is_number(value),
    do: {:error, :must_be_probability}

  defp validate_type(:probability, _), do: {:error, :must_be_number}

  defp validate_type(:vector, value) when is_list(value) do
    if Enum.all?(value, &is_number/1), do: :ok, else: {:error, :must_be_numeric_vector}
  end

  defp validate_type(:vector, _), do: {:error, :must_be_list}

  defp validate_type(:probability_vector, value) when is_list(value) do
    cond do
      not Enum.all?(value, &is_number/1) ->
        {:error, :must_be_numeric_vector}

      Enum.any?(value, &(&1 < 0 or &1 > 1)) ->
        {:error, :values_must_be_probabilities}

      abs(Enum.sum(value) - 1.0) > 1.0e-10 ->
        {:error, :must_sum_to_one}

      true ->
        :ok
    end
  end

  defp validate_type(:probability_vector, _), do: {:error, :must_be_list}

  defp validate_type(:positive_vector, value) when is_list(value) do
    cond do
      not Enum.all?(value, &is_number/1) ->
        {:error, :must_be_numeric_vector}

      Enum.any?(value, &(&1 <= 0)) ->
        {:error, :values_must_be_positive}

      true ->
        :ok
    end
  end

  defp validate_type(:positive_vector, _), do: {:error, :must_be_list}

  # ============================================================================
  # Private Functions - Constraint Validation
  # ============================================================================

  defp validate_constraints([], _value), do: :ok

  defp validate_constraints([constraint | rest], value) do
    case validate_constraint(constraint, value) do
      :ok -> validate_constraints(rest, value)
      error -> error
    end
  end

  defp validate_constraint({:gt, threshold}, value) when is_number(value) do
    if value > threshold, do: :ok, else: {:error, {:must_be_greater_than, threshold}}
  end

  defp validate_constraint({:gte, threshold}, value) when is_number(value) do
    if value >= threshold, do: :ok, else: {:error, {:must_be_at_least, threshold}}
  end

  defp validate_constraint({:lt, threshold}, value) when is_number(value) do
    if value < threshold, do: :ok, else: {:error, {:must_be_less_than, threshold}}
  end

  defp validate_constraint({:lte, threshold}, value) when is_number(value) do
    if value <= threshold, do: :ok, else: {:error, {:must_be_at_most, threshold}}
  end

  defp validate_constraint({:in, {min, max}}, value) when is_number(value) do
    if value >= min and value <= max, do: :ok, else: {:error, {:must_be_in_range, min, max}}
  end

  defp validate_constraint({:length, n}, value) when is_list(value) do
    if length(value) == n, do: :ok, else: {:error, {:must_have_length, n}}
  end

  defp validate_constraint({:min_length, n}, value) when is_list(value) do
    if length(value) >= n, do: :ok, else: {:error, {:must_have_min_length, n}}
  end

  defp validate_constraint({:custom, func}, value) when is_function(func, 1) do
    func.(value)
  end

  # Reference constraints (gt: :min, lte: :max, etc.) - skip for now, need context
  defp validate_constraint({_op, ref}, _value) when is_atom(ref), do: :ok

  defp validate_constraint(_constraint, _value), do: :ok

  # ============================================================================
  # Private Functions - Field Validation
  # ============================================================================

  defp validate_all_fields([], _params), do: :ok

  defp validate_all_fields([{name, type, constraints} | rest], params) do
    value = Keyword.get(params, name)

    case validate_field(type, value, resolve_constraints(constraints, params)) do
      :ok ->
        validate_all_fields(rest, params)

      {:error, reason} ->
        {:error, {:invalid_param, name, reason}}
    end
  end

  defp resolve_constraints(constraints, params) do
    Enum.map(constraints, fn
      {:gt, ref} when is_atom(ref) -> {:gt, Keyword.get(params, ref, 0)}
      {:gte, ref} when is_atom(ref) -> {:gte, Keyword.get(params, ref, 0)}
      {:lt, ref} when is_atom(ref) -> {:lt, Keyword.get(params, ref, 0)}
      {:lte, ref} when is_atom(ref) -> {:lte, Keyword.get(params, ref, 0)}
      other -> other
    end)
  end

  # ============================================================================
  # Private Functions - Registry Fallback
  # ============================================================================

  defp validate_with_registry(distribution, params) do
    required = Registry.params_for(distribution) || []
    provided = if is_map(params), do: Map.keys(params), else: Keyword.keys(params)
    missing = required -- provided

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_params, missing}}
    end
  end

  # ============================================================================
  # Private Functions - Description
  # ============================================================================

  defp describe_field({name, type, constraints}) do
    type_str = Atom.to_string(type)

    constraint_str =
      constraints
      |> Enum.map(&describe_constraint/1)
      |> Enum.join(", ")

    if constraint_str == "" do
      "#{name}: #{type_str}"
    else
      "#{name}: #{type_str} #{constraint_str}"
    end
  end

  defp describe_constraint({:gt, v}), do: "> #{v}"
  defp describe_constraint({:gte, v}), do: ">= #{v}"
  defp describe_constraint({:lt, v}), do: "< #{v}"
  defp describe_constraint({:lte, v}), do: "<= #{v}"
  defp describe_constraint({:in, {a, b}}), do: "in [#{a}, #{b}]"
  defp describe_constraint({:length, n}), do: "length = #{n}"
  defp describe_constraint({:min_length, n}), do: "length >= #{n}"
  defp describe_constraint({:custom, _}), do: "custom"
  defp describe_constraint(_), do: ""
end
