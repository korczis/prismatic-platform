defmodule PrismaticModalities.VerbalCommunication.VocabularyComplexity do
  @moduledoc """
  Vocabulary Complexity Modality

  Word sophistication and technical language use in verbal expression.
  Higher expression levels indicate more sophisticated vocabulary choices,
  technical terminology usage, and complex sentence structures.

  ## Driving Traits

  - `analytical_rigor` (40%) - Precise, technical vocabulary preference
  - `verbal_fluency` (30%) - Range and flexibility of word choice
  - `education_level` (30%) - Exposure to advanced vocabulary

  ## Context Effects

  - `:formal` contexts increase vocabulary complexity by 20%
  - `:technical` contexts increase vocabulary complexity by 30%
  - `:casual` contexts decrease vocabulary complexity by 20%

  ## Examples

      iex> alias PrismaticModalities.VerbalCommunication.VocabularyComplexity
      iex> VocabularyComplexity.name()
      "Vocabulary Complexity"

      iex> VocabularyComplexity.category()
      :verbal_communication

      iex> profile = %{analytical_rigor: 0.8, verbal_fluency: 0.7, education_level: 0.6}
      iex> level = VocabularyComplexity.translate_traits(profile, %{})
      iex> is_float(level) and level >= 0.0 and level <= 1.0
      true
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :verbal_communication,
    driving_traits: [:analytical_rigor, :verbal_fluency, :education_level],
    trait_weights: %{
      analytical_rigor: 0.4,
      verbal_fluency: 0.3,
      education_level: 0.3
    },
    context_modifiers: %{
      formal: 1.2,
      casual: 0.8,
      technical: 1.3,
      professional: 1.1,
      social: 0.9
    }

  @impl true
  def name, do: "Vocabulary Complexity"

  @impl true
  def description do
    "Word sophistication and technical language use in verbal expression"
  end

  @doc """
  Translates trait profile to vocabulary complexity expression level.

  ## Examples

      iex> alias PrismaticModalities.VerbalCommunication.VocabularyComplexity
      iex> profile = %{analytical_rigor: 0.8, verbal_fluency: 0.7, education_level: 0.6}
      iex> level = VocabularyComplexity.translate_traits(profile, %{})
      iex> Float.round(level, 2)
      0.71

      iex> level = VocabularyComplexity.translate_traits(profile, %{type: :formal})
      iex> Float.round(level, 2)
      0.85

      iex> level = VocabularyComplexity.translate_traits(profile, %{type: :casual})
      iex> Float.round(level, 2)
      0.57
  """
  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end

  @doc """
  Generates vocabulary complexity expression for a situation.

  Includes vocabulary level indicators based on expression level.

  ## Examples

      iex> alias PrismaticModalities.VerbalCommunication.VocabularyComplexity
      iex> state = %{expression_level: 0.8}
      iex> expr = VocabularyComplexity.express(state, %{type: :formal})
      iex> expr.vocabulary_level
      :sophisticated
  """
  @impl true
  @spec express(map() | term(), String.t()) :: term()
  def express(state, context) do
    level = Map.get(state, :expression_level, 0.5)

    vocabulary_level =
      cond do
        level >= 0.8 -> :sophisticated
        level >= 0.6 -> :professional
        level >= 0.4 -> :standard
        true -> :simple
      end

    %{
      modality: name(),
      category: category(),
      level: level,
      vocabulary_level: vocabulary_level,
      context: context,
      timestamp: DateTime.utc_now()
    }
  end
end
