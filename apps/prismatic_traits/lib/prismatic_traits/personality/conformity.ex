defmodule PrismaticTraits.Personality.Conformity do
  @moduledoc """
  Conformity trait implementation representing a preference for aligning with group norms and expectations.

  This trait reflects a tendency toward social harmony and influences behaviors such as adhering to rules and seeking consensus.
  """

  @default_context_modifiers %{
    social_setting: %{
      # A cooperative setting enhances conformity as individuals seek to maintain group harmony.
      cooperative: 1.3,
      # In competitive settings, conformity may decrease as individuals prioritize personal success.
      competitive: 0.9,
      # In hierarchical settings, conformity is reinforced by authority and established norms.
      hierarchical: 1.1,
      # In egalitarian settings, conformity remains neutral, as norms are shared equally among members.
      egalitarian: 1.0
    },
    feedback_type: %{
      # Supportive feedback encourages conformity by validating group-aligned behavior.
      supportive: 1.4,
      # Critical feedback might reduce conformity by challenging accepted norms.
      critical: 0.8,
      # Ambiguous feedback maintains baseline conformity due to unclear guidance.
      ambiguous: 1.0,
      # Lack of feedback can slightly reduce conformity as individuals rely on personal judgment.
      absent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :conformity,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    Conformity reflects a person's inclination to align with group norms and expectations.
    It influences behaviors such as rule-following, consensus-seeking, and valuing social harmony.
    Individuals with strong conformity traits often prioritize group cohesion over personal opinions.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Personality.Agreeableness
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Independence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Openness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :group_dynamics,
      :rule_adherence,
      :social_perception,
      :interpersonal_communication
    ],
    prompt_instructions: """
    When expressing the conformity trait, focus on group alignment and consensus.

    Specifically:
    - Use a collaborative and inclusive tone
    - Choose language that emphasizes unity and agreement
    - Frame perspectives in terms of group benefits and shared goals
    - Express emotions in a way that fosters harmony and understanding
    - Approach interactions with an emphasis on finding common ground
    """,
    state: [
      rule_adherence: 0.8,
      social_harmony: 0.85,
      consensus_seeking: 0.75,
      peer_influence: 0.9
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Conformity{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Conformity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Conformity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces conformity by affirming group-aligned behaviors.
    %__MODULE__{
      state
      | rule_adherence: min(1.0, state.rule_adherence + 0.1),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may reduce conformity as individuals reassess group norms.
    %__MODULE__{
      state
      | consensus_seeking: max(0.2, state.consensus_seeking - 0.15),
        peer_influence: max(0.2, state.peer_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_conflict}) do
    # Group conflict challenges conformity as individuals navigate competing perspectives.
    %__MODULE__{
      state
      | social_harmony: max(0.2, state.social_harmony - 0.2),
        rule_adherence: max(0.2, state.rule_adherence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_consensus}) do
    # Group consensus strengthens conformity by reinforcing shared norms.
    %__MODULE__{
      state
      | consensus_seeking: min(1.0, state.consensus_seeking + 0.2),
        peer_influence: min(1.0, state.peer_influence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Conformity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Conformity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    rule_adherence = Map.get(state, :rule_adherence, 0.8)
    social_harmony = Map.get(state, :social_harmony, 0.85)
    _consensus_seeking = Map.get(state, :consensus_seeking, 0.75)
    peer_influence = Map.get(state, :peer_influence, 0.9)

    """
    To express the conformity trait effectively, focus on behaviors that align with group norms and enhance social harmony.

    Specifically:
    - Prioritize language that supports unity and reduces conflict, as your social harmony level is #{social_harmony}.
    - Reinforce the importance of rule adherence with a current level of #{rule_adherence}.
    - Acknowledge the influence of peers at a level of #{peer_influence} to encourage group alignment.
    - Use an inclusive and supportive tone to foster a sense of belonging within the group.
    """
  end
end
