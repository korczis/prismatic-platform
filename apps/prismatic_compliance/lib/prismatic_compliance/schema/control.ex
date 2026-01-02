defmodule PrismaticCompliance.Schema.Control do
  @moduledoc """
  Compliance control definition schema.

  A Control represents a declarative assessment rule that maps evidence
  from IR/PVM results to compliance requirements. Controls define what
  evidence is needed and how it should be evaluated.

  ## Structure

  - `id` - Unique control identifier
  - `name` - Human-readable control name
  - `description` - Control description
  - `evidence_types` - List of evidence types that satisfy this control
  - `evidence_matchers` - Functions/patterns that match evidence
  - `weight` - Control weight in requirement scoring
  - `automation_level` - How automated the control assessment is

  ## Evidence Types

  Controls can be satisfied by different types of evidence:
  - `:osint_data` - Raw OSINT collection data
  - `:analysis` - Processed analysis results
  - `:risk_score` - Risk assessment scores
  - `:verification` - Verification/validation results
  - `:documentation` - Documentation artifacts

  ## Automation Levels

  - `:fully_automated` - Can be assessed entirely from IR results
  - `:semi_automated` - Requires some manual review
  - `:manual` - Requires manual assessment

  ## Examples

      %Control{
        id: "NIS2-SEC-001-C1",
        name: "Risk Assessment Documentation",
        description: "Evidence of documented risk assessment process",
        evidence_types: [:analysis, :risk_score],
        evidence_matchers: [
          %{field: "artifact_type", value: :analysis},
          %{field: "data.risk_level", exists: true}
        ],
        weight: 1.0,
        automation_level: :fully_automated
      }

  """

  @enforce_keys [:id, :name, :evidence_types]
  defstruct [
    :id,
    :name,
    :description,
    evidence_types: [],
    evidence_matchers: [],
    weight: 1.0,
    automation_level: :fully_automated,
    metadata: %{}
  ]

  @type evidence_type :: :osint_data | :analysis | :risk_score | :verification | :documentation
  @type automation_level :: :fully_automated | :semi_automated | :manual
  @type evidence_matcher :: map()

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          evidence_types: [evidence_type()],
          evidence_matchers: [evidence_matcher()],
          weight: float(),
          automation_level: automation_level(),
          metadata: map()
        }

  @doc """
  Creates a new Control struct.

  ## Examples

      Control.new(
        id: "NIS2-SEC-001-C1",
        name: "Risk Assessment Documentation",
        evidence_types: [:analysis]
      )

  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> PrismaticCompliance.Schema.Control.new(%{})
    result

    iex> PrismaticCompliance.Schema.Control.new(%{})
    result

    iex> PrismaticCompliance.Schema.Control.new(%{})
    result
  """
  def new(attrs) do
    struct!(__MODULE__, attrs)
  end

  @doc """
  Checks if this control is satisfied by the given evidence list.

  A control is satisfied if ANY evidence item matches the control's
  evidence types and matchers.

  ## Examples

      Control.satisfied_by?(control, evidence_list)
      true

  """
  @spec satisfied_by?(t(), [map()]) :: boolean()
  def satisfied_by?(%__MODULE__{} = control, evidence) when is_list(evidence) do
    Enum.any?(evidence, &matches_evidence?(control, &1))
  end

  @doc """
  Finds all evidence items that satisfy this control.

  ## Examples

      Control.matching_evidence(control, evidence_list)
      [%{artifact_type: :analysis, data: %{...}}]

  """
  @spec matching_evidence(t(), [map()]) :: [map()]
  @doc """
  Executes matching evidence.

    iex> PrismaticCompliance.Schema.Control.matching_evidence(match_1, "id_1")
    result

    iex> PrismaticCompliance.Schema.Control.matching_evidence(match_2, "id_2")
    result

    iex> PrismaticCompliance.Schema.Control.matching_evidence(match_3, "id_3")
    result
  """
  def matching_evidence(%__MODULE__{} = control, evidence) when is_list(evidence) do
    Enum.filter(evidence, &matches_evidence?(control, &1))
  end

  @doc """
  Calculates a match score for evidence against this control.

  Returns a score between 0.0 and 1.0 based on how well the evidence
  matches the control's matchers.

  ## Examples

      Control.match_score(control, evidence_item)
      0.85

  """
  @spec match_score(t(), map()) :: float()
  @doc """
  Executes match score.

    iex> PrismaticCompliance.Schema.Control.match_score(%nil{}, "id_1")
    result

    iex> PrismaticCompliance.Schema.Control.match_score(%nil{}, "id_2")
    result

    iex> PrismaticCompliance.Schema.Control.match_score(%nil{}, "id_3")
    result
  """
  def match_score(%__MODULE__{evidence_matchers: matchers}, evidence) when is_map(evidence) do
    case matchers do
      [] ->
        0.0

      [_ | _] ->
        matched = Enum.count(matchers, &matcher_matches?(&1, evidence))
        matched / length(matchers)
    end
  end

  @doc """
  Returns true if this control can be fully automated.

  ## Examples

      Control.automatable?(control)
      true

  """
  @spec automatable?(t()) :: boolean()
  def automatable?(%__MODULE__{automation_level: level}) do
    level == :fully_automated
  end

  # Private Functions

  defp matches_evidence?(%__MODULE__{evidence_types: types, evidence_matchers: matchers}, evidence) do
    type_match = matches_evidence_type?(types, evidence)
    matcher_match = matchers == [] or Enum.all?(matchers, &matcher_matches?(&1, evidence))
    type_match and matcher_match
  end

  defp matches_evidence_type?(types, evidence) do
    # Evidence structs use :evidence_type, raw IR results use :artifact_type
    evidence_type =
      get_nested(evidence, [:evidence_type]) ||
        get_nested(evidence, [:artifact_type])

    evidence_type in types or types == []
  end

  defp matcher_matches?(%{field: field, value: value}, evidence) do
    path = String.split(field, ".")
    get_nested(evidence, path) == value
  end

  defp matcher_matches?(%{field: field, exists: true}, evidence) do
    path = String.split(field, ".")
    get_nested(evidence, path) != nil
  end

  defp matcher_matches?(%{field: field, min: min_value}, evidence) do
    path = String.split(field, ".")
    value = get_nested(evidence, path)
    is_number(value) and value >= min_value
  end

  defp matcher_matches?(%{field: field, max: max_value}, evidence) do
    path = String.split(field, ".")
    value = get_nested(evidence, path)
    is_number(value) and value <= max_value
  end

  defp matcher_matches?(%{field: field, contains: pattern}, evidence) do
    path = String.split(field, ".")
    value = get_nested(evidence, path)
    is_binary(value) and String.contains?(value, pattern)
  end

  defp matcher_matches?(%{field: field, in: allowed}, evidence) when is_list(allowed) do
    path = String.split(field, ".")
    value = get_nested(evidence, path)
    value in allowed
  end

  defp matcher_matches?(_, _), do: false

  defp get_nested(map, [key]) when is_map(map) do
    get_map_value(map, key)
  end

  defp get_nested(map, [key | rest]) when is_map(map) do
    case get_map_value(map, key) do
      nil -> nil
      value when is_map(value) -> get_nested(value, rest)
      _ -> nil
    end
  end

  defp get_nested(_, _), do: nil

  # Helper to get value from map/struct with proper key type handling
  defp get_map_value(map, key) when is_map(map) and is_binary(key) do
    # For structs or maps with atom keys, try atom first
    atom_key = safe_to_atom(key)

    cond do
      # Try atom key first (works for structs)
      atom_key != nil and Map.has_key?(map, atom_key) ->
        Map.get(map, atom_key)

      # Try string key (works for string-keyed maps)
      Map.has_key?(map, key) ->
        Map.get(map, key)

      # No match
      true ->
        nil
    end
  end

  defp get_map_value(map, key) when is_map(map) and is_atom(key) do
    cond do
      # Try atom key first
      Map.has_key?(map, key) ->
        Map.get(map, key)

      # Try string key
      Map.has_key?(map, to_string(key)) ->
        Map.get(map, to_string(key))

      true ->
        nil
    end
  end

  defp get_map_value(_, _), do: nil

  # Safe conversion to existing atom only
  defp safe_to_atom(string) when is_binary(string) do
    String.to_existing_atom(string)
  rescue
    ArgumentError -> nil
  end
end
