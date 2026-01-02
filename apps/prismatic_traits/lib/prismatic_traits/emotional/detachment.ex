defmodule PrismaticTraits.Emotional.Detachment do
  @moduledoc """
  Detachment trait implementation representing a tendency towards emotional independence and reduced emotional involvement.

  This trait reflects a tendency toward maintaining an objective viewpoint and influences behaviors such as impartial decision-making and reduced emotional reactivity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves supportive and warm exchanges, which slightly enhance detachment by reinforcing objectivity
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions trigger a mild reduction in detachment as they may provoke unintended emotional reactions
      negative: 0.9,
      # During conflict, detachment significantly decreases as emotional responses can become harder to suppress
      conflict: 0.7
    },
    social_environment: %{
      # Familiar environments maintain baseline detachment as they are predictable
      familiar: 1.0,
      # Unfamiliar environments enhance detachment by prompting caution and observational behaviors
      unfamiliar: 1.2,
      # Supportive environments bolster detachment through encouragement of thoughtful reflection
      supportive: 1.1,
      # Hostile environments decrease detachment due to increased emotional strain
      hostile: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :detachment,
    # Reflects a moderate to high baseline intensity for maintaining emotional distance
    base_strength: 70,
    description: """
    Emotional Detachment represents a person's ability to remain emotionally uninvolved and objective in various situations.
    This trait influences behaviors such as maintaining neutrality in emotionally charged scenarios and prioritizing rational analysis over emotional input.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Emotional.Passion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_control,
      :conflict_resolution,
      :interpersonal_relations,
      :self_reflection
    ],
    prompt_instructions: """
    Express detachment by emphasizing logical reasoning and maintaining emotional distance.

    Specifically:
    - Use an objective tone with minimal emotional language
    - Choose words that reflect neutrality and analysis
    - Frame discussions from an abstract, big-picture perspective
    - Limit emotional expression to maintain focus on facts
    - Approach interactions with a calm and measured demeanor
    """,
    state: [
      emotional_control: 0.8,
      objective_analysis: 0.7,
      interpersonal_distance: 0.75,
      stress_resilience: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly enhance emotional control and objective analysis as they reinforce the trait's baseline state.
    %__MODULE__{
      state
      | emotional_control: min(1.0, state.emotional_control + 0.05),
        objective_analysis: min(1.0, state.objective_analysis + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions reduce emotional control and interpersonal distance due to their potential to provoke emotional responses.
    %__MODULE__{
      state
      | emotional_control: max(0.2, state.emotional_control - 0.1),
        interpersonal_distance: max(0.2, state.interpersonal_distance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations significantly lower emotional control and objective analysis as emotional involvement increases.
    %__MODULE__{
      state
      | emotional_control: max(0.2, state.emotional_control - 0.2),
        objective_analysis: max(0.2, state.objective_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance stress resilience and objective analysis by providing a stable foundation for detachment.
    %__MODULE__{
      state
      | stress_resilience: min(1.0, state.stress_resilience + 0.1),
        objective_analysis: min(1.0, state.objective_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_control = Map.get(state, :emotional_control, 0.8)
    objective_analysis = Map.get(state, :objective_analysis, 0.7)

    """
    Express detachment by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain a balanced tone that reflects emotional control level of #{emotional_control}
    - Highlight logical, objective analysis proportionate to #{objective_analysis}
    - Frame interactions with a focus on neutrality and thoughtful reflection
    - Limit emotional language to reinforce a detached perspective
    - Emphasize analytical reasoning in communication
    """
  end
end
