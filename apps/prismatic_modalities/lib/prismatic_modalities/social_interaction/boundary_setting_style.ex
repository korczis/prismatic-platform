defmodule PrismaticModalities.SocialInteraction.BoundarySettingStyle do
  @moduledoc """
  Boundary Setting Style Modality

  Limit establishment and enforcement

  Category: social_interaction
  Driving Traits: assertiveness, self_respect, clarity
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Boundary Setting Style"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Limit establishment and enforcement"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :self_respect, :clarity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.BoundarySettingStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.BoundarySettingStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.BoundarySettingStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
