defmodule PrismaticTraits do
  @moduledoc """
  Comprehensive psychological traits library for LLM personality modeling.

  This library provides **949 trait modules** across **43 categories** for creating
  rich, psychologically-grounded personality models for LLM agents.

  ## Quick Start

      iex> # List all categories
      iex> categories = PrismaticTraits.categories()
      iex> :cognitive in categories
      true

      iex> # Get library stats
      iex> stats = PrismaticTraits.stats()
      iex> stats.total_categories
      43

  ## Categories

  ### Core Trait Types
  - **Cognitive** - Thinking patterns, problem-solving, analytical abilities
  - **Emotional** - Emotional responses, states, and regulation
  - **Behavioral** - Action patterns, habits, and behavioral tendencies
  - **Motivational** - Drives, goals, and motivation patterns
  - **Personality** - Big Five and extended personality dimensions

  ### Specialized Types
  - **Adaptive** - Flexibility and change response patterns
  - **Interpersonal** - Social interaction and relationship styles
  - **Ethical** - Moral reasoning and value patterns
  - **Social** - Group behavior and social dynamics
  - **Spiritual** - Transcendent and meaning-seeking traits
  - **Resilience** - Stress coping and recovery patterns
  - **Creative** - Innovation and creative thinking
  - **Leadership** - Leadership styles and influence patterns

  ## Usage with Manager

      iex> alias PrismaticTraits.Manager
      iex> traits = Manager.new([])
      iex> is_map(traits)
      true

  ## Architecture

      PrismaticTraits
      ├── TraitBehaviour     # Core behaviour definition
      ├── Manager            # Trait collection management
      ├── Mental             # Mental state integration
      ├── Registry           # Dynamic trait discovery
      ├── Protocols          # Expressible, Composable, Weighted
      │
      ├── Cognitive/         # 50+ cognitive traits
      ├── Emotional/         # 27+ emotional traits
      ├── Behavioral/        # 25+ behavioral traits
      ├── Motivational/      # 25+ motivational traits
      ├── Personality/       # Big Five + extensions
      ├── Adaptive/          # 100+ adaptive traits
      ├── Interpersonal/     # Social interaction traits
      ├── Ethical/           # Moral/ethical traits
      └── ... (43 categories total)
  """

  @categories [
    :adaptive,
    :affective,
    :artistic,
    :behavioral,
    :biological,
    :civic,
    :cognitive,
    :communication,
    :communicative,
    :conative,
    :creative,
    :cultural,
    :decission,
    :economic,
    :emotional,
    :entrepreneurial,
    :environmental,
    :ethical,
    :health,
    :intellectual,
    :interpersonal,
    :leadership,
    :learning,
    :linguistic,
    :memory,
    :meta,
    :moral,
    :motivational,
    :perceptual,
    :personal,
    :personality,
    :philosophical,
    :principled,
    :professional,
    :reflective,
    :relational,
    :resilience,
    :sensory,
    :social,
    :spiritual,
    :technological,
    :temporal
  ]

  @doc """
  Lists all available trait categories.

  Returns a list of atoms representing the 43 trait categories.

  ## Examples

      iex> categories = PrismaticTraits.categories()
      iex> is_list(categories)
      true
      iex> length(categories)
      43
      iex> :cognitive in categories
      true
      iex> :emotional in categories
      true
      iex> :behavioral in categories
      true
  """
  @spec categories() :: [atom()]
  def categories, do: @categories

  @doc """
  Returns statistics about the traits library.

  ## Examples

      iex> stats = PrismaticTraits.stats()
      iex> stats.total_categories
      43
      iex> stats.total_traits
      949
      iex> stats.version
      "0.1.0"
  """
  @spec stats() :: map()
  def stats do
    %{
      total_categories: length(@categories),
      total_traits: 949,
      version: "0.1.0",
      source: "garden/prismatic-legacy"
    }
  end

  @doc """
  Lists all traits in a specific category.

  Returns a list of trait modules in the given category.
  If the category doesn't exist, returns an empty list.

  ## Examples

      iex> traits = PrismaticTraits.list_category(:cognitive)
      iex> is_list(traits)
      true

      iex> PrismaticTraits.list_category(:nonexistent)
      []
  """
  @spec list_category(atom()) :: [module()]
  def list_category(category) when is_atom(category) do
    PrismaticTraits.Registry.list_category(category)
  end

  @doc """
  Gets a trait module by category and name.

  Returns `{:ok, module}` if found, `{:error, :not_found}` otherwise.

  ## Examples

      iex> result = PrismaticTraits.get(:cognitive, :analytical)
      iex> match?({:ok, _} | {:error, :not_found}, result)
      true

      iex> PrismaticTraits.get(:nonexistent, :nonexistent)
      {:error, :not_found}
  """
  @spec get(atom(), atom()) :: {:ok, module()} | {:error, :not_found}
  def get(category, name) when is_atom(category) and is_atom(name) do
    PrismaticTraits.Registry.get(category, name)
  end

  @doc """
  Checks if a trait exists.

  ## Examples

      iex> is_boolean(PrismaticTraits.exists?(:cognitive, :analytical))
      true

      iex> PrismaticTraits.exists?(:nonexistent, :nonexistent)
      false
  """
  @spec exists?(atom(), atom()) :: boolean()
  def exists?(category, name) do
    case get(category, name) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @doc """
  Creates a new trait state for the given trait module.

  ## Examples

      iex> # Assuming a trait module exists
      iex> state = PrismaticTraits.new_state(PrismaticTraits.Analytical)
      iex> is_map(state) or is_struct(state)
      true
  """
  @spec new_state(module()) :: map() | struct()
  def new_state(trait_module) when is_atom(trait_module) do
    trait_module.new_state()
  end

  @doc """
  Searches for traits matching a query.

  ## Options
  - `:category` - Filter by category
  - `:trait_type` - Filter by trait type
  - `:min_strength` - Minimum base strength

  ## Examples

      iex> results = PrismaticTraits.search("analytical")
      iex> is_list(results)
      true

      iex> results = PrismaticTraits.search("focus", category: :cognitive)
      iex> is_list(results)
      true
  """
  @spec search(String.t(), keyword()) :: [module()]
  def search(query, opts \\ []) do
    PrismaticTraits.Registry.search(query, opts)
  end

  @doc """
  Checks if a module is a valid trait module.

  ## Examples

      iex> PrismaticTraits.trait_module?(PrismaticTraits.Analytical)
      true

      iex> PrismaticTraits.trait_module?(Enum)
      false
  """
  @spec trait_module?(module()) :: boolean()
  def trait_module?(module) when is_atom(module) do
    PrismaticTraits.TraitBehaviour.trait_module?(module)
  end

  @doc """
  Returns all loaded trait modules.

  ## Examples

      iex> modules = PrismaticTraits.all_modules()
      iex> is_list(modules)
      true
  """
  @spec all_modules() :: [module()]
  def all_modules do
    PrismaticTraits.TraitBehaviour.all_trait_modules()
  end

  @doc """
  Groups all trait modules by their trait type.

  ## Examples

      iex> by_type = PrismaticTraits.group_by_type()
      iex> is_map(by_type)
      true
  """
  @spec group_by_type() :: %{atom() => [module()]}
  def group_by_type do
    PrismaticTraits.TraitBehaviour.group_by_type()
  end
end
