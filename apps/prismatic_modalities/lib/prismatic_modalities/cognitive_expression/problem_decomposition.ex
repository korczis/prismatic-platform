defmodule PrismaticModalities.CognitiveExpression.ProblemDecomposition do
  @moduledoc """
  Problem Decomposition Modality

  Complex issue breaking-down methodology

  Category: cognitive_expression
  Driving Traits: analytical_rigor, systematic_thinking, problem_solving
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Problem Decomposition"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Complex issue breaking-down methodology"
  end

  @impl true
  def driving_traits do
    [:analytical_rigor, :systematic_thinking, :problem_solving]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
