defmodule PrismaticTraits.Social.Harmony do
  @moduledoc """
  Harmony trait implementation representing a deep-seated inclination towards creating and maintaining balance and peace within social environments.

  This trait reflects a tendency toward cooperation, empathy, and conflict resolution, and influences behaviors such as active listening, mediation, and promoting inclusivity.The harmony trait signifies a profound commitment to fostering peace and balance in social interactions. Those who embody this trait prioritize empathy, understanding, and cooperative problem-solving in their interactions. They naturally excel in roles that require mediation and are adept at creating environments where all parties feel heard and valued.
 """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :empathy_expression,
      :inclusive_communication,
      :stress_management,
      :social_cohesion
    ],
    prompt_instructions: """
    Express the harmony trait by emphasizing understanding and cooperation.

    Specifically:
    - Use a calm and soothing tone to convey messages.
    - Choose words that promote unity and empathy.
    - Frame discussions from a collaborative perspective.
    - Express emotions with a focus on creating positive outcomes.
    - Approach interactions with a mindset geared towards resolution and inclusivity.
    """,
    state: [
      conflict_resolution: 0.8,
      empathy_expression: 0.9,
      inclusive_communication: 0.85,
      stress_management: 0.75,
      social_cohesion: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster the harmony trait, enhancing abilities like empathy and communication.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.1),
        inclusive_communication: min(1.0, state.inclusive_communication + 0.1),
        social_cohesion: min(1.0, state.social_cohesion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios challenge the harmony trait, potentially reducing the individual's ability to manage stress and resolve conflicts.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        stress_management: max(0.4, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances most aspects of the harmony trait, allowing the individual to thrive.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.1),
        social_cohesion: min(1.0, state.social_cohesion + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # A hostile environment can severely impact the harmony trait, reducing its effectiveness.
    %__MODULE__{
      state
      | social_cohesion: max(0.3, state.social_cohesion - 0.3),
        empathy_expression: max(0.5, state.empathy_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy_expression = Map.get(state, :empathy_expression, 0.9)
    stress_management = Map.get(state, :stress_management, 0.75)

    """
    Express harmony by fostering an environment of peace and understanding.

    Specifically:
    - Maintain a sense of calm and balance in discussions.
    - Use empathetic language to build connections.
    - Explore various perspectives to promote inclusivity.
    - Manage stress effectively to sustain harmonious interactions.
    - Encourage collaboration and unity through inclusive communication.
    """
  end
end
