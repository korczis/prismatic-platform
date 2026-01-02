defmodule PrismaticCompliance.Schema.Framework do
  @moduledoc """
  Compliance framework definition schema.

  A Framework represents a complete compliance framework (e.g., NIS2, ZKB)
  with its requirements, controls, and metadata.

  ## Structure

  - `id` - Unique framework identifier (atom)
  - `name` - Human-readable framework name
  - `version` - Framework version string
  - `description` - Framework description
  - `authority` - Governing authority (EU, Czech Republic, etc.)
  - `effective_date` - When the framework became effective
  - `requirements` - List of compliance requirements
  - `metadata` - Additional framework metadata

  ## Examples

      %Framework{
        id: :nis2,
        name: "NIS2 Directive",
        version: "2.0.0",
        description: "EU Network and Information Security Directive 2",
        authority: "European Union",
        effective_date: ~D[2024-10-17],
        requirements: [
          %Requirement{...},
          ...
        ]
      }

  """

  alias PrismaticCompliance.Schema.Requirement

  @enforce_keys [:id, :name, :version, :requirements]
  defstruct [
    :id,
    :name,
    :version,
    :description,
    :authority,
    :effective_date,
    :requirements,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: atom(),
          name: String.t(),
          version: String.t(),
          description: String.t() | nil,
          authority: String.t() | nil,
          effective_date: Date.t() | nil,
          requirements: [Requirement.t()],
          metadata: map()
        }

  @doc """
  Creates a new Framework struct.

  ## Examples

      Framework.new(
        id: :nis2,
        name: "NIS2 Directive",
        version: "2.0.0",
        requirements: []
      )

  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> PrismaticCompliance.Schema.Framework.new(%{})
    result

    iex> PrismaticCompliance.Schema.Framework.new(%{})
    result

    iex> PrismaticCompliance.Schema.Framework.new(%{})
    result
  """
  def new(attrs) do
    struct!(__MODULE__, attrs)
  end

  @doc """
  Lists all available framework IDs.

  ## Examples

      Framework.list_all()
      [:nis2, :zkb]

  """
  @spec list_all() :: [atom()]
  def list_all do
    [:nis2, :zkb]
  end

  @doc """
  Loads a framework by ID.

  First checks the registry for cached frameworks, then falls back
  to loading from the frameworks directory.

  ## Examples

      {:ok, framework} = Framework.load(:nis2)
      {:error, :not_found} = Framework.load(:unknown)

  """
  @spec load(atom()) :: {:ok, t()} | {:error, :not_found}
  @doc """
  Executes load.

    iex> PrismaticCompliance.Schema.Framework.load("id_1")
    result

    iex> PrismaticCompliance.Schema.Framework.load("id_2")
    result

    iex> PrismaticCompliance.Schema.Framework.load("id_3")
    result
  """
  def load(framework_id) when is_atom(framework_id) do
    case lookup_cached(framework_id) do
      {:ok, framework} ->
        {:ok, framework}

      :miss ->
        case load_from_definition(framework_id) do
          {:ok, framework} ->
            cache_framework(framework)
            {:ok, framework}

          error ->
            error
        end
    end
  end

  @doc """
  Returns the total number of requirements in a framework.

  ## Examples

      Framework.requirement_count(framework)
      25

  """
  @spec requirement_count(t()) :: non_neg_integer()
  @doc """
  Executes requirement count.

    iex> PrismaticCompliance.Schema.Framework.requirement_count(%nil{})
    result

    iex> PrismaticCompliance.Schema.Framework.requirement_count(%nil{})
    result

    iex> PrismaticCompliance.Schema.Framework.requirement_count(%nil{})
    result
  """
  def requirement_count(%__MODULE__{requirements: requirements}) do
    length(requirements)
  end

  @doc """
  Finds a requirement by ID within a framework.

  ## Examples

      {:ok, req} = Framework.find_requirement(framework, "NIS2-SEC-001")
      {:error, :not_found} = Framework.find_requirement(framework, "INVALID")

  """
  @spec find_requirement(t(), String.t()) :: {:ok, Requirement.t()} | {:error, :not_found}
  @doc """
  Finds requirement from nil struct and given requirement id.

    iex> PrismaticCompliance.Schema.Framework.find_requirement(%nil{}, "id_1")
    {:ok, result}

    iex> PrismaticCompliance.Schema.Framework.find_requirement(%nil{}, "id_2")
    {:ok, result}

    iex> PrismaticCompliance.Schema.Framework.find_requirement(%nil{}, "id_3")
    {:ok, result}
  """
  def find_requirement(%__MODULE__{requirements: requirements}, requirement_id) do
    case Enum.find(requirements, &(&1.id == requirement_id)) do
      nil -> {:error, :not_found}
      req -> {:ok, req}
    end
  end

  @doc """
  Groups requirements by category.

  ## Examples

      Framework.group_by_category(framework)
      %{
        "Security Measures" => [%Requirement{}, ...],
        "Incident Reporting" => [%Requirement{}, ...]
      }

  """
  @spec group_by_category(t()) :: %{String.t() => [Requirement.t()]}
  @doc """
  Executes group by category.

    iex> PrismaticCompliance.Schema.Framework.group_by_category(%nil{})
    result

    iex> PrismaticCompliance.Schema.Framework.group_by_category(%nil{})
    result

    iex> PrismaticCompliance.Schema.Framework.group_by_category(%nil{})
    result
  """
  def group_by_category(%__MODULE__{requirements: requirements}) do
    Enum.group_by(requirements, & &1.category)
  end

  # Private Functions

  defp lookup_cached(framework_id) do
    case Registry.lookup(PrismaticCompliance.FrameworkRegistry, framework_id) do
      [{_pid, framework}] -> {:ok, framework}
      [] -> :miss
    end
  end

  defp cache_framework(%__MODULE__{id: id} = framework) do
    # Use self() as the registering process - this is a simple cache
    # In production, you might want a dedicated GenServer for framework caching
    Registry.register(PrismaticCompliance.FrameworkRegistry, id, framework)
  rescue
    _ -> :ok
  end

  defp load_from_definition(:nis2) do
    {:ok, PrismaticCompliance.Frameworks.NIS2.definition()}
  end

  defp load_from_definition(:zkb) do
    {:ok, PrismaticCompliance.Frameworks.ZKB.definition()}
  end

  defp load_from_definition(_) do
    {:error, :not_found}
  end
end
