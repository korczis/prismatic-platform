defmodule PrismaticModalities.AdaptationChange.TraditionBalance do
  @moduledoc """
  Tradition Balance Modality

  Stability and change integration approach

  Category: adaptation_change
  Driving Traits: stability, tradition, openness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Tradition Balance"

  @impl true
  def category, do: :adaptation_change

  @impl true
  def description do
    "Stability and change integration approach"
  end

  @impl true
  def driving_traits do
    [:stability, :tradition, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.AdaptationChange.TraditionBalance.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.AdaptationChange.TraditionBalance.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.AdaptationChange.TraditionBalance.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
