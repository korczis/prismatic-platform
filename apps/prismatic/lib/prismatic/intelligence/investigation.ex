defmodule Prismatic.Intelligence.Investigation do
  @moduledoc """
  Investigation struct for due diligence operations

  Represents a single due diligence investigation with target,
  type, depth, and metadata.
  """

  defstruct [
    :target,
    :investigation_type,
    :depth,
    :created_at,
    :metadata
  ]

  @type t :: %__MODULE__{
          target: String.t(),
          investigation_type: String.t(),
          depth: String.t(),
          created_at: DateTime.t(),
          metadata: map()
        }

  @doc """
  Create new investigation struct with timestamp
  """
  def new(params \\ %{}) do
    %__MODULE__{
      target: Map.get(params, :target),
      investigation_type: Map.get(params, :investigation_type),
      depth: Map.get(params, :depth, "standard"),
      created_at: DateTime.utc_now(),
      metadata: Map.get(params, :metadata, %{})
    }
  end

  @doc """
  Validate investigation parameters
  """
  def validate(%__MODULE__{} = investigation) do
    cond do
      is_nil(investigation.target) or investigation.target == "" ->
        {:error, "Target is required"}

      is_nil(investigation.investigation_type) or investigation.investigation_type == "" ->
        {:error, "Investigation type is required"}

      investigation.investigation_type not in ["email", "domain", "ico", "company"] ->
        {:error, "Invalid investigation type"}

      investigation.depth not in ["basic", "standard", "deep"] ->
        {:error, "Invalid investigation depth"}

      true ->
        {:ok, investigation}
    end
  end

  @doc """
  Get estimated duration for investigation depth
  """
  def estimated_duration(%__MODULE__{depth: depth}) do
    case depth do
      "basic" -> "15-30 minutes"
      "standard" -> "1-2 hours"
      "deep" -> "2-4 hours"
      _ -> "Unknown"
    end
  end
end
