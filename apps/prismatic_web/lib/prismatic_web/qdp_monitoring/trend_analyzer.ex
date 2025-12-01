defmodule PrismaticWeb.QdpMonitoring.TrendAnalyzer do
  @moduledoc """
  QDP Trend Analysis and Forecasting

  ARCHER SUPREME Quality Debt Elimination Campaign
  Charlie Squad Implementation - Trend analysis engine

  Provides:
  - Trend direction analysis
  - Rate of change calculation
  - Forecast predictions
  - ETA to campaign target
  """

  @doc """
  Analyze QDP trend from historical data points
  """
  def analyze_trend(history) when length(history) >= 3 do
    # Sort history by timestamp (oldest first)
    sorted_history = Enum.sort_by(history, & &1.timestamp, DateTime)

    # Calculate trend components
    direction = calculate_trend_direction(sorted_history)
    rate = calculate_change_rate(sorted_history)
    seven_day_prediction = forecast_seven_days(sorted_history, rate)
    target_eta = calculate_target_eta(sorted_history, rate, 0)

    %{
      direction: direction,
      rate: rate,
      seven_day_prediction: seven_day_prediction,
      target_eta: target_eta,
      confidence: calculate_confidence(sorted_history),
      analysis_timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  def analyze_trend(_history), do: nil

  @doc """
  Calculate trend direction: :decreasing, :increasing, or :stable
  """
  def calculate_trend_direction(history) when length(history) >= 3 do
    # Take recent points for trend calculation
    recent_points = Enum.take(history, -5)

    # Calculate simple linear regression slope
    slope = linear_regression_slope(recent_points)

    cond do
      slope < -0.5 -> "decreasing"
      slope > 0.5 -> "increasing"
      true -> "stable"
    end
  end

  @doc """
  Calculate rate of change in QDP per day
  """
  def calculate_change_rate(history) when length(history) >= 2 do
    # Get first and last points
    first = List.first(history)
    last = List.last(history)

    # Calculate time difference in days
    time_diff_seconds = DateTime.diff(last.timestamp, first.timestamp, :second)
    time_diff_days = max(time_diff_seconds / (24 * 60 * 60), 0.001)

    # Calculate QDP change
    qdp_change = last.qdp.total - first.qdp.total

    # Rate per day
    Float.round(qdp_change / time_diff_days, 2)
  end

  def calculate_change_rate(_history), do: 0.0

  @doc """
  Forecast QDP 7 days from now based on trend
  """
  def forecast_seven_days(history, rate) do
    current_qdp = List.last(history).qdp.total
    seven_day_change = rate * 7

    (current_qdp + seven_day_change)
    |> round()
    # QDP cannot be negative
    |> max(0)
  end

  @doc """
  Calculate ETA to reach campaign target (0 QDP)
  """
  def calculate_target_eta(history, rate, target) do
    current_qdp = List.last(history).qdp.total

    if rate >= 0 do
      # QDP is increasing or stable - no ETA to target
      nil
    else
      # Calculate days to reach target
      days_to_target = (current_qdp - target) / -rate

      if days_to_target > 0 and days_to_target < 365 do
        target_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(round(days_to_target), :day)
        Calendar.strftime(target_date, "%Y-%m-%d")
      end
    end
  end

  @doc """
  Calculate confidence level of trend analysis
  """
  def calculate_confidence(history) do
    data_points = length(history)

    cond do
      data_points >= 50 -> "high"
      data_points >= 20 -> "medium"
      data_points >= 10 -> "low"
      true -> "very_low"
    end
  end

  # Private functions

  defp linear_regression_slope(points) do
    n = length(points)

    if n < 2 do
      0.0
    else
      # Create x values (time indices)
      x_values = Enum.with_index(points, fn _, index -> index end)
      y_values = Enum.map(points, & &1.qdp.total)

      # Calculate means
      x_mean = Enum.sum(x_values) / n
      y_mean = Enum.sum(y_values) / n

      # Calculate slope using least squares
      numerator =
        x_values
        |> Enum.zip(y_values)
        |> Enum.map(fn {x, y} -> (x - x_mean) * (y - y_mean) end)
        |> Enum.sum()

      denominator =
        x_values
        |> Enum.map(fn x -> (x - x_mean) * (x - x_mean) end)
        |> Enum.sum()

      if denominator == 0 do
        0.0
      else
        numerator / denominator
      end
    end
  end

  @doc """
  Analyze trend patterns and provide insights
  """
  def analyze_patterns(history) do
    if length(history) >= 10 do
      %{
        volatility: calculate_volatility(history),
        trend_strength: calculate_trend_strength(history),
        recent_acceleration: detect_acceleration(history)
      }
    else
      %{}
    end
  end

  defp calculate_volatility(history) do
    qdp_values = Enum.map(history, & &1.qdp.total)
    mean = Enum.sum(qdp_values) / length(qdp_values)

    variance =
      qdp_values
      |> Enum.map(fn x -> (x - mean) * (x - mean) end)
      |> Enum.sum()
      |> Kernel./(length(qdp_values))

    variance |> :math.sqrt() |> Float.round(2)
  end

  defp calculate_trend_strength(history) do
    slope = linear_regression_slope(history)
    slope |> abs() |> Float.round(2)
  end

  defp detect_acceleration(history) do
    # Compare recent trend vs overall trend
    recent_slope = linear_regression_slope(Enum.take(history, -5))
    overall_slope = linear_regression_slope(history)

    acceleration = recent_slope - overall_slope

    cond do
      acceleration > 1 -> "accelerating_up"
      acceleration < -1 -> "accelerating_down"
      true -> "stable"
    end
  end

  @doc """
  Generate trend summary for dashboard display
  """
  def generate_trend_summary(analysis) do
    case analysis do
      nil ->
        "Insufficient data for trend analysis"

      %{direction: direction, rate: rate, confidence: confidence} ->
        direction_text =
          case direction do
            "decreasing" -> "📉 Improving (QDP decreasing)"
            "increasing" -> "📈 Degrading (QDP increasing)"
            "stable" -> "➡️ Stable"
          end

        rate_text = "Rate: #{abs(rate)} QDP/day"
        confidence_text = "Confidence: #{confidence}"

        "#{direction_text} | #{rate_text} | #{confidence_text}"
    end
  end
end
