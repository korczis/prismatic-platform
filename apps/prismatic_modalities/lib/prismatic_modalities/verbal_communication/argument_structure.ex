defmodule PrismaticModalities.VerbalCommunication.ArgumentStructure do
  @moduledoc """
  Argument Structure Modality

  Logical reasoning presentation patterns

  Category: verbal_communication
  Driving Traits: analytical_rigor, systematic_thinking, verbal_fluency
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Argument Structure"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Logical reasoning presentation patterns"
  end

  @impl true
  def driving_traits do
    [:analytical_rigor, :systematic_thinking, :verbal_fluency]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
