defmodule PrismaticWeb.Dashboard.MetricCalculator do
  @moduledoc """
  Pure functions for dashboard metric calculations and data transformations.

  Extracted from DashboardLive for testability and reusability.
  All functions are pure (no side effects) and deterministic.
  """

  @doc """
  Extracts latency value in milliseconds from various input formats.

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.extract_latency_ms("42ms")
      42

      iex> PrismaticWeb.Dashboard.MetricCalculator.extract_latency_ms(42)
      42

      iex> PrismaticWeb.Dashboard.MetricCalculator.extract_latency_ms(nil)
      0

      iex> PrismaticWeb.Dashboard.MetricCalculator.extract_latency_ms("invalid")
      0
  """
  @spec extract_latency_ms(nil | binary() | number()) :: non_neg_integer()
  def extract_latency_ms(nil), do: 0

  @spec extract_latency_ms(term()) :: term()
  def extract_latency_ms(latency_string) when is_binary(latency_string) do
    case Regex.run(~r/(\d+)/, latency_string) do
      [_, number] -> String.to_integer(number)
      _ -> 0
    end
  end

  @spec extract_latency_ms(term()) :: term()
  def extract_latency_ms(latency_number) when is_number(latency_number) do
    round(latency_number)
  end

  @doc """
  Calculates latency trend by comparing current value with previous.

  Threshold: ±2ms is considered stable.

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.calculate_latency_trend(50, "45ms")
      :up

      iex> PrismaticWeb.Dashboard.MetricCalculator.calculate_latency_trend(45, "50ms")
      :down

      iex> PrismaticWeb.Dashboard.MetricCalculator.calculate_latency_trend(50, "49ms")
      :stable
  """
  @spec calculate_latency_trend(number(), binary() | number() | nil) :: :up | :down | :stable
  def calculate_latency_trend(current, previous_input) do
    previous = extract_latency_ms(previous_input)

    cond do
      current < previous - 2 -> :down
      current > previous + 2 -> :up
      true -> :stable
    end
  end

  @doc """
  Formats a number with thousands separators.

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_number(nil)
      "0"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_number(999)
      "999"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_number(1000)
      "1,000"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_number(1234567)
      "1,234,567"
  """
  @spec format_number(nil | number()) :: String.t()
  def format_number(nil), do: "0"

  @spec format_number(term()) :: term()
  def format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map_join(",", &Enum.join/1)
  end

  @spec format_number(term()) :: term()
  def format_number(num) when is_float(num) do
    num |> round() |> format_number()
  end

  def format_number(num), do: to_string(num)

  @doc """
  Validates that a percentage value is within valid range (0-100).

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.validate_percentage(50.0)
      {:ok, 50.0}

      iex> PrismaticWeb.Dashboard.MetricCalculator.validate_percentage(150.0)
      {:error, :out_of_range}

      iex> PrismaticWeb.Dashboard.MetricCalculator.validate_percentage(-10.0)
      {:error, :out_of_range}
  """
  @spec validate_percentage(number()) :: {:ok, number()} | {:error, :out_of_range}
  def validate_percentage(value) when is_number(value) do
    if value >= 0 and value <= 100 do
      {:ok, value}
    else
      {:error, :out_of_range}
    end
  end

  @doc """
  Clamps a percentage value to valid range (0-100).

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.clamp_percentage(50.0)
      50.0

      iex> PrismaticWeb.Dashboard.MetricCalculator.clamp_percentage(150.0)
      100.0

      iex> PrismaticWeb.Dashboard.MetricCalculator.clamp_percentage(-10.0)
      0.0
  """
  @spec clamp_percentage(number()) :: float()
  def clamp_percentage(value) when is_number(value) do
    value
    |> max(0)
    |> min(100)
    |> Float.round(1)
  end

  @doc """
  Formats a count with K/M/B suffixes for large numbers.

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_count(999)
      "999"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_count(1500)
      "1.5K"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_count(1_500_000)
      "1.5M"

      iex> PrismaticWeb.Dashboard.MetricCalculator.format_count(1_500_000_000)
      "1.5B"
  """
  @spec format_count(integer()) :: String.t()
  def format_count(number) when number >= 1_000_000_000 do
    "#{Float.round(number / 1_000_000_000, 1)}B"
  end

  @spec format_count(term()) :: term()
  def format_count(number) when number >= 1_000_000 do
    "#{Float.round(number / 1_000_000, 1)}M"
  end

  @spec format_count(term()) :: term()
  def format_count(number) when number >= 1_000 do
    "#{Float.round(number / 1_000, 1)}K"
  end

  def format_count(number), do: to_string(number)

  @doc """
  Calculates percentage change between two values.

  ## Examples

      iex> PrismaticWeb.Dashboard.MetricCalculator.percentage_change(100, 120)
      20.0

      iex> PrismaticWeb.Dashboard.MetricCalculator.percentage_change(100, 80)
      -20.0

      iex> PrismaticWeb.Dashboard.MetricCalculator.percentage_change(0, 100)
      100.0

      iex> PrismaticWeb.Dashboard.MetricCalculator.percentage_change(100, 0)
      -100.0
  """
  @spec percentage_change(number(), number()) :: float()
  def percentage_change(old_value, new_value) when old_value == 0 do
    if new_value > 0, do: 100.0, else: 0.0
  end

  @spec percentage_change(term(), term()) :: term()
  def percentage_change(old_value, new_value) do
    Float.round((new_value - old_value) / old_value * 100, 1)
  end
end
