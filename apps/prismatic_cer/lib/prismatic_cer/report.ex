defmodule PrismaticCer.Report do
  @moduledoc """
  Report schema for CER (Corporate Entity Research) system.

  Represents a comprehensive CER report with metadata, metrics, and audit information.
  """

  @type t :: %__MODULE__{
          case_id: String.t(),
          ico: String.t(),
          audit_type: atom(),
          depth: atom(),
          inserted_at: DateTime.t(),
          metadata: map()
        }

  defstruct [
    :case_id,
    :ico,
    :audit_type,
    :depth,
    :inserted_at,
    metadata: %{}
  ]

  @doc """
  Extracts metrics from a report's metadata.

  Returns a map containing:
  - risk_level: atom (:low, :medium, :high, :critical, or :unknown)
  - risk_score: float (0.0 to 100.0)
  - compliant: boolean
  - company_name: string

  ## Examples

      iex> report = %PrismaticCer.Report{metadata: %{"risk_score" => 75.5, "risk_level" => "high"}}
      iex> metrics = PrismaticCer.Report.extract_metrics(report)
      iex> metrics.risk_level
      :high
  """
  @spec extract_metrics(t()) :: map()
  def extract_metrics(%__MODULE__{metadata: metadata}) when is_map(metadata) do
    %{
      risk_level: extract_risk_level(metadata),
      risk_score: extract_risk_score(metadata),
      compliant: extract_compliant(metadata),
      company_name: extract_company_name(metadata)
    }
  end

  def extract_metrics(_report) do
    %{
      risk_level: :unknown,
      risk_score: 0.0,
      compliant: false,
      company_name: "N/A"
    }
  end

  # Private helpers

  defp extract_risk_level(metadata) do
    case Map.get(metadata, "risk_level") || Map.get(metadata, :risk_level) do
      level when is_atom(level) -> level
      level when is_binary(level) -> String.to_existing_atom(level)
      _ -> :unknown
    end
  rescue
    ArgumentError -> :unknown
  end

  defp extract_risk_score(metadata) do
    case Map.get(metadata, "risk_score") || Map.get(metadata, :risk_score) do
      score when is_number(score) -> score * 1.0
      score when is_binary(score) ->
        case Float.parse(score) do
          {num, _} -> num
          :error -> 0.0
        end
      _ -> 0.0
    end
  end

  defp extract_compliant(metadata) do
    case Map.get(metadata, "compliant") || Map.get(metadata, :compliant) do
      val when is_boolean(val) -> val
      "true" -> true
      "false" -> false
      _ -> false
    end
  end

  defp extract_company_name(metadata) do
    case Map.get(metadata, "company_name") || Map.get(metadata, :company_name) do
      name when is_binary(name) and byte_size(name) > 0 -> name
      _ -> "N/A"
    end
  end
end
