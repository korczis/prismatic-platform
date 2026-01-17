defmodule PrismaticModalities.NonverbalCommunication.MicroExpressionLeakage do
  @moduledoc """
  Micro Expression Leakage Modality

  Brief authentic emotion glimpses

  Category: nonverbal_communication
  Driving Traits: emotional_authenticity, self_awareness, emotional_control
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Micro Expression Leakage"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Brief authentic emotion glimpses"
  end

  @impl true
  def driving_traits do
    [:emotional_authenticity, :self_awareness, :emotional_control]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
