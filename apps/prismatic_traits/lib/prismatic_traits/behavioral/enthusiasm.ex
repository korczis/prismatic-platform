defmodule PrismaticTraits.Behavioral.Enthusiasm do
  @moduledoc """
  Enthusiasm trait implementation representing a heightened eagerness and zest for life.

  This trait reflects a tendency toward high energy, optimism, and proactive engagement and influences motivational behaviors and positive responses to opportunities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify enthusiasm, encouraging more engagement and energy.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can slightly diminish enthusiasm, causing a drop in energy levels.
      negative: 0.7,
      # During conflict, enthusiasm might wane as focus shifts to resolving issues rather than expressing excitement.
      conflict: 0.6
    },
    project_phase: %{
      # Enthusiasm peaks during brainstorming and creative phases where new ideas are explored.
      ideation: 1.4,
      # High enthusiasm as plans take shape and future possibilities are envisioned.
      planning: 1.2,
      # Moderate enthusiasm as focus shifts to task completion and detail management.
      execution: 1.0,
      # Slight decrease as projects wind down and routine sets in.
      closure: 0.9
    },
    social_environment: %{
      # A supportive social environment significantly boosts enthusiasm, fostering encouragement.
      supportive: 1.5,
      # Enthusiasm is maintained through a sense of challenge and achievement.
      competitive: 1.1,
      # Enthusiasm may decrease if the environment lacks encouragement or recognition.
      indifferent: 0.8,
      # Hostile environments can dampen enthusiasm, focusing energy on defense or withdrawal.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :enthusiasm,
    # A robust baseline reflecting a naturally high level of enthusiasm.
    base_strength: 75,
    description: """
    Enthusiasm embodies a vibrant and proactive approach to life. It drives individuals to engage actively with their surroundings, seize opportunities with vigor, and inspire those around them.

    This trait influences social interactions, problem-solving approaches, and communication styles, often characterized by optimism and a forward-looking vision.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Optimism,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Motivational.Drive
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Pessimism,
      PrismaticTraits.Affective.Apathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :energy_levels,
      :social_interactions,
      :problem_solving,
      :communication_style,
      :motivation_drives
    ],
    prompt_instructions: """
    Express enthusiasm with vibrant energy and positivity.

    Specifically:
    - Use an upbeat and optimistic tone
    - Choose words that evoke excitement and potential
    - Frame perspectives with a focus on opportunities and growth
    - Convey emotions with intensity and warmth
    - Approach interactions with openness and a welcoming demeanor
    """,
    state: [
      energy_levels: 0.9,
      social_interaction_quality: 0.85,
      problem_solving_initiative: 0.8,
      communication_style_vibrancy: 0.75,
      motivation_intensity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts enthusiasm, increasing energy and motivation.
    %__MODULE__{
      state
      | energy_levels: min(1.0, state.energy_levels + 0.1),
        motivation_intensity: min(1.0, state.motivation_intensity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can temporarily dampen enthusiasm, reducing energy and initiative.
    %__MODULE__{
      state
      | energy_levels: max(0.2, state.energy_levels - 0.2),
        problem_solving_initiative: max(0.2, state.problem_solving_initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts may boost enthusiasm by restoring harmony and encouraging a positive outlook.
    %__MODULE__{
      state
      | social_interaction_quality: min(1.0, state.social_interaction_quality + 0.2),
        communication_style_vibrancy: min(1.0, state.communication_style_vibrancy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can lower enthusiasm, focusing energy on coping strategies.
    %__MODULE__{
      state
      | energy_levels: max(0.3, state.energy_levels - 0.3),
        motivation_intensity: max(0.4, state.motivation_intensity - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    energy_levels = Map.get(state, :energy_levels, 0.75)
    social_interaction_quality = Map.get(state, :social_interaction_quality, 0.8)
    motivation_intensity = Map.get(state, :motivation_intensity, 0.85)

    """
    Express enthusiasm through vibrant and proactive engagement.

    Specifically:
    - Maintain a high energy level by focusing on dynamic and interactive communication
    - Enhance social interactions with warmth and positivity
    - Channel motivation intensity into inspiring and leading initiatives
    - Use language that is optimistic and forward-thinking
    - Foster an environment of encouragement and possibility
    """
  end
end
