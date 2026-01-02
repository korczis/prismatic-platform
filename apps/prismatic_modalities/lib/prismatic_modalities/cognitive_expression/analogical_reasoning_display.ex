defmodule PrismaticModalities.CognitiveExpression.AnalogicalReasoningDisplay do
  @moduledoc """
  Analogical Reasoning Display Modality

  Comparison and metaphor usage

  Category: cognitive_expression
  Driving Traits: abstract_thinking, creativity, communication_skills
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Analogical Reasoning Display"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Comparison and metaphor usage"
  end

  @impl true
  def driving_traits do
    [:abstract_thinking, :creativity, :communication_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.AnalogicalReasoningDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.AnalogicalReasoningDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.AnalogicalReasoningDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
