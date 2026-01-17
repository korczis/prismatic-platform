defmodule PrismaticModalities.CognitiveExpression.DetailOrientation do
  @moduledoc """
  Detail Orientation Modality

  Granular vs high-level information focus

  Category: cognitive_expression
  Driving Traits: attention_to_detail, thoroughness, analytical_rigor
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Detail Orientation"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Granular vs high-level information focus"
  end

  @impl true
  def driving_traits do
    [:attention_to_detail, :thoroughness, :analytical_rigor]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
