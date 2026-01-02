defmodule PrismaticModalities.CreativeExpressive.CreativeProcessDisplay do
  @moduledoc """
  Creative Process Display Modality

  Artistic workflow and methodology

  Category: creative_expressive
  Driving Traits: process_orientation, reflection, sharing
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Creative Process Display"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Artistic workflow and methodology"
  end

  @impl true
  def driving_traits do
    [:process_orientation, :reflection, :sharing]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.CreativeProcessDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeProcessDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.CreativeProcessDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
