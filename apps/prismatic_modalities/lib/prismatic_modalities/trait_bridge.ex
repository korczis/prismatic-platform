defmodule PrismaticModalities.TraitBridge do
  @moduledoc """
  Bridge between PrismaticTraits and PrismaticModalities.

  Provides seamless integration for translating psychological trait profiles
  into behavioral modality expressions.

  ## Usage

      alias PrismaticTraits.Manager, as: TraitManager
      alias PrismaticModalities.TraitBridge

      # Create trait profile
      traits = TraitManager.new([
        {AnalyticalTrait, %{...}},
        {CreativeTrait, %{...}}
      ])

      # Convert traits to trait profile map
      trait_profile = TraitBridge.traits_to_profile(traits)

      # Generate modality expressions
      modalities = TraitBridge.translate_to_modalities(traits, context)

      # Get behavioral description
      description = TraitBridge.behavioral_description(traits, context)
  """

  alias PrismaticModalities.Manager, as: ModalityManager

  @doc """
  Converts a PrismaticTraits collection to a trait profile map.

  Takes trait states and extracts relevant trait scores for modality calculation.
  """
  @spec traits_to_profile(map()) :: map()
  @doc """
  Executes traits to profile.

    iex> PrismaticModalities.TraitBridge.traits_to_profile(arg_1)
    result

    iex> PrismaticModalities.TraitBridge.traits_to_profile(arg_2)
    result

    iex> PrismaticModalities.TraitBridge.traits_to_profile(arg_3)
    result
  """
  def traits_to_profile(traits) when is_map(traits) do
    traits
    |> Enum.reduce(%{}, fn {trait_module, state}, acc ->
      # Extract trait values from state
      trait_values = extract_trait_values(trait_module, state)
      Map.merge(acc, trait_values)
    end)
  end

  @doc """
  Translates a PrismaticTraits collection to modality expressions.
  """
  @spec translate_to_modalities(map(), map()) :: map()
  @doc """
  Executes translate to modalities.

    iex> PrismaticModalities.TraitBridge.translate_to_modalities(arg_1, arg_1)
    result

    iex> PrismaticModalities.TraitBridge.translate_to_modalities(arg_2, arg_2)
    result

    iex> PrismaticModalities.TraitBridge.translate_to_modalities(arg_3, arg_3)
    result
  """
  def translate_to_modalities(traits, context \\ %{}) do
    trait_profile = traits_to_profile(traits)
    ModalityManager.from_traits(trait_profile, context)
  end

  @doc """
  Generates a combined behavioral description from traits.
  """
  @spec behavioral_description(map(), map(), keyword()) :: String.t()
  @doc """
  Executes behavioral description.

    iex> PrismaticModalities.TraitBridge.behavioral_description(arg_1, arg_1, arg_1)
    result

    iex> PrismaticModalities.TraitBridge.behavioral_description(arg_2, arg_2, arg_2)
    result

    iex> PrismaticModalities.TraitBridge.behavioral_description(arg_3, arg_3, arg_3)
    result
  """
  def behavioral_description(traits, context \\ %{}, opts \\ []) do
    modalities = translate_to_modalities(traits, context)
    ModalityManager.to_behavioral_prompt(modalities, opts)
  end

  @doc """
  Gets the dominant behavioral modalities for a trait profile.
  """
  @spec dominant_modalities(map(), map(), non_neg_integer()) :: [{module(), float()}]
  @doc """
  Executes dominant modalities.

    iex> PrismaticModalities.TraitBridge.dominant_modalities(arg_1, arg_1, arg_1)
    result

    iex> PrismaticModalities.TraitBridge.dominant_modalities(arg_2, arg_2, arg_2)
    result

    iex> PrismaticModalities.TraitBridge.dominant_modalities(arg_3, arg_3, arg_3)
    result
  """
  def dominant_modalities(traits, context \\ %{}, count \\ 5) do
    modalities = translate_to_modalities(traits, context)

    modalities
    |> Enum.map(fn {module, state} -> {module, Map.get(state, :expression_level, 0)} end)
    |> Enum.sort_by(fn {_m, level} -> level end, :desc)
    |> Enum.take(count)
  end

  @doc """
  Calculates behavioral profile categories from traits.
  """
  @spec behavioral_profile(map(), map()) :: map()
  @doc """
  Executes behavioral profile.

    iex> PrismaticModalities.TraitBridge.behavioral_profile(arg_1, arg_1)
    result

    iex> PrismaticModalities.TraitBridge.behavioral_profile(arg_2, arg_2)
    result

    iex> PrismaticModalities.TraitBridge.behavioral_profile(arg_3, arg_3)
    result
  """
  def behavioral_profile(traits, context \\ %{}) do
    modalities = translate_to_modalities(traits, context)
    ModalityManager.behavioral_profile(modalities)
  end

  @doc """
  Generates situation-specific behavioral expressions.
  """
  @spec express_in_situation(map(), map()) :: [map()]
  @doc """
  Executes express in situation.

    iex> PrismaticModalities.TraitBridge.express_in_situation(arg_1, arg_1)
    result

    iex> PrismaticModalities.TraitBridge.express_in_situation(arg_2, arg_2)
    result

    iex> PrismaticModalities.TraitBridge.express_in_situation(arg_3, arg_3)
    result
  """
  def express_in_situation(traits, situation) do
    modalities = translate_to_modalities(traits, situation)
    ModalityManager.express(modalities, situation)
  end

  @doc """
  Maps trait types to modality categories for analysis.
  """
  @spec trait_to_modality_mapping() :: map()
  def trait_to_modality_mapping do
    %{
      # Cognitive traits primarily influence these modality categories
      cognitive: [:cognitive_expression, :verbal_communication, :learning_knowledge],
      # Emotional traits influence these categories
      emotional: [:emotional_expression, :stress_coping, :nonverbal_communication],
      # Behavioral traits influence these categories
      behavioral: [:social_interaction, :task_achievement, :adaptation_change],
      # Motivational traits influence these categories
      motivational: [:task_achievement, :creative_expressive, :adaptation_change]
    }
  end

  # Private functions

  defp extract_trait_values(trait_module, state) do
    # Try to get trait type and extract values
    if function_exported?(trait_module, :trait_type, 0) do
      trait_type = trait_module.trait_type()

      # Extract numeric values from state that look like trait scores
      state
      |> Map.from_struct()
      |> Enum.filter(fn {_k, v} -> is_number(v) and v >= 0.0 and v <= 1.0 end)
      |> Enum.map(fn {k, v} -> {:"#{trait_type}_#{k}", v} end)
      |> Enum.into(%{})
    else
      # Fallback: extract any numeric 0.0-1.0 values
      extract_numeric_traits(state)
    end
  rescue
    _ -> extract_numeric_traits(state)
  end

  defp extract_numeric_traits(state) when is_map(state) do
    state
    |> Enum.filter(fn
      {_k, v} when is_number(v) -> v >= 0.0 and v <= 1.0
      _ -> false
    end)
    |> Enum.into(%{})
  end

  defp extract_numeric_traits(_), do: %{}
end
