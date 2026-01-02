defmodule PrismaticModalities do
  @moduledoc """
  PrismaticModalities - Behavioral Expression Framework

  Comprehensive modality system translating psychological trait scores
  into observable agent behaviors across 150+ behavioral dimensions.

  ## Modality Categories (10 categories, 150 modalities)

  1. **Verbal Communication** - Language & speech expression (20 modalities)
  2. **Nonverbal Communication** - Body language & expression (16 modalities)
  3. **Cognitive Expression** - Thinking & problem-solving style (16 modalities)
  4. **Emotional Expression** - Feeling manifestation & regulation (14 modalities)
  5. **Social Interaction** - Relationship & group behavior (16 modalities)
  6. **Task Achievement** - Work style & goal pursuit (16 modalities)
  7. **Learning Knowledge** - Information acquisition & sharing (16 modalities)
  8. **Stress Coping** - Pressure response & recovery (14 modalities)
  9. **Adaptation Change** - Flexibility & evolution (12 modalities)
  10. **Creative Expressive** - Artistic & original expression (10 modalities)

  ## Core Concepts

  - **Modality**: Observable behavioral dimension driven by traits
  - **Expression Level**: 0.0-1.0 intensity of behavioral manifestation
  - **Trait Translation**: Mapping from trait scores to behavioral expressions
  - **Context Adaptation**: Situation-sensitive behavior modification

  ## Usage

      # Get available categories
      categories = PrismaticModalities.categories()

      # List modalities in a category
      modalities = PrismaticModalities.list_category(:verbal_communication)

      # Get modality module
      {:ok, module} = PrismaticModalities.get(:verbal_communication, :vocabulary_complexity)

      # Create modality state
      state = module.new_state()

      # Translate traits to expression
      expression = module.translate_traits(trait_profile, context)

  ## Integration with PrismaticTraits

      alias PrismaticTraits.Manager, as: TraitManager
      alias PrismaticModalities.Manager, as: ModalityManager

      # Create trait profile
      traits = TraitManager.new([{AnalyticalTrait, state}])

      # Translate to modalities
      modalities = ModalityManager.from_traits(traits, context)

      # Get behavioral expressions
      expressions = ModalityManager.express(modalities, situation)
  """

  alias PrismaticModalities.Registry

  @categories [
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

  @doc """
  Returns all modality categories.
  """
  @spec categories() :: [atom()]
  def categories, do: @categories

  @doc """
  Lists all modality modules in a category.
  """
  @spec list_category(atom()) :: [module()]
  @doc """
  Lists category given category.

    iex> PrismaticModalities.list_category(arg_1)
    [...]

    iex> PrismaticModalities.list_category(arg_2)
    [...]

    iex> PrismaticModalities.list_category(arg_3)
    [...]
  """
  def list_category(category) when category in @categories do
    Registry.list_category(category)
  end

  def list_category(_category), do: []

  @doc """
  Gets a specific modality module by category and name.
  """
  @spec get(atom(), atom()) :: {:ok, module()} | {:error, :not_found}
  @doc """
  Executes get.

    iex> PrismaticModalities.get(arg_1, "name_1")
    result

    iex> PrismaticModalities.get(arg_2, "name_2")
    result

    iex> PrismaticModalities.get(arg_3, "name_3")
    result
  """
  def get(category, modality_name) do
    Registry.get(category, modality_name)
  end

  @doc """
  Checks if a modality exists.
  """
  @spec exists?(atom(), atom()) :: boolean()
  def exists?(category, modality_name) do
    case get(category, modality_name) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Searches modalities by name or description.
  """
  @spec search(String.t()) :: [module()]
  @doc """
  Executes search.

    iex> PrismaticModalities.search(arg_1)
    result

    iex> PrismaticModalities.search(arg_2)
    result

    iex> PrismaticModalities.search(arg_3)
    result
  """
  def search(query) when is_binary(query) do
    Registry.search(query)
  end

  @doc """
  Returns library statistics.
  """
  @spec stats() :: map()
  def stats do
    %{
      total_modalities: Registry.count(),
      total_categories: length(@categories),
      version: "0.1.0",
      source: "IDEA-0013",
      categories: Enum.map(@categories, fn cat ->
        {cat, length(list_category(cat))}
      end) |> Enum.into(%{})
    }
  end

  @doc """
  Returns all modality modules.
  """
  @spec all() :: [module()]
  def all do
    Registry.all()
  end

  @doc """
  Translates a trait profile to modality expressions.
  """
  @spec translate_traits(map(), map()) :: map()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context \\ %{}) do
    all()
    |> Enum.reduce(%{}, fn modality_module, acc ->
      expression = modality_module.translate_traits(trait_profile, context)
      Map.put(acc, modality_module, expression)
    end)
  end
end
