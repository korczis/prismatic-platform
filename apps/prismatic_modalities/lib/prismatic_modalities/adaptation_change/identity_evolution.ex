defmodule PrismaticModalities.AdaptationChange.IdentityEvolution do
  @moduledoc """
  Identity Evolution Modality

  Self-concept change and adaptation

  Category: adaptation_change
  Driving Traits: flexibility, growth, self_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Identity Evolution"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Self-concept change and adaptation"
  end

  @impl true
  def driving_traits do
    [:flexibility, :growth, :self_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.IdentityEvolution.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.IdentityEvolution.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.IdentityEvolution.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
