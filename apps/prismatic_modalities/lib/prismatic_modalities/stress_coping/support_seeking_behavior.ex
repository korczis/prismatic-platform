defmodule PrismaticModalities.StressCoping.SupportSeekingBehavior do
  @moduledoc """
  Support Seeking Behavior Modality

  Help request patterns under stress

  Category: stress_coping
  Driving Traits: social_support, vulnerability, trust
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Support Seeking Behavior"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Help request patterns under stress"
  end

  @impl true
  def driving_traits do
    [:social_support, :vulnerability, :trust]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
