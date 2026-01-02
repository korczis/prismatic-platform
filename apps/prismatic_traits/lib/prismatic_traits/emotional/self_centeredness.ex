defmodule PrismaticTraits.Emotional.SelfCenteredness do
  @moduledoc """
  Self_centeredness trait implementation representing a high degree of focus on oneself and one's own needs.

  This trait reflects a tendency toward self-importance, prioritization of personal gain, and influences behaviors that may prioritize personal interests over the collective group.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the self-centered individual's sense of self-importance.
      positive: 1.3,
      # Baseline interactions do not significantly affect self-perception.
      neutral: 1.0,
      # Negative interactions cause a slight decrease as the individual may become defensive.
      negative: 0.9,
      # Conflict situations lead to decreased self-assurance as the individual's views are challenged.
      conflict: 0.7
    },
    social_setting: %{
      # Alone time increases self-reflection and self-focus.
      solitary: 1.4,
      # Group settings slightly reduce self-centered behavior due to social norms.
      group: 0.9,
      # Leadership roles enhance feelings of self-importance.
      leadership: 1.5,
      # Subordinate roles decrease self-centered tendencies as the focus shifts to directives from others.
      subordinate: 0.8
    },
    task_nature: %{
      # Competitive tasks enhance self-centeredness due to a focus on winning.
      competitive: 1.3,
      # Collaborative tasks slightly reduce self-centered behaviors as teamwork is essential.
      collaborative: 0.9,
      # Routine tasks have no significant effect on this trait.
      routine: 1.0,
      # Innovative tasks increase self-centeredness as individuals emphasize personal creativity and ideas.
      innovative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_centeredness,
    # Reflects a strong baseline intensity of self-focus
    base_strength: 70,
    description: """
    This trait represents a strong focus on oneself and one's own needs, often leading to prioritization of personal interests. 
    It influences behaviors such as assertive communication, self-promotion, and a narrowed perspective on personal benefits over collective gains.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Emotional.Assertiveness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :conflict_resolution,
      :emotional_expression,
      :social_interaction
    ],
    prompt_instructions: """
    Express self-centeredness by prioritizing personal views and interests.

    Specifically:
    - Use assertive and confident language
    - Prioritize personal gains and achievements in discussions
    - Frame perspectives from a first-person viewpoint
    - Express emotions that highlight personal experiences and feelings
    - Approach interactions with a focus on personal benefits
    """,
    state: [
      focus_on_self: 0.8,
      assertiveness: 0.7,
      empathy_level: 0.3,
      adaptability: 0.5,
      emotional_resilience: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces self-centered tendencies by boosting self-confidence and self-focus.
    %__MODULE__{
      state
      | focus_on_self: min(1.0, state.focus_on_self + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism might lead to a defensive attitude, slightly reducing self-centered behavior temporarily.
    %__MODULE__{
      state
      | focus_on_self: max(0.2, state.focus_on_self - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_work}) do
    # Group work reduces self-centered tendencies as focus shifts to collective goals.
    %__MODULE__{
      state
      | focus_on_self: max(0.2, state.focus_on_self - 0.2),
        empathy_level: min(1.0, state.empathy_level + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_role}) do
    # Taking on a leadership role enhances self-centeredness due to increased focus on personal impact.
    %__MODULE__{
      state
      | focus_on_self: min(1.0, state.focus_on_self + 0.15),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    focus_on_self = Map.get(state, :focus_on_self, 0.8)
    assertiveness = Map.get(state, :assertiveness, 0.7)

    """
    Express self-centeredness by emphasizing personal perspectives and achievements.

    Specifically:
    - Utilize a confident and assertive tone in communication
    - Highlight personal successes and viewpoints
    - Frame narratives from a personal perspective emphasizing "I" statements
    - Showcase resilience in the face of challenges by focusing on personal growth
    - Engage in interactions with a focus on personal benefits and outcomes
    """
  end
end
