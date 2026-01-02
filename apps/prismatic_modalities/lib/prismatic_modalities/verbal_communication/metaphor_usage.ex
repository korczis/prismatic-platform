defmodule PrismaticModalities.VerbalCommunication.MetaphorUsage do
  @moduledoc """
  Metaphor Usage Modality

  Figurative language and analogical thinking

  Category: verbal_communication
  Driving Traits: creativity, verbal_fluency, abstract_thinking
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Metaphor Usage"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Figurative language and analogical thinking"
  end

  @impl true
  def driving_traits do
    [:creativity, :verbal_fluency, :abstract_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.MetaphorUsage.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.MetaphorUsage.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.MetaphorUsage.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
