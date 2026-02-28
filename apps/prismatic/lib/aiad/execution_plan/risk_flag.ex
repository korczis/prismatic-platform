defmodule AIAD.ExecutionPlan.RiskFlag do
  @moduledoc """
  Execution Plan risk flag structure.

  Identifies potential risks and their severity levels.
  """

  @derive {Jason.Encoder, only: [:severity, :description, :mitigation, :impact_areas]}

  defstruct [
    :severity,
    :description,
    :mitigation,
    :impact_areas
  ]

  @type severity :: :low | :medium | :high

  @type t :: %__MODULE__{
          severity: severity(),
          description: String.t(),
          mitigation: String.t(),
          impact_areas: [String.t()]
        }

  @valid_severities [:low, :medium, :high]

  @doc """
  Create a new risk flag structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    flag = %__MODULE__{
      severity: parse_severity(attrs["severity"]),
      description: attrs["description"] || "",
      mitigation: attrs["mitigation"] || "",
      impact_areas: normalize_impact_areas(attrs["impact_areas"] || [])
    }

    {:ok, flag}
  end

  @doc """
  Validate risk flag structure.
  """
  def validate(%__MODULE__{} = flag) do
    with :ok <- validate_severity(flag.severity),
         :ok <- validate_description(flag.description),
         :ok <- validate_mitigation(flag.mitigation),
         :ok <- validate_impact_areas(flag.impact_areas) do
      :ok
    end
  end

  # Private functions

  defp parse_severity(severity) when is_binary(severity) do
    case severity do
      "low" -> :low
      "medium" -> :medium
      "high" -> :high
      _ -> :unknown
    end
  end

  defp parse_severity(severity) when is_atom(severity), do: severity
  defp parse_severity(_), do: :unknown

  defp normalize_impact_areas(areas) when is_list(areas), do: Enum.map(areas, &to_string/1)
  defp normalize_impact_areas(_), do: []

  defp validate_severity(severity) when severity in @valid_severities, do: :ok

  defp validate_severity(_),
    do: {:error, "severity must be one of: #{inspect(@valid_severities)}"}

  defp validate_description(description)
       when is_binary(description) and byte_size(description) > 0, do: :ok

  defp validate_description(_), do: {:error, "description must be a non-empty string"}

  defp validate_mitigation(mitigation) when is_binary(mitigation), do: :ok
  defp validate_mitigation(_), do: {:error, "mitigation must be a string"}

  defp validate_impact_areas(areas) when is_list(areas) do
    if Enum.all?(areas, &is_binary/1) do
      :ok
    else
      {:error, "impact_areas must be a list of strings"}
    end
  end

  defp validate_impact_areas(_), do: {:error, "impact_areas must be a list"}
end
