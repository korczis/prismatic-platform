defmodule PrismaticModalities.CognitiveExpression.QuestionAskingStyle do
  @moduledoc """
  Question Asking Style Modality

  Information seeking approach and depth

  Category: cognitive_expression
  Driving Traits: curiosity, analytical_thinking, thoroughness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Question Asking Style"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Information seeking approach and depth"
  end

  @impl true
  def driving_traits do
    [:curiosity, :analytical_thinking, :thoroughness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.QuestionAskingStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.QuestionAskingStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.QuestionAskingStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
