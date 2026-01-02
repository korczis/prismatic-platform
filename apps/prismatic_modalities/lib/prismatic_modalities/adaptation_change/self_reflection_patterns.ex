defmodule PrismaticModalities.AdaptationChange.SelfReflectionPatterns do
  @moduledoc """
  Self Reflection Patterns Modality

  Introspection and analysis approach

  Category: adaptation_change
  Driving Traits: introspection, self_awareness, depth
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Self Reflection Patterns"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Introspection and analysis approach"
  end

  @impl true
  def driving_traits do
    [:introspection, :self_awareness, :depth]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.SelfReflectionPatterns.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.SelfReflectionPatterns.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.SelfReflectionPatterns.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
