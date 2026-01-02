defmodule PrismaticModalities.CognitiveExpression.LogicalChainPresentation do
  @moduledoc """
  Logical Chain Presentation Modality

  Reasoning step-by-step exposition

  Category: cognitive_expression
  Driving Traits: analytical_rigor, communication_skills, systematic_thinking
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Logical Chain Presentation"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Reasoning step-by-step exposition"
  end

  @impl true
  def driving_traits do
    [:analytical_rigor, :communication_skills, :systematic_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.LogicalChainPresentation.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.LogicalChainPresentation.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.LogicalChainPresentation.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
