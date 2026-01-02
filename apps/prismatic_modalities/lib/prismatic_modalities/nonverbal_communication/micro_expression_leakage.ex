defmodule PrismaticModalities.NonverbalCommunication.MicroExpressionLeakage do
  @moduledoc """
  Micro Expression Leakage Modality

  Brief authentic emotion glimpses

  Category: nonverbal_communication
  Driving Traits: emotional_authenticity, self_awareness, emotional_control
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.MicroExpressionLeakage.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.MicroExpressionLeakage.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.MicroExpressionLeakage.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
