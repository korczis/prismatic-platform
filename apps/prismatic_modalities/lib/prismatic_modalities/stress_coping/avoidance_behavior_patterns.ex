defmodule PrismaticModalities.StressCoping.AvoidanceBehaviorPatterns do
  @moduledoc """
  Avoidance Behavior Patterns Modality

  Stress-inducing situation evasion tendency

  Category: stress_coping
  Driving Traits: anxiety, avoidance, self_protection
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Avoidance Behavior Patterns"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Stress-inducing situation evasion tendency"
  end

  @impl true
  def driving_traits do
    [:anxiety, :avoidance, :self_protection]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.AvoidanceBehaviorPatterns.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.AvoidanceBehaviorPatterns.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.AvoidanceBehaviorPatterns.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
