defmodule PrismaticHydra.Bridge.AdapterSpec do
  @moduledoc """
  Adapter specification describing an OSINT adapter's capabilities and metadata.

  Each discovered adapter is represented by an AdapterSpec struct that contains
  all the information needed for scheduling, execution, and entity mapping.

  ## Fields

  - `module` - The adapter module (e.g., `PrismaticOsintSources.Adapters.Czech.Ares`)
  - `name` - Human-readable adapter name (e.g., "Czech ARES")
  - `category` - Source category (`:czech`, `:global`, `:sanctions`, etc.)
  - `capabilities` - List of capability atoms (`:search`, `:details`, `:health_check`)
  - `requires_auth` - Whether the adapter requires API key/credentials
  - `rate_limit` - Requests per minute (0 = unlimited)
  - `priority` - Scheduling priority (1-10, 1 = highest)
  - `entity_types` - Entity types this adapter can produce
  - `metadata` - Additional adapter-specific metadata
  """

  @type category :: :czech | :global | :sanctions | :eu | :uk | :us | :universal

  @type capability :: :search | :details | :health_check | :rate_limit_info | :bulk_search

  @type t :: %__MODULE__{
          module: module(),
          name: String.t(),
          category: category(),
          capabilities: [capability()],
          requires_auth: boolean(),
          rate_limit: non_neg_integer(),
          priority: 1..10,
          entity_types: [atom()],
          metadata: map()
        }

  @enforce_keys [:module, :name, :category]
  defstruct [
    :module,
    :name,
    :category,
    capabilities: [],
    requires_auth: false,
    rate_limit: 60,
    priority: 5,
    entity_types: [],
    metadata: %{}
  ]

  @supported_categories [:czech, :global, :sanctions, :eu, :uk, :us, :universal]

  @doc """
  Creates a new AdapterSpec from a module and inferred metadata.
  """
  @spec new(module(), keyword()) :: {:ok, t()} | {:error, term()}
  def new(module, opts \\ []) when is_atom(module) do
    category = Keyword.fetch!(opts, :category)

    if category in @supported_categories do
      spec = %__MODULE__{
        module: module,
        name: Keyword.get(opts, :name, derive_name(module)),
        category: category,
        capabilities: Keyword.get(opts, :capabilities, detect_capabilities(module)),
        requires_auth: Keyword.get(opts, :requires_auth, false),
        rate_limit: Keyword.get(opts, :rate_limit, 60),
        priority: Keyword.get(opts, :priority, default_priority(category)),
        entity_types: Keyword.get(opts, :entity_types, []),
        metadata: Keyword.get(opts, :metadata, %{})
      }

      {:ok, spec}
    else
      {:error, {:invalid_category, category}}
    end
  end

  @doc """
  Returns the list of supported adapter categories.
  """
  @spec supported_categories() :: [category()]
  def supported_categories, do: @supported_categories

  @doc """
  Checks if the adapter has a specific capability.
  """
  @spec has_capability?(t(), capability()) :: boolean()
  def has_capability?(%__MODULE__{capabilities: caps}, capability) do
    capability in caps
  end

  @doc """
  Converts the adapter spec to a JSON-serializable map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = spec) do
    %{
      module: inspect(spec.module),
      name: spec.name,
      category: Atom.to_string(spec.category),
      capabilities: Enum.map(spec.capabilities, &Atom.to_string/1),
      requires_auth: spec.requires_auth,
      rate_limit: spec.rate_limit,
      priority: spec.priority,
      entity_types: Enum.map(spec.entity_types, &Atom.to_string/1),
      metadata: spec.metadata
    }
  end

  # -- Private Functions --

  @spec derive_name(module()) :: String.t()
  defp derive_name(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @spec detect_capabilities(module()) :: [capability()]
  defp detect_capabilities(module) do
    capabilities = []

    capabilities =
      if function_exported?(module, :search, 2),
        do: [:search | capabilities],
        else: capabilities

    capabilities =
      if function_exported?(module, :get_details, 2),
        do: [:details | capabilities],
        else: capabilities

    capabilities =
      if function_exported?(module, :health_check, 0),
        do: [:health_check | capabilities],
        else: capabilities

    capabilities =
      if function_exported?(module, :rate_limit_info, 0),
        do: [:rate_limit_info | capabilities],
        else: capabilities

    capabilities =
      if function_exported?(module, :run, 2),
        do: [:search | capabilities],
        else: capabilities

    Enum.uniq(capabilities)
  end

  @spec default_priority(category()) :: 1..10
  defp default_priority(:czech), do: 2
  defp default_priority(:sanctions), do: 1
  defp default_priority(:eu), do: 3
  defp default_priority(:uk), do: 4
  defp default_priority(:us), do: 4
  defp default_priority(:global), do: 5
  defp default_priority(:universal), do: 6
end
