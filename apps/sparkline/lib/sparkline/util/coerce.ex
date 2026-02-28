defmodule Sparkline.Util.Coerce do
  @moduledoc """
  Safe type coercion utilities for defensive programming.

  Provides functions to safely convert values to specific types
  without raising exceptions. Designed for handling untrusted
  or inconsistent data from external sources (APIs, mock providers, etc).
  """

  @doc """
  Safely converts a value to a float with a default fallback.

  ## Parameters
    - `value` - The value to convert
    - `default` - Default value if conversion fails (defaults to 0.0)

  ## Examples

      iex> Sparkline.Util.Coerce.to_float(3.14)
      3.14

      iex> Sparkline.Util.Coerce.to_float("3.14")
      3.14

      iex> Sparkline.Util.Coerce.to_float("42")
      42.0

      iex> Sparkline.Util.Coerce.to_float(42)
      42.0

      iex> Sparkline.Util.Coerce.to_float("N/A", 0.0)
      0.0

      iex> Sparkline.Util.Coerce.to_float("70%", 0.7)
      0.7

      iex> Sparkline.Util.Coerce.to_float("$0.01", 0.01)
      0.01

      iex> Sparkline.Util.Coerce.to_float(nil, 1.0)
      1.0

      iex> Sparkline.Util.Coerce.to_float(%Decimal{sign: 1, coef: 314, exp: -2})
      3.14
  """
  @spec to_float(any(), float()) :: float()
  def to_float(value, default \\ 0.0)

  # Already a float
  def to_float(value, _default) when is_float(value), do: value

  # Integer - convert to float
  def to_float(value, _default) when is_integer(value), do: value / 1.0

  # Decimal - convert to float
  def to_float(%Decimal{} = value, _default), do: Decimal.to_float(value)

  # String - try to parse
  def to_float(value, default) when is_binary(value) do
    value = String.trim(value)

    cond do
      # Empty string
      value == "" ->
        default

      # Common non-numeric patterns
      value in ["N/A", "n/a", "NA", "null", "nil", "-", "--", "undefined"] ->
        default

      # Percentage like "70%" - extract number and divide by 100
      String.ends_with?(value, "%") ->
        value
        |> String.trim_trailing("%")
        |> String.trim()
        |> to_float(default)
        |> case do
          ^default -> default
          num -> num / 100.0
        end

      # Currency like "$0.01" - strip currency symbols
      String.match?(value, ~r/^[$€£¥₹]/u) ->
        value
        |> String.replace(~r/^[$€£¥₹,\s]+/u, "")
        |> String.trim()
        |> to_float(default)

      # Try parsing as float first
      true ->
        case Float.parse(value) do
          {float_val, _rest} ->
            float_val

          :error ->
            # Try as integer (handles "42" without decimal point)
            case Integer.parse(value) do
              {int_val, _rest} -> int_val / 1.0
              :error -> default
            end
        end
    end
  end

  # Nil - return default
  def to_float(nil, default), do: default

  # Anything else - return default
  def to_float(_value, default), do: default

  @doc """
  Safely converts a value to an integer with a default fallback.

  ## Examples

      iex> Sparkline.Util.Coerce.to_integer(42)
      42

      iex> Sparkline.Util.Coerce.to_integer("42")
      42

      iex> Sparkline.Util.Coerce.to_integer(3.14)
      3

      iex> Sparkline.Util.Coerce.to_integer("N/A", 0)
      0
  """
  @spec to_integer(any(), integer()) :: integer()
  def to_integer(value, default \\ 0)

  def to_integer(value, _default) when is_integer(value), do: value

  def to_integer(value, _default) when is_float(value), do: trunc(value)

  def to_integer(%Decimal{} = value, _default), do: value |> Decimal.to_float() |> trunc()

  def to_integer(value, default) when is_binary(value) do
    value = String.trim(value)

    cond do
      value == "" ->
        default

      value in ["N/A", "n/a", "NA", "null", "nil", "-", "--"] ->
        default

      true ->
        case Integer.parse(value) do
          {int_val, _rest} ->
            int_val

          :error ->
            case Float.parse(value) do
              {float_val, _rest} -> trunc(float_val)
              :error -> default
            end
        end
    end
  end

  def to_integer(nil, default), do: default
  def to_integer(_value, default), do: default

  @doc """
  Safely converts a value to a string.

  ## Examples

      iex> Sparkline.Util.Coerce.to_string("hello")
      "hello"

      iex> Sparkline.Util.Coerce.to_string(42)
      "42"

      iex> Sparkline.Util.Coerce.to_string(nil, "default")
      "default"
  """
  @spec to_string(any(), String.t()) :: String.t()
  def to_string(value, default \\ "")

  def to_string(nil, default), do: default
  def to_string(value, _default) when is_binary(value), do: value
  def to_string(value, _default) when is_atom(value), do: Atom.to_string(value)
  def to_string(value, _default) when is_integer(value), do: Integer.to_string(value)
  def to_string(value, _default) when is_float(value), do: Float.to_string(value)
  def to_string(%Decimal{} = value, _default), do: Decimal.to_string(value)
  def to_string(value, _default), do: inspect(value)

  @doc """
  Safely converts a value to a boolean.

  ## Examples

      iex> Sparkline.Util.Coerce.to_boolean(true)
      true

      iex> Sparkline.Util.Coerce.to_boolean("true")
      true

      iex> Sparkline.Util.Coerce.to_boolean(1)
      true

      iex> Sparkline.Util.Coerce.to_boolean(nil)
      false
  """
  @spec to_boolean(any()) :: boolean()
  def to_boolean(true), do: true
  def to_boolean(false), do: false
  def to_boolean(nil), do: false
  def to_boolean("true"), do: true
  def to_boolean("false"), do: false
  def to_boolean("1"), do: true
  def to_boolean("0"), do: false
  def to_boolean(1), do: true
  def to_boolean(0), do: false
  def to_boolean(_), do: false
end
