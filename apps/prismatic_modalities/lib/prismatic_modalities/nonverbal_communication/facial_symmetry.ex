defmodule PrismaticModalities.NonverbalCommunication.FacialSymmetry do
  @moduledoc """
  Facial Symmetry Modality

  Expression balance and genuineness indicators

  Category: nonverbal_communication
  Driving Traits: emotional_authenticity, stress_level, composure
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Facial Symmetry"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Expression balance and genuineness indicators"
  end

  @impl true
  def driving_traits do
    [:emotional_authenticity, :stress_level, :composure]
  end

  @impl true
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
