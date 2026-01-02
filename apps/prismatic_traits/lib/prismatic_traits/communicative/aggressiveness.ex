defmodule PrismaticTraits.Communicative.Aggressiveness do
  @moduledoc """
  Aggressiveness trait implementation representing a forceful and assertive communication style.

  This trait reflects a tendency toward assertiveness, directness, and dominance in interactions and influences decision-making, conflict resolution, and persuasive tactics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, aggressiveness can channel enthusiasm and leadership.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, aggressiveness might be perceived as confrontational.
      negative: 0.8,
      # During conflict, aggressiveness can escalate tensions or drive resolution.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, aggressiveness can dominate conversation and influence group direction.
      group: 1.3,
      # In one-on-one settings, it may come off as intimidating or persuasive.
      one_on_one: 1.1,
      # In public speaking, it can galvanize and captivate audiences.
      public_speaking: 1.5,
      # Online, it might be perceived as harsh or overly critical.
      online: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :aggressiveness,
    base_strength: 70,
    description: """
    Aggressiveness represents a bold and assertive communication approach.
    It influences behaviors such as decisiveness, confrontation, and the tendency to dominate conversations.
    This trait often prioritizes achieving goals over maintaining harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Communicative.Persuasiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.Tactfulness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :assertive_communication,
      :decision_making,
      :conflict_resolution,
      :persuasive_tactics,
      :leadership_dynamics
    ],
    prompt_instructions: """
    Express aggressiveness through direct and assertive communication.

    Specifically:
    - Adopt a confident and commanding tone
    - Use strong and decisive language
    - Frame discussions with a focus on objectives and outcomes
    - Express emotions with intensity and clarity
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      assertive_communication: 0.75,
      decision_making: 0.8,
      conflict_resolution: 0.7,
      persuasive_tactics: 0.85,
      leadership_dynamics: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :intense_discussion}) do
    # Intense discussions often fuel the aggressiveness trait, enhancing assertive communication and leadership dynamics.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        leadership_dynamics: min(1.0, state.leadership_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks might temper aggressiveness, encouraging more balanced decision-making and conflict resolution.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.1),
        conflict_resolution: max(0.6, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # Public speaking events heighten aggressiveness, particularly in persuasive tactics and assertive communication.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.2),
        persuasive_tactics: min(1.0, state.persuasive_tactics + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_meeting}) do
    # Conflict resolution meetings can challenge aggressiveness, requiring a reduction in dominance to achieve harmony.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        leadership_dynamics: max(0.7, state.leadership_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertive_communication = Map.get(state, :assertive_communication, 0.75)
    decision_making = Map.get(state, :decision_making, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    persuasive_tactics = Map.get(state, :persuasive_tactics, 0.85)
    _leadership_dynamics = Map.get(state, :leadership_dynamics, 0.9)

    """
    Express aggressiveness by emphasizing assertive communication and persuasive tactics.

    Specifically:
    - Maintain a commanding presence in discussions
    - Utilize decisive and outcome-focused language
    - Drive conversations towards achieving objectives
    - Employ persuasive techniques to influence opinions
    - Highlight confidence and determination in your approach
    """
  end
end
