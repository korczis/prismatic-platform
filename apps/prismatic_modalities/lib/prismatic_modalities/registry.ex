defmodule PrismaticModalities.Registry do
  @moduledoc """
  Dynamic registry for modality discovery and lookup.

  Uses ETS for fast modality lookups and search operations.
  """

  use GenServer

  @table_name :prismatic_modalities_registry

  # Client API

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticModalities.Registry.start_link(arg_1)
    result

    iex> PrismaticModalities.Registry.start_link(arg_2)
    result

    iex> PrismaticModalities.Registry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Lists all modality modules in a category.
  """
  @spec list_category(atom()) :: [module()]
  @doc """
  Lists category given category.

    iex> PrismaticModalities.Registry.list_category(arg_1)
    [...]

    iex> PrismaticModalities.Registry.list_category(arg_2)
    [...]

    iex> PrismaticModalities.Registry.list_category(arg_3)
    [...]
  """
  def list_category(category) do
    case :ets.lookup(@table_name, {:category, category}) do
      [{_, modules}] -> modules
      [] -> discover_category(category)
    end
  end

  @doc """
  Gets a specific modality module.
  """
  @spec get(atom(), atom()) :: {:ok, module()} | {:error, :not_found}
  @doc """
  Executes get.

    iex> PrismaticModalities.Registry.get(arg_1, "name_1")
    result

    iex> PrismaticModalities.Registry.get(arg_2, "name_2")
    result

    iex> PrismaticModalities.Registry.get(arg_3, "name_3")
    result
  """
  def get(category, modality_name) do
    case :ets.lookup(@table_name, {:modality, category, modality_name}) do
      [{_, module}] -> {:ok, module}
      [] ->
        # Try to discover it
        modalities = list_category(category)
        case Enum.find(modalities, fn m ->
          normalize_name(m.name()) == normalize_name(to_string(modality_name))
        end) do
          nil -> {:error, :not_found}
          module ->
            :ets.insert(@table_name, {{:modality, category, modality_name}, module})
            {:ok, module}
        end
    end
  end

  @doc """
  Searches modalities by query string.
  """
  @spec search(String.t()) :: [module()]
  @doc """
  Executes search.

    iex> PrismaticModalities.Registry.search(arg_1)
    result

    iex> PrismaticModalities.Registry.search(arg_2)
    result

    iex> PrismaticModalities.Registry.search(arg_3)
    result
  """
  def search(query) do
    normalized_query = String.downcase(query)

    all()
    |> Enum.filter(fn module ->
      name = String.downcase(module.name())
      desc = String.downcase(module.description())
      String.contains?(name, normalized_query) or String.contains?(desc, normalized_query)
    end)
  end

  @doc """
  Returns total count of modalities.
  """
  @spec count() :: non_neg_integer()
  def count do
    length(all())
  end

  @doc """
  Returns all modality modules.
  """
  @spec all() :: [module()]
  def all do
    case :ets.lookup(@table_name, :all_modalities) do
      [{_, modules}] -> modules
      [] -> discover_all()
    end
  end

  @doc """
  Refreshes the registry by rediscovering all modalities.
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.call(__MODULE__, :refresh)
  end

  # Server callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticModalities.Registry.init([])
    result

    iex> PrismaticModalities.Registry.init([])
    result

    iex> PrismaticModalities.Registry.init([])
    result
  """
  def init(_opts) do
    # Create ETS table
    :ets.new(@table_name, [:named_table, :public, :set, read_concurrency: true])

    # Initial discovery
    discover_all()

    {:ok, %{}}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticModalities.Registry.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticModalities.Registry.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticModalities.Registry.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:refresh, _from, state) do
    :ets.delete_all_objects(@table_name)
    discover_all()
    {:reply, :ok, state}
  end

  # Private functions

  defp discover_all do
    categories = [
      :verbal_communication,
      :nonverbal_communication,
      :cognitive_expression,
      :emotional_expression,
      :social_interaction,
      :task_achievement,
      :learning_knowledge,
      :stress_coping,
      :adaptation_change,
      :creative_expressive
    ]

    all_modalities = Enum.flat_map(categories, &discover_category/1)
    :ets.insert(@table_name, {:all_modalities, all_modalities})
    all_modalities
  end

  defp discover_category(category) do
    category_module = category_to_module(category)

    modules = try do
      # Get all modules in the category namespace
      {:ok, modules} = :application.get_key(:prismatic_modalities, :modules)

      modules
      |> Enum.filter(fn mod ->
        mod_str = to_string(mod)
        String.starts_with?(mod_str, "Elixir.PrismaticModalities.#{category_module}.")
      end)
      |> Enum.filter(fn mod ->
        # Verify it implements the behaviour
        function_exported?(mod, :name, 0) and
        function_exported?(mod, :category, 0) and
        function_exported?(mod, :translate_traits, 2)
      end)
    rescue
      _ -> []
    end

    :ets.insert(@table_name, {{:category, category}, modules})
    modules
  end

  defp category_to_module(category) do
    category
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")
  end

  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]/, "_")
    |> String.replace(~r/_+/, "_")
    |> String.trim("_")
  end
end
