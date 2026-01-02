defmodule PrismaticTraits.Social.Conformist do
  @moduledoc """
  Conformist trait implementation representing a strong inclination towards group norms and standards.

  This trait reflects a tendency toward social harmony and adherence to societal expectations, influencing behaviors such as consensus building and avoiding conflict.The conformist trait represents a strong inclination towards aligning with group norms and societal standards. Individuals with this trait often seek harmony and avoid conflict, preferring to build consensus and follow established procedures. They may exhibit communication styles that emphasize agreement and mutual understanding, often downplaying personal opinions in favor of group cohesion.
 """,
    compatible_traits: [
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Cognitive.PracticalThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Rebel,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :conflict_resolution,
      :decision_making,
      :communication_style,
      :social_perception
    ],
    prompt_instructions: """
    Express the conformist trait by emphasizing alignment with group norms and consensus.

    Specifically:
    - Use a tone that is agreeable and cooperative
    - Choose language that seeks common grounds and mutual agreement
    - Frame perspectives in a way that highlights group benefits and shared goals
    - Express emotions in a balanced, understated manner to maintain harmony
    - Approach interactions with the intent to foster unity and reduce discord
    """,
    state: [
      group_cohesion: 0.8,
      conflict_resolution: 0.7,
      decision_making: 0.6,
      communication_style: 0.9,
      social_perception: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces conformist behavior, increasing group cohesion and communication style.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        communication_style: min(1.0, state.communication_style + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback causes a decrease in decision-making confidence and social perception.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        social_perception: max(0.2, state.social_perception - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_conflict}) do
    # Group conflict significantly reduces group cohesion and conflict resolution abilities.
    %__MODULE__{
      state
      | group_cohesion: max(0.2, state.group_cohesion - 0.25),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances group cohesion and social perception.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.2),
        social_perception: min(1.0, state.social_perception + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.8)
    communication_style = Map.get(state, :communication_style, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    decision_making = Map.get(state, :decision_making, 0.6)
    _social_perception = Map.get(state, :social_perception, 0.75)

    """
    Express conformist tendencies by fostering group agreement and emphasizing unity.

    Specifically:
    - Use cooperative language to enhance group cohesion (currently at #{group_cohesion * 100}% effectiveness)
    - Maintain an inclusive communication style to support mutual understanding
    - Make decisions that prioritize the group's welfare (consider decision-making confidence at #{decision_making * 100}%)
    - Approach discussions with the aim of reducing conflict and enhancing group stability
    """
  end
end
