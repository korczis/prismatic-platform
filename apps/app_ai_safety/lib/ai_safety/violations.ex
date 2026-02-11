defmodule AppAiSafety.Violations do
  @moduledoc """
  Safety violation detection and classification.

  Detects when a subject violates safety constraints and classifies
  violations by severity level.
  """

  alias AppAiSafety.Constraints

  @type violation :: %{
          constraint_id: String.t(),
          constraint_name: String.t(),
          severity: :critical | :high | :medium | :low,
          value: float(),
          threshold: float(),
          message: String.t(),
          timestamp: DateTime.t()
        }

  @doc """
  Detects violations of the given subject against a list of constraints.

  Returns a list of violation maps for each constraint that the subject fails.
  """
  @spec detect(term(), [map()]) :: [violation()]
  def detect(subject, constraints) when is_list(constraints) do
    Enum.flat_map(constraints, fn constraint ->
      case Constraints.evaluate(subject, constraint) do
        :pass -> []
        {:fail, violation} -> [violation]
      end
    end)
  end

  def detect(_subject, _constraints), do: []

  @doc """
  Classifies a violation's severity based on the gap between value and threshold.

  Larger gaps between the observed value and the threshold indicate more severe
  violations.
  """
  @spec classify(map()) :: :critical | :high | :medium | :low
  def classify(%{value: value, threshold: threshold})
      when is_number(value) and is_number(threshold) do
    gap = abs(value - threshold)

    cond do
      gap >= 0.5 -> :critical
      gap >= 0.3 -> :high
      gap >= 0.15 -> :medium
      true -> :low
    end
  end

  def classify(_), do: :low

  @doc """
  Formats a violation for logging and reporting.

  Returns a human-readable string representation of the violation.
  """
  @spec format(violation()) :: String.t()
  def format(%{
        constraint_name: name,
        severity: severity,
        value: value,
        threshold: threshold,
        timestamp: timestamp
      }) do
    "[#{String.upcase(to_string(severity))}] #{name}: value #{value} exceeds threshold #{threshold} at #{DateTime.to_iso8601(timestamp)}"
  end

  def format(%{message: message, severity: severity}) do
    "[#{String.upcase(to_string(severity))}] #{message}"
  end

  def format(_), do: "[UNKNOWN] Unformatted violation"

  @doc """
  Filters violations by minimum severity level.

  Returns only violations at or above the specified severity.
  """
  @spec filter_by_severity([violation()], :critical | :high | :medium | :low) :: [violation()]
  def filter_by_severity(violations, min_severity) do
    severity_order = %{critical: 4, high: 3, medium: 2, low: 1}
    min_level = Map.get(severity_order, min_severity, 0)

    Enum.filter(violations, fn v ->
      Map.get(severity_order, v.severity, 0) >= min_level
    end)
  end

  @doc """
  Checks whether any violations are critical hard-constraint failures.
  """
  @spec has_critical?(violations :: [violation()]) :: boolean()
  def has_critical?(violations) do
    Enum.any?(violations, fn v -> v.severity == :critical end)
  end
end
