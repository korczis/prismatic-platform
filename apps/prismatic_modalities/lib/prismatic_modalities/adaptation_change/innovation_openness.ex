defmodule PrismaticModalities.AdaptationChange.InnovationOpenness do
  @moduledoc """
  Innovation Openness Modality

  New idea reception and trial willingness

  Category: adaptation_change
  Driving Traits: openness, curiosity, risk_tolerance
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Innovation Openness"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "New idea reception and trial willingness"
  end

  @impl true
  def driving_traits do
    [:openness, :curiosity, :risk_tolerance]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
