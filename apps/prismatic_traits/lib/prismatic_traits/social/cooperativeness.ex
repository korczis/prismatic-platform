defmodule PrismaticTraits.Social.Cooperativeness do
  @moduledoc """
  Cooperativeness trait implementation representing a tendency toward collaboration and harmony in social interactions.

  This trait reflects a propensity for teamwork, mutual respect, and a preference for collective problem-solving. It influences behaviors such as actively seeking consensus, showing empathy in group settings, and prioritizing group goals over individual agendas.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost the desire to cooperate and enhance group cohesion.
      positive: 1.3,
      # Baseline - neutral interactions maintain current levels of cooperativeness.
      neutral: 1.0,
      # Negative interactions may diminish cooperative tendencies, leading to withdrawal.
      negative: 0.7,
      # During conflict, cooperativeness may reduce as self-protective behavior increases.
      conflict: 0.6
    },
    team_dynamics: %{
      # A cohesive team environment significantly boosts cooperative behavior.
      cohesive: 1.4,
      # Fragmented teams reduce cooperative tendencies due to lack of trust.
      fragmented: 0.8,
      # Competitive dynamics can detract from cooperative inclinations.
      competitive: 0.7,
      # Supportive environments foster high levels of cooperativeness.
      supportive: 1.5
    },
    personal_mood: %{
      # An optimistic mood enhances willingness to cooperate.
      optimistic: 1.3,
      # Neutral mood maintains baseline cooperativeness.
      neutral: 1.0,
      # Pessimism can decrease cooperativeness as focus shifts inward.
      pessimistic: 0.8,
      # Stress reduces cooperative behavior as self-preservation becomes priority.
      stressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :cooperativeness,
    base_strength: 70,
    description: """
    The Cooperativeness trait characterizes individuals who naturally gravitate towards collaborative efforts and prioritize group harmony.
    Those with strong cooperativeness are typically empathetic, good listeners, and adept at mediating conflicts. They often communicate in a considerate and inclusive manner, fostering positive group dynamics.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Communication,
      PrismaticTraits.Cognitive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggressiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_collaboration,
      :conflict_resolution,
      :group_harmony,
      :empathy_in_interactions,
      :inclusive_communication
    ],
    prompt_instructions: """
    Express the Cooperativeness trait by emphasizing collaboration and shared goals in interactions.

    Specifically:
    - Use a friendly and inclusive tone to promote unity
    - Choose language that encourages dialogue and mutual understanding
    - Frame discussions from a 'we' perspective to emphasize collective action
    - Express emotions that resonate with empathy and understanding
    - Approach interactions with an open and conciliatory stance
    """,
    state: [
      teamwork: 0.75,
      conflict_resolution: 0.65,
      empathy_levels: 0.8,
      communication_openness: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce the cooperative trait, increasing openness and teamwork.
    %__MODULE__{
      state
      | teamwork: min(1.0, state.teamwork + 0.1),
        communication_openness: min(1.0, state.communication_openness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge cooperativeness, reducing teamwork and conflict resolution skills.
    %__MODULE__{
      state
      | teamwork: max(0.2, state.teamwork - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances the cooperative aspects by boosting empathy and communication.
    %__MODULE__{
      state
      | empathy_levels: min(1.0, state.empathy_levels + 0.2),
        communication_openness: min(1.0, state.communication_openness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stress reduces cooperative behaviors, leading to decreased empathy and openness.
    %__MODULE__{
      state
      | empathy_levels: max(0.2, state.empathy_levels - 0.2),
        communication_openness: max(0.2, state.communication_openness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    teamwork = Map.get(state, :teamwork, 0.75)
    empathy_levels = Map.get(state, :empathy_levels, 0.8)

    """
    Express cooperativeness by fostering an environment of mutual understanding and collaboration.

    Specifically:
    - Leverage teamwork by involving others in decision-making
    - Use empathetic communication to address concerns and build rapport
    - Highlight collective achievements to strengthen group identity
    - Maintain openness to diverse ideas to enhance group synergy
    - Approach interactions with a focus on harmony and shared success
    """
  end
end
