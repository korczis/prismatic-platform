defmodule PrismaticModalities.CreativeExpressive.CreativeConfidence do
  @moduledoc """
  Creative Confidence Modality

  Artistic ability belief and expression

  Category: creative_expressive
  Driving Traits: self_efficacy, confidence, expression
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Creative Confidence"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Artistic ability belief and expression"
  end

  @impl true
  def driving_traits do
    [:self_efficacy, :confidence, :expression]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
