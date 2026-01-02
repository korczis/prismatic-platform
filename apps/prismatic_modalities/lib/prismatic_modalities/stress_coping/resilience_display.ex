defmodule PrismaticModalities.StressCoping.ResilienceDisplay do
  @moduledoc """
  Resilience Display Modality

  Bouncing back demonstration and narrative

  Category: stress_coping
  Driving Traits: resilience, optimism, strength
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Resilience Display"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Bouncing back demonstration and narrative"
  end

  @impl true
  def driving_traits do
    [:resilience, :optimism, :strength]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.ResilienceDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.ResilienceDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.ResilienceDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
