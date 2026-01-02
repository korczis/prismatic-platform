defmodule PrismaticCompliance.Schema.Evidence do
  @moduledoc """
  Evidence item extracted from IR/PVM investigation results.

  Evidence represents a piece of information that can be used to assess
  compliance with framework requirements. Evidence is extracted from
  IR results and normalized for consistent matching against controls.

  ## Structure

  - `id` - Unique evidence identifier
  - `source_id` - ID of the source IR result
  - `evidence_type` - Type of evidence (:osint_data, :analysis, etc.)
  - `data` - Extracted evidence data
  - `confidence` - Confidence score (0.0-1.0)
  - `agent_id` - Agent that produced the source result
  - `timestamp` - When the evidence was produced
  - `metadata` - Additional evidence metadata

  ## Evidence Types

  - `:osint_data` - Raw OSINT collection (emails, profiles, records)
  - `:analysis` - Processed analysis results
  - `:risk_score` - Quantitative risk scores
  - `:verification` - Verification results
  - `:documentation` - Documentation artifacts

  ## Examples

      %Evidence{
        id: "ev-001",
        source_id: "ir-result-123",
        evidence_type: :analysis,
        data: %{
          risk_level: :medium,
          factors: ["data_breach", "public_exposure"]
        },
        confidence: 0.87,
        agent_id: "risk-intelligence-commander",
        timestamp: ~U[2025-01-15 10:30:00Z]
      }

  """

  @enforce_keys [:id, :source_id, :evidence_type, :data]
  defstruct [
    :id,
    :source_id,
    :evidence_type,
    :data,
    :agent_id,
    :timestamp,
    confidence: 0.0,
    metadata: %{}
  ]

  @type evidence_type :: :osint_data | :analysis | :risk_score | :verification | :documentation

  @type t :: %__MODULE__{
          id: String.t(),
          source_id: String.t(),
          evidence_type: evidence_type(),
          data: map(),
          confidence: float(),
          agent_id: String.t() | nil,
          timestamp: DateTime.t() | nil,
          metadata: map()
        }

  @doc """
  Creates a new Evidence struct.

  ## Examples

      Evidence.new(
        id: "ev-001",
        source_id: "ir-123",
        evidence_type: :analysis,
        data: %{risk_level: :medium}
      )

  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticCompliance.Schema.Evidence.new(%{})
    result

iex> PrismaticCompliance.Schema.Evidence.new(%{})
    result

iex> PrismaticCompliance.Schema.Evidence.new(%{})
    result
  """
  def new(attrs) do
    struct!(__MODULE__, attrs)
  end

  @doc """
  Creates Evidence from an IR result.

  Extracts and normalizes evidence from the raw IR result structure.

  ## Examples

      ir_result = %{
        id: "ir-123",
        artifact_type: :analysis,
        data: %{risk_level: :medium},
        confidence: 0.87,
        agent_id: "risk-commander"
      }

      evidence = Evidence.from_ir_result(ir_result)

  """
  @spec from_ir_result(map()) :: t()
  @doc """
  Creates from ir result given ir result.

iex> PrismaticCompliance.Schema.Evidence.from_ir_result(arg_1)
    created_value

iex> PrismaticCompliance.Schema.Evidence.from_ir_result(arg_2)
    created_value

iex> PrismaticCompliance.Schema.Evidence.from_ir_result(arg_3)
    created_value
  """
  def from_ir_result(ir_result) when is_map(ir_result) do
    %__MODULE__{
      id: generate_id(ir_result),
      source_id: get_field(ir_result, :id),
      evidence_type: normalize_type(get_field(ir_result, :artifact_type)),
      data: get_field(ir_result, :data, %{}),
      confidence: get_field(ir_result, :confidence, 0.0),
      agent_id: get_field(ir_result, :agent_id),
      timestamp: get_field(ir_result, :timestamp),
      metadata: build_metadata(ir_result)
    }
  end

  @doc """
  Checks if evidence meets a minimum confidence threshold.

  ## Examples

      Evidence.meets_confidence_threshold?(evidence, 0.7)
      true

  """
  @spec meets_confidence_threshold?(t(), float()) :: boolean()
  def meets_confidence_threshold?(%__MODULE__{confidence: confidence}, threshold) do
    confidence >= threshold
  end

  @doc """
  Returns true if evidence is from a specific agent.

  ## Examples

      Evidence.from_agent?(evidence, "risk-commander")
      true

  """
  @spec from_agent?(t(), String.t()) :: boolean()
  def from_agent?(%__MODULE__{agent_id: agent_id}, target_agent) do
    agent_id == target_agent
  end

  @doc """
  Extracts a specific field from evidence data using a dot-notation path.

  ## Examples

      Evidence.get_data_field(evidence, "risk.level")
      :medium

      Evidence.get_data_field(evidence, "nonexistent.path")
      nil

  """
  @spec get_data_field(t(), String.t()) :: term() | nil
  @doc """
  Gets data field from nil struct and given path.

iex> PrismaticCompliance.Schema.Evidence.get_data_field(%nil{}, "/path/to/file_1")
    {:ok, result}

iex> PrismaticCompliance.Schema.Evidence.get_data_field(%nil{}, "/path/to/file_2")
    {:ok, result}

iex> PrismaticCompliance.Schema.Evidence.get_data_field(%nil{}, "/path/to/file_3")
    {:ok, result}
  """
  def get_data_field(%__MODULE__{data: data}, path) when is_binary(path) do
    path
    |> String.split(".")
    |> get_nested(data)
  end

  @doc """
  Compares evidence by timestamp.

  Returns `:lt`, `:eq`, or `:gt` for use with Enum.sort/2.

  ## Examples

      Enum.sort(evidence_list, &Evidence.compare_timestamp/2)

  """
  @spec compare_timestamp(t(), t()) :: :lt | :eq | :gt
  @doc """
  Executes compare timestamp.

iex> PrismaticCompliance.Schema.Evidence.compare_timestamp(%nil{}, %nil{})
    result

iex> PrismaticCompliance.Schema.Evidence.compare_timestamp(%nil{}, %nil{})
    result

iex> PrismaticCompliance.Schema.Evidence.compare_timestamp(%nil{}, %nil{})
    result
  """
  def compare_timestamp(%__MODULE__{timestamp: t1}, %__MODULE__{timestamp: t2}) do
    case {t1, t2} do
      {nil, nil} -> :eq
      {nil, _} -> :gt
      {_, nil} -> :lt
      {t1, t2} -> DateTime.compare(t1, t2)
    end
  end

  # Private Functions

  defp generate_id(ir_result) do
    source_id = get_field(ir_result, :id) || "unknown"
    "ev-#{source_id}"
  end

  defp normalize_type(type) when type in [:osint_data, :analysis, :risk_score, :verification, :documentation] do
    type
  end

  defp normalize_type(:score), do: :risk_score
  defp normalize_type(:evidence), do: :verification
  defp normalize_type(:metadata), do: :documentation
  defp normalize_type(_), do: :osint_data

  defp build_metadata(ir_result) do
    %{
      source: get_field(ir_result, :source),
      original_metadata: get_field(ir_result, :metadata, %{})
    }
  end

  defp get_field(map, key, default \\ nil) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key)) || default
  end

  defp get_nested([key], map) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key))
  end

  defp get_nested([key | rest], map) when is_map(map) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> nil
      value when is_map(value) -> get_nested(rest, value)
      _ -> nil
    end
  end

  defp get_nested(_, _), do: nil
end
