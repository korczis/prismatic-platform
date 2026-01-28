defmodule PrismaticMonteCarlo.Core.Meta.Validator do
  @moduledoc """
  Validation framework for Monte Carlo distributions and parameters.

  Provides a comprehensive set of validators for common constraints:
  - Numeric validations (positive, non-negative, range)
  - Probability validations
  - Integer validations
  - Vector validations
  - Composite validations
  - Custom validators

  ## Usage

      iex> Validator.validate_positive(5.0)
      :ok

      iex> Validator.validate_positive(-1.0)
      {:error, :must_be_positive}

      iex> Validator.validate_all([
      ...>   Validator.validate_positive(1.0),
      ...>   Validator.validate_probability(0.5)
      ...> ])
      :ok

  ## Validation Pipelines

  Use `validate_all/1` or the pipe-friendly `then_validate/2` for
  chaining validations:

      value
      |> Validator.validate_number()
      |> Validator.then_validate(&Validator.validate_positive/1)
      |> Validator.then_validate(&Validator.validate_range(&1, 0, 100))

  ## Custom Validators

  Create custom validators using the validation result protocol:

      def validate_even(n) do
        if rem(n, 2) == 0, do: :ok, else: {:error, :must_be_even}
      end
  """

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, term()}

  @typedoc "Validation function"
  @type validator :: (term() -> validation_result())

  # ============================================================================
  # Basic Numeric Validators
  # ============================================================================

  @doc """
  Validate that a value is a number.

  ## Examples

      iex> Validator.validate_number(42)
      :ok

      iex> Validator.validate_number("42")
      {:error, :must_be_number}
  """
  @spec validate_number(term()) :: validation_result()
  def validate_number(x) when is_number(x), do: :ok
  def validate_number(_), do: {:error, :must_be_number}

  @doc """
  Validate that a value is a positive number (> 0).

  ## Examples

      iex> Validator.validate_positive(5)
      :ok

      iex> Validator.validate_positive(0)
      {:error, :must_be_positive}
  """
  @spec validate_positive(number()) :: validation_result()
  def validate_positive(x) when is_number(x) and x > 0, do: :ok
  def validate_positive(x) when is_number(x), do: {:error, :must_be_positive}
  def validate_positive(_), do: {:error, :must_be_number}

  @doc """
  Validate that a value is non-negative (>= 0).

  ## Examples

      iex> Validator.validate_non_negative(0)
      :ok

      iex> Validator.validate_non_negative(-1)
      {:error, :must_be_non_negative}
  """
  @spec validate_non_negative(number()) :: validation_result()
  def validate_non_negative(x) when is_number(x) and x >= 0, do: :ok
  def validate_non_negative(x) when is_number(x), do: {:error, :must_be_non_negative}
  def validate_non_negative(_), do: {:error, :must_be_number}

  @doc """
  Validate that a value is finite (not infinity or NaN).

  ## Examples

      iex> Validator.validate_finite(1.0e308)
      :ok

      iex> Validator.validate_finite(:infinity)
      {:error, :must_be_finite}
  """
  @spec validate_finite(term()) :: validation_result()
  def validate_finite(x) when is_float(x) do
    # BEAM floats are always finite - IEEE 754 special values (Inf, NaN)
    # are not representable as Erlang/Elixir floats. The atoms :infinity
    # and :neg_infinity are handled by separate clauses below.
    :ok
  end

  def validate_finite(x) when is_integer(x), do: :ok
  def validate_finite(:infinity), do: {:error, :must_be_finite}
  def validate_finite(:neg_infinity), do: {:error, :must_be_finite}
  def validate_finite(_), do: {:error, :must_be_number}

  # ============================================================================
  # Probability Validators
  # ============================================================================

  @doc """
  Validate that a value is a valid probability [0, 1].

  ## Examples

      iex> Validator.validate_probability(0.5)
      :ok

      iex> Validator.validate_probability(1.5)
      {:error, :invalid_probability}
  """
  @spec validate_probability(number()) :: validation_result()
  def validate_probability(p) when is_number(p) and p >= 0 and p <= 1, do: :ok
  def validate_probability(p) when is_number(p), do: {:error, :invalid_probability}
  def validate_probability(_), do: {:error, :must_be_number}

  @doc """
  Validate that a value is a strict probability (0, 1) - exclusive.

  ## Examples

      iex> Validator.validate_strict_probability(0.5)
      :ok

      iex> Validator.validate_strict_probability(0)
      {:error, :probability_must_be_exclusive}
  """
  @spec validate_strict_probability(number()) :: validation_result()
  def validate_strict_probability(p) when is_number(p) and p > 0 and p < 1, do: :ok

  def validate_strict_probability(p) when is_number(p),
    do: {:error, :probability_must_be_exclusive}

  def validate_strict_probability(_), do: {:error, :must_be_number}

  # ============================================================================
  # Integer Validators
  # ============================================================================

  @doc """
  Validate that a value is an integer.

  ## Examples

      iex> Validator.validate_integer(42)
      :ok

      iex> Validator.validate_integer(42.0)
      {:error, :must_be_integer}
  """
  @spec validate_integer(term()) :: validation_result()
  def validate_integer(n) when is_integer(n), do: :ok
  def validate_integer(_), do: {:error, :must_be_integer}

  @doc """
  Validate that a value is a positive integer (> 0).

  ## Examples

      iex> Validator.validate_positive_integer(5)
      :ok

      iex> Validator.validate_positive_integer(0)
      {:error, :must_be_positive_integer}
  """
  @spec validate_positive_integer(term()) :: validation_result()
  def validate_positive_integer(n) when is_integer(n) and n > 0, do: :ok
  def validate_positive_integer(n) when is_integer(n), do: {:error, :must_be_positive_integer}
  def validate_positive_integer(_), do: {:error, :must_be_integer}

  @doc """
  Validate that a value is a non-negative integer (>= 0).

  ## Examples

      iex> Validator.validate_non_negative_integer(0)
      :ok

      iex> Validator.validate_non_negative_integer(-1)
      {:error, :must_be_non_negative_integer}
  """
  @spec validate_non_negative_integer(term()) :: validation_result()
  def validate_non_negative_integer(n) when is_integer(n) and n >= 0, do: :ok

  def validate_non_negative_integer(n) when is_integer(n),
    do: {:error, :must_be_non_negative_integer}

  def validate_non_negative_integer(_), do: {:error, :must_be_integer}

  # ============================================================================
  # Range Validators
  # ============================================================================

  @doc """
  Validate that a value is within a range [min, max] (inclusive).

  ## Examples

      iex> Validator.validate_range(5, 0, 10)
      :ok

      iex> Validator.validate_range(15, 0, 10)
      {:error, :out_of_range}
  """
  @spec validate_range(number(), number(), number()) :: validation_result()
  def validate_range(x, min, max) when is_number(x) and is_number(min) and is_number(max) do
    if x >= min and x <= max, do: :ok, else: {:error, :out_of_range}
  end

  def validate_range(_, _, _), do: {:error, :must_be_number}

  @doc """
  Validate that a value is strictly within a range (min, max) (exclusive).

  ## Examples

      iex> Validator.validate_range_exclusive(5, 0, 10)
      :ok

      iex> Validator.validate_range_exclusive(0, 0, 10)
      {:error, :out_of_range_exclusive}
  """
  @spec validate_range_exclusive(number(), number(), number()) :: validation_result()
  def validate_range_exclusive(x, min, max)
      when is_number(x) and is_number(min) and is_number(max) do
    if x > min and x < max, do: :ok, else: {:error, :out_of_range_exclusive}
  end

  def validate_range_exclusive(_, _, _), do: {:error, :must_be_number}

  @doc """
  Validate that a value is greater than a threshold.

  ## Examples

      iex> Validator.validate_greater_than(5, 3)
      :ok

      iex> Validator.validate_greater_than(3, 5)
      {:error, {:must_be_greater_than, 5}}
  """
  @spec validate_greater_than(number(), number()) :: validation_result()
  def validate_greater_than(x, threshold) when is_number(x) and is_number(threshold) do
    if x > threshold, do: :ok, else: {:error, {:must_be_greater_than, threshold}}
  end

  def validate_greater_than(_, _), do: {:error, :must_be_number}

  @doc """
  Validate that a value is less than a threshold.

  ## Examples

      iex> Validator.validate_less_than(3, 5)
      :ok

      iex> Validator.validate_less_than(5, 3)
      {:error, {:must_be_less_than, 3}}
  """
  @spec validate_less_than(number(), number()) :: validation_result()
  def validate_less_than(x, threshold) when is_number(x) and is_number(threshold) do
    if x < threshold, do: :ok, else: {:error, {:must_be_less_than, threshold}}
  end

  def validate_less_than(_, _), do: {:error, :must_be_number}

  # ============================================================================
  # Vector Validators
  # ============================================================================

  @doc """
  Validate that a value is a list of numbers.

  ## Examples

      iex> Validator.validate_numeric_vector([1, 2, 3])
      :ok

      iex> Validator.validate_numeric_vector([1, "2", 3])
      {:error, :must_be_numeric_vector}
  """
  @spec validate_numeric_vector(term()) :: validation_result()
  def validate_numeric_vector(v) when is_list(v) do
    if Enum.all?(v, &is_number/1), do: :ok, else: {:error, :must_be_numeric_vector}
  end

  def validate_numeric_vector(_), do: {:error, :must_be_list}

  @doc """
  Validate that a value is a vector of positive numbers.

  ## Examples

      iex> Validator.validate_positive_vector([1, 2, 3])
      :ok

      iex> Validator.validate_positive_vector([1, 0, 3])
      {:error, :all_values_must_be_positive}
  """
  @spec validate_positive_vector(term()) :: validation_result()
  def validate_positive_vector(v) when is_list(v) do
    cond do
      not Enum.all?(v, &is_number/1) -> {:error, :must_be_numeric_vector}
      not Enum.all?(v, &(&1 > 0)) -> {:error, :all_values_must_be_positive}
      true -> :ok
    end
  end

  def validate_positive_vector(_), do: {:error, :must_be_list}

  @doc """
  Validate that a value is a probability vector (sums to 1).

  ## Examples

      iex> Validator.validate_probability_vector([0.3, 0.3, 0.4])
      :ok

      iex> Validator.validate_probability_vector([0.3, 0.3, 0.3])
      {:error, :must_sum_to_one}
  """
  @spec validate_probability_vector(term()) :: validation_result()
  def validate_probability_vector(v) when is_list(v) do
    cond do
      v == [] ->
        {:error, :empty_vector}

      not Enum.all?(v, &is_number/1) ->
        {:error, :must_be_numeric_vector}

      Enum.any?(v, &(&1 < 0 or &1 > 1)) ->
        {:error, :values_must_be_probabilities}

      abs(Enum.sum(v) - 1.0) > 1.0e-10 ->
        {:error, :must_sum_to_one}

      true ->
        :ok
    end
  end

  def validate_probability_vector(_), do: {:error, :must_be_list}

  @doc """
  Validate vector length.

  ## Examples

      iex> Validator.validate_vector_length([1, 2, 3], 3)
      :ok

      iex> Validator.validate_vector_length([1, 2], 3)
      {:error, {:wrong_length, expected: 3, got: 2}}
  """
  @spec validate_vector_length(list(), non_neg_integer()) :: validation_result()
  def validate_vector_length(v, expected) when is_list(v) and is_integer(expected) do
    actual = length(v)

    if actual == expected do
      :ok
    else
      {:error, {:wrong_length, expected: expected, got: actual}}
    end
  end

  def validate_vector_length(_, _), do: {:error, :must_be_list}

  @doc """
  Validate minimum vector length.

  ## Examples

      iex> Validator.validate_min_length([1, 2, 3], 2)
      :ok

      iex> Validator.validate_min_length([1], 2)
      {:error, {:min_length_required, 2}}
  """
  @spec validate_min_length(list(), non_neg_integer()) :: validation_result()
  def validate_min_length(v, min) when is_list(v) and is_integer(min) do
    if length(v) >= min, do: :ok, else: {:error, {:min_length_required, min}}
  end

  def validate_min_length(_, _), do: {:error, :must_be_list}

  # ============================================================================
  # Comparison Validators
  # ============================================================================

  @doc """
  Validate that lower < upper (for bounds).

  ## Examples

      iex> Validator.validate_bounds(0, 10)
      :ok

      iex> Validator.validate_bounds(10, 5)
      {:error, :lower_must_be_less_than_upper}
  """
  @spec validate_bounds(number(), number()) :: validation_result()
  def validate_bounds(lower, upper) when is_number(lower) and is_number(upper) do
    if lower < upper, do: :ok, else: {:error, :lower_must_be_less_than_upper}
  end

  def validate_bounds(_, _), do: {:error, :must_be_numbers}

  @doc """
  Validate that a value equals an expected value.

  ## Examples

      iex> Validator.validate_equals(5, 5)
      :ok

      iex> Validator.validate_equals(5, 10)
      {:error, {:expected, 10, got: 5}}
  """
  @spec validate_equals(term(), term()) :: validation_result()
  def validate_equals(actual, expected) do
    if actual == expected, do: :ok, else: {:error, {:expected, expected, got: actual}}
  end

  @doc """
  Validate that a value does not equal a forbidden value.

  ## Examples

      iex> Validator.validate_not_equals(5, 0)
      :ok

      iex> Validator.validate_not_equals(0, 0)
      {:error, {:must_not_equal, 0}}
  """
  @spec validate_not_equals(term(), term()) :: validation_result()
  def validate_not_equals(actual, forbidden) do
    if actual != forbidden, do: :ok, else: {:error, {:must_not_equal, forbidden}}
  end

  # ============================================================================
  # Composite Validators
  # ============================================================================

  @doc """
  Combine multiple validation results.

  Returns `:ok` if all validations pass, otherwise returns
  `{:error, [reasons]}` with all failure reasons.

  ## Examples

      iex> Validator.validate_all([
      ...>   Validator.validate_positive(5),
      ...>   Validator.validate_integer(5)
      ...> ])
      :ok

      iex> Validator.validate_all([
      ...>   Validator.validate_positive(-1),
      ...>   Validator.validate_integer(1.5)
      ...> ])
      {:error, [:must_be_positive, :must_be_integer]}
  """
  @spec validate_all([validation_result()]) :: validation_result()
  def validate_all(validations) when is_list(validations) do
    errors =
      validations
      |> Enum.filter(&match?({:error, _}, &1))
      |> Enum.map(fn {:error, reason} -> reason end)

    if errors == [], do: :ok, else: {:error, errors}
  end

  @doc """
  Combine validations, returning first error (short-circuit).

  More efficient when early exit is desired.

  ## Examples

      iex> Validator.validate_first([
      ...>   Validator.validate_positive(5),
      ...>   Validator.validate_integer(5)
      ...> ])
      :ok

      iex> Validator.validate_first([
      ...>   Validator.validate_positive(-1),
      ...>   Validator.validate_integer(1.5)
      ...> ])
      {:error, :must_be_positive}
  """
  @spec validate_first([validation_result()]) :: validation_result()
  def validate_first(validations) when is_list(validations) do
    Enum.reduce_while(validations, :ok, fn
      :ok, _acc -> {:cont, :ok}
      {:error, _} = error, _acc -> {:halt, error}
    end)
  end

  @doc """
  Chain validation in a pipeline-friendly way.

  ## Examples

      iex> :ok |> Validator.then_validate(fn :ok -> Validator.validate_positive(5) end)
      :ok

      iex> {:error, :prev} |> Validator.then_validate(fn :ok -> Validator.validate_positive(5) end)
      {:error, :prev}
  """
  @spec then_validate(validation_result(), (validation_result() -> validation_result())) ::
          validation_result()
  def then_validate(:ok, next_validator) when is_function(next_validator, 1) do
    next_validator.(:ok)
  end

  def then_validate({:error, _} = error, _next_validator), do: error

  @doc """
  Apply multiple validators to a single value.

  ## Examples

      iex> Validator.validate_with(5, [
      ...>   &Validator.validate_number/1,
      ...>   &Validator.validate_positive/1
      ...> ])
      :ok
  """
  @spec validate_with(term(), [validator()]) :: validation_result()
  def validate_with(value, validators) when is_list(validators) do
    validators
    |> Enum.map(fn validator -> validator.(value) end)
    |> validate_first()
  end

  # ============================================================================
  # Named Validators (for error messages)
  # ============================================================================

  @doc """
  Validate with a named context for better error messages.

  ## Examples

      iex> Validator.validate_named(:std, 1.0, &Validator.validate_positive/1)
      :ok

      iex> Validator.validate_named(:std, -1.0, &Validator.validate_positive/1)
      {:error, {:std, :must_be_positive}}
  """
  @spec validate_named(atom(), term(), validator()) :: validation_result()
  def validate_named(name, value, validator) when is_atom(name) and is_function(validator, 1) do
    case validator.(value) do
      :ok -> :ok
      {:error, reason} -> {:error, {name, reason}}
    end
  end

  @doc """
  Validate multiple named parameters.

  ## Examples

      iex> Validator.validate_params([
      ...>   {:mean, 0.0, &Validator.validate_number/1},
      ...>   {:std, 1.0, &Validator.validate_positive/1}
      ...> ])
      :ok
  """
  @spec validate_params([{atom(), term(), validator()}]) :: validation_result()
  def validate_params(param_validators) when is_list(param_validators) do
    param_validators
    |> Enum.map(fn {name, value, validator} ->
      validate_named(name, value, validator)
    end)
    |> validate_all()
  end

  # ============================================================================
  # Custom Validator Builders
  # ============================================================================

  @doc """
  Create a validator that checks if value is one of allowed values.

  ## Examples

      iex> validator = Validator.one_of([:a, :b, :c])
      iex> validator.(:a)
      :ok

      iex> validator = Validator.one_of([:a, :b, :c])
      iex> validator.(:d)
      {:error, {:must_be_one_of, [:a, :b, :c]}}
  """
  @spec one_of(list()) :: validator()
  def one_of(allowed) when is_list(allowed) do
    fn value ->
      if value in allowed, do: :ok, else: {:error, {:must_be_one_of, allowed}}
    end
  end

  @doc """
  Create a validator that checks if value matches a predicate.

  ## Examples

      iex> validator = Validator.satisfies(&(&1 > 10), :must_be_greater_than_10)
      iex> validator.(15)
      :ok

      iex> validator = Validator.satisfies(&(&1 > 10), :must_be_greater_than_10)
      iex> validator.(5)
      {:error, :must_be_greater_than_10}
  """
  @spec satisfies((term() -> boolean()), atom()) :: validator()
  def satisfies(predicate, error_reason)
      when is_function(predicate, 1) and is_atom(error_reason) do
    fn value ->
      if predicate.(value), do: :ok, else: {:error, error_reason}
    end
  end

  @doc """
  Create a negated validator.

  ## Examples

      iex> validator = Validator.negate(&Validator.validate_positive/1, :must_not_be_positive)
      iex> validator.(-5)
      :ok

      iex> validator = Validator.negate(&Validator.validate_positive/1, :must_not_be_positive)
      iex> validator.(5)
      {:error, :must_not_be_positive}
  """
  @spec negate(validator(), atom()) :: validator()
  def negate(validator, error_reason) when is_function(validator, 1) and is_atom(error_reason) do
    fn value ->
      case validator.(value) do
        :ok -> {:error, error_reason}
        {:error, _} -> :ok
      end
    end
  end

  @doc """
  Create an optional validator (passes if nil, otherwise applies validator).

  ## Examples

      iex> validator = Validator.optional(&Validator.validate_positive/1)
      iex> validator.(nil)
      :ok

      iex> validator = Validator.optional(&Validator.validate_positive/1)
      iex> validator.(5)
      :ok
  """
  @spec optional(validator()) :: validator()
  def optional(validator) when is_function(validator, 1) do
    fn
      nil -> :ok
      value -> validator.(value)
    end
  end
end
