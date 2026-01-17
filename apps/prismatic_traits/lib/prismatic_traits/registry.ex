defmodule PrismaticTraits.Registry do
  @moduledoc """
  Dynamic registry for discovering and accessing trait modules.

  Provides runtime discovery of trait modules based on category,
  name, and other attributes.
  """

  @doc """
  Lists all trait modules in a category.

  ## Example

      iex> Registry.list_category(:cognitive)
      [PrismaticTraits.Cognitive.Analytical, ...]
  """
  @spec list_category(atom()) :: [module()]
  def list_category(category) do
    category_module = category_to_module(category)

    case Code.ensure_loaded(category_module) do
      {:module, _} ->
        if function_exported?(category_module, :__traits__, 0) do
          category_module.__traits__()
        else
          discover_traits_in_category(category)
        end

      _ ->
        discover_traits_in_category(category)
    end
  end

  @doc """
  Gets a specific trait by category and name.

  ## Example

      iex> Registry.get(:cognitive, :analytical)
      {:ok, PrismaticTraits.Cognitive.Analytical}
  """
  @spec get(atom(), atom()) :: {:ok, module()} | {:error, :not_found}
  def get(category, name) do
    module = build_module_name(category, name)

    case Code.ensure_loaded(module) do
      {:module, ^module} -> {:ok, module}
      _ -> {:error, :not_found}
    end
  end

  @doc """
   Searches for traits matching a query.

   ## Options
   - `:category` - Filter by category
   - `:trait_type` - Filter by trait type
   - `:min_strength` - Minimum base strengthReturns all registered trait modules.
  """
  @spec all() :: [module()]
  def all do
    PrismaticTraits.categories()
    |> Enum.flat_map(&list_category/1)
  end

  @doc """
  Returns statistics about registered traits.
  """
  @spec stats() :: map()
  def stats do
    categories = PrismaticTraits.categories()

    category_counts =
      categories
      |> Map.new(fn cat -> {cat, length(list_category(cat))} end)

    total = category_counts |> Map.values() |> Enum.sum()

    %{
      total_traits: total,
      total_categories: length(categories),
      by_category: category_counts
    }
  end

  # Private helpers

  defp category_to_module(category) do
    category_name =
      category
      |> Atom.to_string()
      |> Macro.camelize()

    Module.concat(PrismaticTraits, category_name)
  end

  defp build_module_name(category, name) do
    category_name =
      category
      |> Atom.to_string()
      |> Macro.camelize()

    trait_name =
      name
      |> Atom.to_string()
      |> Macro.camelize()

    Module.concat([PrismaticTraits, category_name, trait_name])
  end

  defp discover_traits_in_category(category) do
    # Attempt to discover traits by checking known patterns
    # This is a fallback when __traits__/0 is not defined
    category_module = category_to_module(category)

    case :application.get_key(:prismatic_traits, :modules) do
      {:ok, modules} ->
        prefix = "#{category_module}."

        modules
        |> Enum.filter(fn mod ->
          mod_str = Atom.to_string(mod)
          String.starts_with?(mod_str, prefix)
        end)

      _ ->
        []
    end
  end

  @doc """
  Search traits by query string and filter options.
  """
  def search(query, opts \\ []) do
    type = Keyword.get(opts, :type)
    min_strength = Keyword.get(opts, :min_strength)

    all()
    |> Enum.filter(&matches_query?(&1, String.downcase(query)))
    |> Enum.filter(&matches_type?(&1, type))
    |> Enum.filter(&matches_strength?(&1, min_strength))
  end

  defp matches_query?(module, query) do
    module_name = module |> Atom.to_string() |> String.downcase()
    String.contains?(module_name, query)
  end

  defp matches_type?(_module, nil), do: true

  defp matches_type?(module, type) do
    if function_exported?(module, :trait_type, 0) do
      module.trait_type() == type
    else
      true
    end
  end

  defp matches_strength?(module, min_strength) do
    if function_exported?(module, :base_strength, 0) do
      module.base_strength() >= min_strength
    else
      true
    end
  end
end
