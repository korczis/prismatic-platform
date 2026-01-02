defmodule PrismaticCompliance.Schema.Requirement do
  @moduledoc """
  Compliance requirement definition schema.

  A Requirement represents a single compliance requirement within a framework.
  Each requirement has associated controls that define how compliance is assessed.

  ## Structure

  - `id` - Unique requirement identifier within the framework
  - `name` - Human-readable requirement name
  - `description` - Detailed requirement description
  - `category` - Requirement category for grouping
  - `priority` - Requirement priority level
  - `controls` - List of controls that assess this requirement
  - `references` - Legal/regulatory references

  ## Priority Levels

  - `:critical` - Must be compliant, failure blocks compliance
  - `:high` - Should be compliant, significant impact
  - `:medium` - Recommended compliance, moderate impact
  - `:low` - Optional, minimal impact

  ## Examples

      %Requirement{
        id: "NIS2-SEC-001",
        name: "Risk Analysis",
        description: "Entities must perform regular risk analysis...",
        category: "Security Measures",
        priority: :high,
        controls: [
          %Control{...}
        ],
        references: ["Article 21(2)(a)"]
      }

  """

  alias PrismaticCompliance.Schema.Control

  @enforce_keys [:id, :name, :category, :controls]
  defstruct [
    :id,
    :name,
    :description,
    :category,
    :references,
    priority: :medium,
    controls: [],
    metadata: %{}
  ]

  @type priority :: :critical | :high | :medium | :low

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          category: String.t(),
          priority: priority(),
          controls: [Control.t()],
          references: [String.t()] | nil,
          metadata: map()
        }

  @doc """
  Creates a new Requirement struct.

  ## Examples

      Requirement.new(
        id: "NIS2-SEC-001",
        name: "Risk Analysis",
        category: "Security Measures",
        controls: []
      )

  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> PrismaticCompliance.Schema.Requirement.new(%{})
    result

    iex> PrismaticCompliance.Schema.Requirement.new(%{})
    result

    iex> PrismaticCompliance.Schema.Requirement.new(%{})
    result
  """
  def new(attrs) do
    controls =
      Keyword.get(attrs, :controls, [])
      |> Enum.map(fn
        %Control{} = c -> c
        attrs when is_list(attrs) -> Control.new(attrs)
        attrs when is_map(attrs) -> Control.new(Map.to_list(attrs))
      end)

    attrs = Keyword.put(attrs, :controls, controls)
    struct!(__MODULE__, attrs)
  end

  @doc """
  Returns the number of controls for this requirement.

  ## Examples

      Requirement.control_count(requirement)
      3

  """
  @spec control_count(t()) :: non_neg_integer()
  @doc """
  Executes control count.

    iex> PrismaticCompliance.Schema.Requirement.control_count(%nil{})
    result

    iex> PrismaticCompliance.Schema.Requirement.control_count(%nil{})
    result

    iex> PrismaticCompliance.Schema.Requirement.control_count(%nil{})
    result
  """
  def control_count(%__MODULE__{controls: controls}) do
    length(controls)
  end

  @doc """
  Checks if any control is satisfied by the given evidence.

  ## Examples

      Requirement.has_satisfied_control?(requirement, evidence_list)
      true

  """
  @spec has_satisfied_control?(t(), [map()]) :: boolean()
  def has_satisfied_control?(%__MODULE__{controls: controls}, evidence) do
    Enum.any?(controls, &Control.satisfied_by?(&1, evidence))
  end

  @doc """
  Returns controls that are satisfied by the given evidence.

  ## Examples

      Requirement.satisfied_controls(requirement, evidence_list)
      [%Control{...}]

  """
  @spec satisfied_controls(t(), [map()]) :: [Control.t()]
  @doc """
  Executes satisfied controls.

    iex> PrismaticCompliance.Schema.Requirement.satisfied_controls(%nil{}, "id_1")
    result

    iex> PrismaticCompliance.Schema.Requirement.satisfied_controls(%nil{}, "id_2")
    result

    iex> PrismaticCompliance.Schema.Requirement.satisfied_controls(%nil{}, "id_3")
    result
  """
  def satisfied_controls(%__MODULE__{controls: controls}, evidence) do
    Enum.filter(controls, &Control.satisfied_by?(&1, evidence))
  end

  @doc """
  Calculates compliance percentage for this requirement based on evidence.

  ## Examples

      Requirement.compliance_score(requirement, evidence_list)
      0.75

  """
  @spec compliance_score(t(), [map()]) :: float()
  @doc """
  Executes compliance score.

    iex> PrismaticCompliance.Schema.Requirement.compliance_score(%nil{}, "id_1")
    result

    iex> PrismaticCompliance.Schema.Requirement.compliance_score(%nil{}, "id_2")
    result

    iex> PrismaticCompliance.Schema.Requirement.compliance_score(%nil{}, "id_3")
    result
  """
  def compliance_score(%__MODULE__{controls: controls}, evidence) do
    if Enum.empty?(controls) do
      0.0
    else
      satisfied = Enum.count(controls, &Control.satisfied_by?(&1, evidence))
      satisfied / length(controls)
    end
  end
end
