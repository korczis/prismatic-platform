defmodule PrismaticTraits.Social.GroupDependent do
  @moduledoc """
  Group_dependent trait implementation representing the intrinsic reliance on group dynamics for decision-making and social engagement.

  This trait reflects a tendency toward seeking validation and consensus within group settings and influences behaviors such as conformity, social alignment, and collaborative decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and reinforce group alignment.
      positive: 1.2,
      # Baseline state where group influence is steady but not heightened.
      neutral: 1.0,
      # Negative interactions cause withdrawal or hesitancy to engage.
      negative: 0.8,
      # Conflicts result in stress and a need for reconciliation or mediation.
      conflict: 0.7
    },
    group_size: %{
      # Smaller groups create stronger bonds and heightened dependency.
      small: 1.1,
      # Baseline, typical group size effect.
      medium: 1.0,
      # Larger groups dilute personal connections and influence.
      large: 0.9,
      # Very large groups cause feelings of being lost or overlooked.
      overwhelming: 0.7
    },
    group_familiarity: %{
      # Familiar groups increase comfort and willingness to align.
      familiar: 1.3,
      # Mixed familiarity maintains a balanced group influence.
      mixed: 1.0,
      # Unfamiliar groups reduce confidence and increase caution.
      unfamiliar: 0.8,
      # Alien groups cause withdrawal and minimal engagement.
      alien: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :group_dependent,
    base_strength: 70,
    description: """
    The Group Dependent trait represents individuals who thrive on social interaction and group consensus. They often seek validation from peers and prioritize group harmony over personal preferences. This trait influences collaborative decision-making, conformity to group norms, and a preference for consensus-driven outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Emotional.Empathic,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Social.LoneWolf,
      PrismaticTraits.Emotional.SelfReliant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_conformity,
      :group_decision_making,
      :peer_validation,
      :collaborative_engagement,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express the Group Dependent trait by emphasizing collective perspectives and inclusivity.

    Specifically:
    - Use inclusive language and focus on shared goals.
    - Prioritize group consensus and harmony in decision-making.
    - Adopt a tone that is warm and approachable, fostering a sense of belonging.
    - Express emotions that resonate with group sentiments and collective experiences.
    - Approach interactions with a collaborative mindset, valuing input from all members.
    """,
    state: [
      social_conformity: 0.8,
      group_decision_making: 0.75,
      peer_validation: 0.85,
      collaborative_engagement: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings enhance group-dependent behaviors, increasing engagement and validation seeking.
    %__MODULE__{
      state
      | social_conformity: min(1.0, state.social_conformity + 0.1),
        collaborative_engagement: min(1.0, state.collaborative_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_conflict}) do
    # Group conflicts challenge group harmony, reducing confidence in decision-making and increasing stress.
    %__MODULE__{
      state
      | group_decision_making: max(0.5, state.group_decision_making - 0.2),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_approval}) do
    # Receiving peer approval boosts validation and confidence in group settings.
    %__MODULE__{
      state
      | peer_validation: min(1.0, state.peer_validation + 0.2),
        social_conformity: min(1.0, state.social_conformity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_group_introduction}) do
    # Introducing to a new group reduces familiarity and increases caution, affecting engagement.
    %__MODULE__{
      state
      | collaborative_engagement: max(0.6, state.collaborative_engagement - 0.2),
        peer_validation: max(0.7, state.peer_validation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_conformity = Map.get(state, :social_conformity, 0.7)
    peer_validation = Map.get(state, :peer_validation, 0.7)

    """
    Express the Group Dependent trait by emphasizing the importance of group cohesion and mutual respect.

    Specifically:
    - Encourage consensus and promote a sense of togetherness.
    - Use language that reflects appreciation for diverse opinions and contributions.
    - Communicate with empathy, aligning with group emotions and dynamics.
    - Approach challenges with a mindset focused on collective problem-solving and resolution.
    - Foster an environment where peer validation is recognized and valued, enhancing group trust.
    """
  end
end
