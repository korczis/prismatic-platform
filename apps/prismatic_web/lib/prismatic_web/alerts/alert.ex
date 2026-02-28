defmodule PrismaticWeb.Alerts.Alert do
  @moduledoc """
  Alert instance representing a triggered alert.

  Contains information about:
  - The rule that triggered the alert
  - The actual value that violated the threshold
  - Alert status (active, acknowledged, resolved)
  - Timestamps and user actions
  """

  alias PrismaticWeb.Alerts.Rule

  @enforce_keys [:id, :rule_id, :title, :severity, :triggered_at]
  defstruct [
    :id,
    :rule_id,
    :title,
    :description,
    :severity,
    :metric_name,
    :threshold,
    :actual_value,
    :status,
    :triggered_at,
    :acknowledged_at,
    :acknowledged_by,
    :resolved_at,
    :resolved_by,
    :resolution_note,
    :metadata
  ]

  @type status :: :active | :acknowledged | :resolved
  @type severity :: :info | :warning | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          rule_id: String.t(),
          title: String.t(),
          description: String.t() | nil,
          severity: severity(),
          metric_name: String.t() | nil,
          threshold: number() | nil,
          actual_value: number() | nil,
          status: status(),
          triggered_at: DateTime.t(),
          acknowledged_at: DateTime.t() | nil,
          acknowledged_by: String.t() | nil,
          resolved_at: DateTime.t() | nil,
          resolved_by: String.t() | nil,
          resolution_note: String.t() | nil,
          metadata: map()
        }

  @doc """
  Creates a new alert from a rule violation.
  """
  @spec create_from_rule(Rule.t(), number(), map()) :: t()
  def create_from_rule(rule, actual_value, metadata \\ %{}) do
    %__MODULE__{
      id: generate_id(),
      rule_id: rule.id,
      title: rule.name,
      description: generate_description(rule, actual_value),
      severity: rule.severity,
      metric_name: rule.metric_name,
      threshold: rule.threshold,
      actual_value: actual_value,
      status: :active,
      triggered_at: DateTime.truncate(DateTime.utc_now(), :second),
      acknowledged_at: nil,
      acknowledged_by: nil,
      resolved_at: nil,
      resolved_by: nil,
      resolution_note: nil,
      metadata: metadata
    }
  end

  @doc """
  Creates a manual alert (not from a rule).
  """
  @spec create_manual(String.t(), String.t(), severity(), map()) :: t()
  def create_manual(title, description, severity, metadata \\ %{}) do
    %__MODULE__{
      id: generate_id(),
      rule_id: nil,
      title: title,
      description: description,
      severity: severity,
      metric_name: nil,
      threshold: nil,
      actual_value: nil,
      status: :active,
      triggered_at: DateTime.truncate(DateTime.utc_now(), :second),
      acknowledged_at: nil,
      acknowledged_by: nil,
      resolved_at: nil,
      resolved_by: nil,
      resolution_note: nil,
      metadata: metadata
    }
  end

  @doc """
  Acknowledges an alert.
  """
  @spec acknowledge(t(), String.t()) :: t()
  def acknowledge(alert, user_id) do
    %{
      alert
      | status: :acknowledged,
        acknowledged_at: DateTime.truncate(DateTime.utc_now(), :second),
        acknowledged_by: user_id
    }
  end

  @doc """
  Resolves an alert.
  """
  @spec resolve(t(), String.t(), String.t() | nil) :: t()
  def resolve(alert, user_id, resolution_note \\ nil) do
    %{
      alert
      | status: :resolved,
        resolved_at: DateTime.truncate(DateTime.utc_now(), :second),
        resolved_by: user_id,
        resolution_note: resolution_note
    }
  end

  @doc """
  Checks if an alert is active.
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: :active}), do: true
  def active?(_), do: false

  @doc """
  Checks if an alert is acknowledged.
  """
  @spec acknowledged?(t()) :: boolean()
  def acknowledged?(%__MODULE__{status: :acknowledged}), do: true
  def acknowledged?(_), do: false

  @doc """
  Checks if an alert is resolved.
  """
  @spec resolved?(t()) :: boolean()
  def resolved?(%__MODULE__{status: :resolved}), do: true
  def resolved?(_), do: false

  @doc """
  Gets the age of the alert in seconds.
  """
  @spec age_seconds(t()) :: integer()
  def age_seconds(alert) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(alert.triggered_at, :second)
  end

  @doc """
  Gets the duration the alert was active before being resolved.
  """
  @spec resolution_duration_seconds(t()) :: integer() | nil
  def resolution_duration_seconds(%__MODULE__{resolved_at: nil}), do: nil

  def resolution_duration_seconds(%__MODULE__{triggered_at: triggered_at, resolved_at: resolved_at}) do
    DateTime.diff(resolved_at, triggered_at, :second)
  end

  @doc """
  Returns the severity color for UI display.
  """
  @spec severity_color(t()) :: String.t()
  def severity_color(%__MODULE__{severity: severity}) do
    Rule.severity_color(severity)
  end

  @doc """
  Returns the severity icon for UI display.
  """
  @spec severity_icon(t()) :: String.t()
  def severity_icon(%__MODULE__{severity: severity}) do
    Rule.severity_icon(severity)
  end

  @doc """
  Returns the status color for UI display.
  """
  @spec status_color(t()) :: String.t()
  def status_color(%__MODULE__{status: :active}), do: "red"
  def status_color(%__MODULE__{status: :acknowledged}), do: "yellow"
  def status_color(%__MODULE__{status: :resolved}), do: "green"

  @doc """
  Returns the status icon for UI display.
  """
  @spec status_icon(t()) :: String.t()
  def status_icon(%__MODULE__{status: :active}), do: "hero-exclamation-triangle"
  def status_icon(%__MODULE__{status: :acknowledged}), do: "hero-eye"
  def status_icon(%__MODULE__{status: :resolved}), do: "hero-check-circle"

  @doc """
  Formats the alert for display.
  """
  @spec format_for_display(t()) :: map()
  def format_for_display(alert) do
    %{
      id: alert.id,
      title: alert.title,
      description: alert.description,
      severity: alert.severity,
      status: alert.status,
      triggered_at: alert.triggered_at,
      age_seconds: age_seconds(alert),
      severity_color: severity_color(alert),
      severity_icon: severity_icon(alert),
      status_color: status_color(alert),
      status_icon: status_icon(alert),
      metric_info: format_metric_info(alert),
      acknowledgment_info: format_acknowledgment_info(alert),
      resolution_info: format_resolution_info(alert)
    }
  end

  ## Private Functions

  defp generate_id do
    12 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  defp generate_description(rule, actual_value) do
    case {rule.metric_name, rule.threshold, actual_value} do
      {metric, threshold, value} when not is_nil(metric) and not is_nil(threshold) ->
        operator_text =
          case rule.operator do
            :gt -> "exceeded"
            :gte -> "reached or exceeded"
            :lt -> "fell below"
            :lte -> "fell to or below"
            :eq -> "equals"
            :neq -> "does not equal"
          end

        "#{metric} #{operator_text} threshold of #{threshold} (actual: #{value})"

      _ ->
        rule.description || "Alert condition met"
    end
  end

  defp format_metric_info(%__MODULE__{metric_name: nil}), do: nil

  defp format_metric_info(alert) do
    %{
      metric_name: alert.metric_name,
      threshold: alert.threshold,
      actual_value: alert.actual_value,
      violation_percentage: calculate_violation_percentage(alert)
    }
  end

  defp format_acknowledgment_info(%__MODULE__{acknowledged_at: nil}), do: nil

  defp format_acknowledgment_info(alert) do
    %{
      acknowledged_at: alert.acknowledged_at,
      acknowledged_by: alert.acknowledged_by,
      acknowledgment_delay_seconds: DateTime.diff(alert.acknowledged_at, alert.triggered_at, :second)
    }
  end

  defp format_resolution_info(%__MODULE__{resolved_at: nil}), do: nil

  defp format_resolution_info(alert) do
    %{
      resolved_at: alert.resolved_at,
      resolved_by: alert.resolved_by,
      resolution_note: alert.resolution_note,
      resolution_duration_seconds: resolution_duration_seconds(alert)
    }
  end

  defp calculate_violation_percentage(%__MODULE__{threshold: nil}), do: nil
  defp calculate_violation_percentage(%__MODULE__{threshold: 0}), do: nil

  defp calculate_violation_percentage(alert) do
    case alert.actual_value do
      nil -> nil
      value -> Float.round(abs(value - alert.threshold) / alert.threshold * 100, 2)
    end
  end
end
