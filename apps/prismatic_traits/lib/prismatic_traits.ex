defmodule PrismaticTraits do
  @moduledoc """
  Comprehensive psychological traits and modalities library for LLM personality modeling.

  This library provides **949 trait modules** across **43 categories** for creating
  rich, psychologically-grounded personality models for LLM agents.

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

  ## Quick Start

      # Create a trait collection
      alias PrismaticTraits.{Manager, Cognitive, Emotional}

      traits = Manager.new([
        {Cognitive.Analytical, Cognitive.Analytical.new_state()},
        {Emotional.Calm, Emotional.Calm.new_state()}
      ])

      # Process an event
      updated = Manager.process_event(traits, %{type: :complex_problem})

      # Generate system message for LLM
      system_msg = Manager.to_system_message(traits, %{topic: :technical}, name: "Assistant")

  ## Architecture

      PrismaticTraits
      ├── TraitBehaviour     # Core behaviour definition
      ├── Manager            # Trait collection management
      ├── Mental             # Mental state integration
      ├── Registry           # Dynamic trait discovery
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

  @doc """
  Lists all available trait categories.

  """
  @spec categories() :: [atom()]
  def categories do
    [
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
  end

  @doc """
  Returns statistics about the traits library.

  """
  @spec stats() :: map()
  def stats do
    %{
      total_categories: length(categories()),
      total_traits: 949,
      version: "0.1.0",
      source: "garden/prismatic-legacy"
    }
  end

  @doc """
  Lists all traits in a specific category.

  """
  @spec list_category(atom()) :: [module()]
  def list_category(category) when is_atom(category) do
    PrismaticTraits.Registry.list_category(category)
  end

  @doc """
  Gets a trait module by category and name.

  """
  @spec get(atom(), atom()) :: {:ok, module()} | {:error, :not_found}
  def get(category, name) when is_atom(category) and is_atom(name) do
    PrismaticTraits.Registry.get(category, name)
  end

  @doc """
  Checks if a trait exists.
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
  """
  @spec search(String.t(), keyword()) :: [module()]
  def search(query, opts \\ []) do
    PrismaticTraits.Registry.search(query, opts)
  end
end
