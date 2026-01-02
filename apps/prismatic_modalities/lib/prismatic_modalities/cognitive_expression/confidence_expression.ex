defmodule PrismaticModalities.CognitiveExpression.ConfidenceExpression do
  @moduledoc """
  Confidence Expression Modality

  Certainty level communication style

  Category: cognitive_expression
  Driving Traits: confidence, self_efficacy, epistemic_humility
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Confidence Expression"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Certainty level communication style"
  end

  @impl true
  def driving_traits do
    [:confidence, :self_efficacy, :epistemic_humility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CognitiveExpression.ConfidenceExpression.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CognitiveExpression.ConfidenceExpression.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CognitiveExpression.ConfidenceExpression.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
