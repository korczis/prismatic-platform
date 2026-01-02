defmodule PrismaticModalities.StressCoping.SocialCopingStyle do
  @moduledoc """
  Social Coping Style Modality

  Relationship-based stress management

  Category: stress_coping
  Driving Traits: social_support, connection, openness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Social Coping Style"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Relationship-based stress management"
  end

  @impl true
  def driving_traits do
    [:social_support, :connection, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.SocialCopingStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.SocialCopingStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.SocialCopingStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
