defmodule PrismaticStorage.SafeMath do
  @moduledoc """
  Safe mathematical operations with nil handling to prevent runtime errors.
  """

  @doc """
  Safely rounds a float value with proper nil and type checking.

  ## Examples

      iex> PrismaticStorage.SafeMath.safe_round(3.14159, 2)
      3.14

      iex> PrismaticStorage.SafeMath.safe_round(nil, 2)
      0.0

      iex> PrismaticStorage.SafeMath.safe_round("invalid", 2)
      0.0
  """
  def safe_round(value, precision \\ 2)

  @spec safe_round(term(), term()) :: term()
  def safe_round(value, precision) when is_number(value) and is_integer(precision) do
    Float.round(value * 1.0, precision)
  rescue
    ArithmeticError -> 0.0
    FunctionClauseError -> 0.0
  end

  def safe_round(nil, _precision), do: 0.0
  def safe_round(_, _precision), do: 0.0

  @doc """
  Safely divides two numbers with zero division protection.
  """
  def safe_divide(numerator, denominator, default \\ 0.0)

  def safe_divide(numerator, denominator, default)
      when is_number(numerator) and is_number(denominator) do
    if denominator != 0 do
      numerator / denominator
    else
      default
    end
  end

  def safe_divide(_, _, default), do: default

  @doc """
  Safely converts bytes to megabytes with proper rounding.
  """
  @spec bytes_to_mb(term(), term()) :: term()
  def bytes_to_mb(bytes, precision \\ 2) do
    safe_divide(bytes, 1_048_576) |> safe_round(precision)
  end

  @doc """
  Safely calculates percentage with proper bounds checking.
  """
  @spec safe_percentage(term(), term(), term()) :: term()
  def safe_percentage(value, total, precision \\ 2) do
    percentage = safe_divide(value, total) * 100
    safe_round(percentage, precision)
  end

  @doc """
  Safely formats a number with K/M suffixes.
  """
  @spec format_large_number(term()) :: term()
  def format_large_number(num) when is_number(num) do
    cond do
      num >= 1_000_000 ->
        "#{safe_round(num / 1_000_000, 1)}M"

      num >= 1_000 ->
        "#{safe_round(num / 1_000, 1)}K"

      true ->
        "#{trunc(num)}"
    end
  end

  def format_large_number(_), do: "0"
end
