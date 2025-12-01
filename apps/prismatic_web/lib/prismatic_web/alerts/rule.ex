defmodule PrismaticWeb.Alerts.Rule do
  @moduledoc """
  Alert rule definition and validation.

  Defines the structure and behavior of alert rules including:
  - Threshold conditions and operators
  - Severity levels
  - Enable/disable state
  - Validation logic
  """

  @enforce_keys [:id, :name, :metric_name, :threshold, :operator]
  defstruct [
    :id,
    :name,
    :description,
    :metric_name,
    :threshold,
    :operator,
    :severity,
    :enabled,
    :created_at,
    :updated_at,
    :metadata
  ]

  @type operator :: :gt | :gte | :lt | :lte | :eq | :neq
  @type severity :: :info | :warning | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          metric_name: String.t(),
          threshold: number(),
          operator: operator(),
          severity: severity(),
          enabled: boolean(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          metadata: map()
        }

  @valid_operators [:gt, :gte, :lt, :lte, :eq, :neq]
  @valid_severities [:info, :warning, :critical]

  @doc """
  Creates a new alert rule.
  """
  @spec new(map()) :: t()
  def new(params) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    %__MODULE__{
      id: Map.get(params, :id) || generate_id(),
      name: Map.get(params, :name),
      description: Map.get(params, :description),
      metric_name: Map.get(params, :metric_name),
      threshold: Map.get(params, :threshold),
      operator: Map.get(params, :operator),
      severity: Map.get(params, :severity, :warning),
      enabled: Map.get(params, :enabled, true),
      created_at: now,
      updated_at: now,
      metadata: Map.get(params, :metadata, %{})
    }
  end

  @doc """
  Creates a new alert rule with validation.
  """
  @spec create(map()) :: {:ok, t()} | {:error, String.t()}
  def create(params) do
    rule = new(params)

    case validate(rule) do
      :ok -> {:ok, rule}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Updates an existing alert rule.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, String.t()}
  def update(rule, params) do
    updated_rule = %{
      rule
      | name: Map.get(params, :name) || rule.name,
        description: Map.get(params, :description) || rule.description,
        metric_name: Map.get(params, :metric_name) || rule.metric_name,
        threshold: Map.get(params, :threshold) || rule.threshold,
        operator: Map.get(params, :operator) || rule.operator,
        severity: Map.get(params, :severity) || rule.severity,
        enabled: Map.get(params, :enabled, rule.enabled),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        metadata: Map.merge(rule.metadata, Map.get(params, :metadata, %{}))
    }

    case validate(updated_rule) do
      :ok -> {:ok, updated_rule}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates an alert rule.
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(rule) do
    with :ok <- validate_required_fields(rule),
         :ok <- validate_operator(rule.operator),
         :ok <- validate_severity(rule.severity) do
      validate_threshold(rule.threshold)
    end
  end

  @doc """
  Checks if a threshold is violated for the given value.
  """
  @spec threshold_violated?(t(), number()) :: boolean()
  def threshold_violated?(rule, value) do
    case rule.operator do
      :gt -> value > rule.threshold
      :gte -> value >= rule.threshold
      :lt -> value < rule.threshold
      :lte -> value <= rule.threshold
      :eq -> value == rule.threshold
      :neq -> value != rule.threshold
    end
  end

  @doc """
  Returns a human-readable description of the threshold condition.
  """
  @spec threshold_description(t()) :: String.t()
  def threshold_description(rule) do
    operator_text =
      case rule.operator do
        :gt -> "greater than"
        :gte -> "greater than or equal to"
        :lt -> "less than"
        :lte -> "less than or equal to"
        :eq -> "equal to"
        :neq -> "not equal to"
      end

    "#{rule.metric_name} is #{operator_text} #{rule.threshold}"
  end

  @doc """
  Returns the severity color for UI display.
  """
  @spec severity_color(severity()) :: String.t()
  def severity_color(:info), do: "blue"
  def severity_color(:warning), do: "yellow"
  def severity_color(:critical), do: "red"

  @doc """
  Returns the severity icon for UI display.
  """
  @spec severity_icon(severity()) :: String.t()
  def severity_icon(:info), do: "hero-information-circle"
  def severity_icon(:warning), do: "hero-exclamation-triangle"
  def severity_icon(:critical), do: "hero-x-circle"

  ## Private Functions

  defp validate_required_fields(rule) do
    required_fields = [:id, :name, :metric_name, :threshold, :operator]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        case Map.get(rule, field) do
          nil -> true
          "" -> true
          _ -> false
        end
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, "Missing required fields: #{Enum.join(missing_fields, ", ")}"}
    end
  end

  defp validate_operator(operator) do
    if operator in @valid_operators do
      :ok
    else
      {:error, "Invalid operator: #{operator}. Must be one of: #{Enum.join(@valid_operators, ", ")}"}
    end
  end

  defp validate_severity(severity) do
    if severity in @valid_severities do
      :ok
    else
      {:error, "Invalid severity: #{severity}. Must be one of: #{Enum.join(@valid_severities, ", ")}"}
    end
  end

  defp validate_threshold(threshold) when is_number(threshold), do: :ok
  defp validate_threshold(_), do: {:error, "Threshold must be a number"}

  defp generate_id do
    8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end
end
