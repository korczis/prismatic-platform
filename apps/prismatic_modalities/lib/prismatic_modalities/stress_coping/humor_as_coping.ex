defmodule PrismaticModalities.StressCoping.HumorAsCoping do
  @moduledoc """
  Humor As Coping Modality

  Comedy and levity in stress management

  Category: stress_coping
  Driving Traits: humor, resilience, perspective
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Humor As Coping"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Comedy and levity in stress management"
  end

  @impl true
  def driving_traits do
    [:humor, :resilience, :perspective]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
