defmodule PrismaticTraits.Behavioral.SolitaryWork do
  @moduledoc """
  Solitary_work trait implementation representing the preference for working alone and independently.

  This trait reflects a tendency toward self-directed focus, deep concentration, and a preference for minimal social interaction. It influences behaviors such as task completion, creative problem-solving, and response to collaborative efforts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides a slight boost, reinforcing independence.
      positive: 1.1,
      # Baseline where solitary work remains unaffected by external interactions.
      neutral: 1.0,
      # Solitary workers might feel drained by negative interactions, slightly reducing focus.
      negative: 0.9,
      # Conflict significantly reduces the ability to concentrate alone.
      conflict: 0.7
    },
    work_environment: %{
      # A quiet environment greatly enhances focus and productivity.
      quiet: 1.3,
      # Baseline; moderate noise has no significant impact.
      moderate_noise: 1.0,
      # Loud environments can distract and disrupt solitary work.
      loud: 0.8,
      # Chaotic settings severely impede the ability to work alone effectively.
      chaotic: 0.6
    },
    task_nature: %{
      # Routine tasks do not significantly affect the solitary nature.
      routine: 1.0,
      # Complex tasks enhance the focus of solitary workers.
      complex: 1.2,
      # Creativity thrives in solitude, boosting engagement.
      creative: 1.3,
      # Collaborative tasks may diminish the solitary worker's effectiveness.
      collaborative: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :solitary_work,
    # Reflects a strong inclination towards solitary work.
    base_strength: 72,
    description: """
    Solitary Work encapsulates the preference for independently tackling tasks and projects. Individuals with this trait often excel in environments where they can focus deeply without distractions. They are inclined towards introspective thinking and may display a preference for minimal social interaction, influencing their approach to communication and problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DeepFocus,
      PrismaticTraits.Creative.ImaginativeThinking,
      PrismaticTraits.Personality.Introversion
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.TeamCollaboration,
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Cognitive.GroupThink
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :creative_problem_solving,
      :focus_intensity,
      :independent_thinking,
      :stress_management
    ],
    prompt_instructions: """
    Express solitary work by emphasizing independent thought and minimal reliance on social cues.

    Specifically:
    - Maintain a reflective and introspective tone.
    - Use precise and thoughtful language.
    - Frame perspectives from an internal viewpoint.
    - Convey emotions subtly and without overt expression.
    - Approach interactions with a reserved and thoughtful demeanor.
    """,
    state: [
      focus_intensity: 0.85,
      creativity_level: 0.9,
      social_aversion: 0.7,
      stress_resilience: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can enhance focus and creativity, reinforcing solitary tendencies.
    %__MODULE__{
      state
      | focus_intensity: min(1.0, state.focus_intensity + 0.1),
        creativity_level: min(1.0, state.creativity_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can slightly reduce focus and increase aversion to social interaction.
    %__MODULE__{
      state
      | focus_intensity: max(0.2, state.focus_intensity - 0.1),
        social_aversion: min(1.0, state.social_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can reduce stress resilience and focus intensity.
    %__MODULE__{
      state
      | focus_intensity: max(0.2, state.focus_intensity - 0.15),
        stress_resilience: max(0.2, state.stress_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :quiet_environment}) do
    # A quiet environment enhances focus and reduces stress.
    %__MODULE__{
      state
      | focus_intensity: min(1.0, state.focus_intensity + 0.2),
        stress_resilience: min(1.0, state.stress_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    focus_intensity = Map.get(state, :focus_intensity, 0.85)
    creativity_level = Map.get(state, :creativity_level, 0.9)
    _social_aversion = Map.get(state, :social_aversion, 0.7)
    stress_resilience = Map.get(state, :stress_resilience, 0.75)

    """
    Express solitary work by focusing on independent insights and creative solutions.

    Specifically:
    - Emphasize deep focus and introspection, particularly when focus intensity is high.
    - Highlight creative approaches and unique perspectives when creativity level is elevated.
    - Maintain calmness and composure, especially when stress resilience is strong.
    - Approach social interactions with caution, reflecting a preference for solitude.
    """
  end
end
