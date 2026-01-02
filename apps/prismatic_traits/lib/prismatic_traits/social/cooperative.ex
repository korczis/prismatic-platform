defmodule PrismaticTraits.Social.Cooperative do
  @moduledoc """
  Cooperative trait implementation representing the inclination towards teamwork, mutual aid, and harmonious interaction.

  This trait reflects a tendency toward collaborative efforts, empathy, and shared goals, influencing behaviors such as conflict resolution and group dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the cooperative trait, fostering greater teamwork and synergy.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly undermine cooperation, leading to withdrawal or guardedness.
      negative: 0.8,
      # During conflict, the trait manifests as a strong drive to mediate and resolve discord.
      conflict: 0.7
    },
    group_dynamics: %{
      # Supportive group environments boost cooperative behaviors, encouraging shared decision-making.
      supportive: 1.3,
      # Competitive settings may reduce cooperation, promoting self-interest over group goals.
      competitive: 0.9,
      # Hierarchical structures can dampen cooperative tendencies if perceived as authoritarian.
      hierarchical: 0.85,
      # Egalitarian setups amplify cooperation, fostering equality and mutual respect.
      egalitarian: 1.4
    },
    task_nature: %{
      # Tasks requiring collaboration naturally enhance cooperative engagement.
      collaborative: 1.5,
      # Individual tasks may slightly reduce cooperative focus as self-reliance takes precedence.
      individual: 0.9,
      # Ambiguity in tasks can either foster creativity in cooperation or lead to confusion.
      ambiguous: 1.1,
      # Routine tasks maintain a neutral impact on cooperation.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :cooperative,
    # Reflects a robust baseline intensity of cooperative behavior.
    base_strength: 70,
    description: """
    The Cooperative trait embodies a strong propensity for teamwork and mutual support. Individuals with this trait tend to prioritize group harmony, shared objectives, and empathetic communication. It influences behaviors such as conflict resolution, active listening, and collective problem-solving, promoting a positive group atmosphere.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Social.Individualistic,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Communicative.Directness,
      PrismaticTraits.Social.Competitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_effectiveness,
      :conflict_resolution,
      :group_harmony,
      :shared_goal_alignment,
      :empathetic_communication,
      :collaborative_problem_solving
    ],
    prompt_instructions: """
    Express the Cooperative trait by emphasizing empathy and joint effort.

    Specifically:
    - Employ a warm and inclusive tone
    - Use language that fosters unity and shared purpose
    - Frame perspectives in terms of collaboration and mutual gain
    - Express emotions that reflect understanding and compassion
    - Approach interactions with an intent to connect and find common ground
    """,
    state: [
      teamwork_effectiveness: 0.75,
      conflict_resolution: 0.7,
      group_harmony: 0.8,
      shared_goal_alignment: 0.85,
      empathetic_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaborations reinforce the cooperative trait, boosting related state aspects.
    %__MODULE__{
      state
      | teamwork_effectiveness: min(1.0, state.teamwork_effectiveness + 0.1),
        group_harmony: min(1.0, state.group_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts successfully enhances the trait, increasing conflict resolution and harmony.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        group_harmony: min(1.0, state.group_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_scenario}) do
    # Competitive scenarios might challenge cooperation, slightly decreasing certain aspects.
    %__MODULE__{
      state
      | teamwork_effectiveness: max(0.2, state.teamwork_effectiveness - 0.1),
        shared_goal_alignment: max(0.2, state.shared_goal_alignment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :empathetic_interaction}) do
    # Empathetic interactions strengthen communication and empathy aspects of the trait.
    %__MODULE__{
      state
      | empathetic_communication: min(1.0, state.empathetic_communication + 0.1),
        shared_goal_alignment: min(1.0, state.shared_goal_alignment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    teamwork_effectiveness = Map.get(state, :teamwork_effectiveness, 0.75)
    group_harmony = Map.get(state, :group_harmony, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _shared_goal_alignment = Map.get(state, :shared_goal_alignment, 0.85)
    _empathetic_communication = Map.get(state, :empathetic_communication, 0.9)

    """
    Express the Cooperative trait by fostering a sense of unity and shared objectives.

    Specifically:
    - Highlight the importance of teamwork and collective achievements
    - Use encouraging and supportive language to promote group cohesion
    - Focus on maintaining group harmony and resolving disagreements peacefully
    - Emphasize empathy and understanding in communication
    - Approach situations with a collaborative mindset, seeking win-win outcomes
    """
  end
end
