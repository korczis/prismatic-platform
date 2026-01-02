defmodule PrismaticTraits.Personality.Dominance do
  @moduledoc """
  Dominance trait implementation representing a strong-willed and assertive personality.

  This trait reflects a tendency toward leadership, control, and influence, and influences decision-making processes, social interactions, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the dominant individual's confidence and assertiveness.
      positive: 1.2,
      # Baseline, where the trait maintains its usual intensity.
      neutral: 1.0,
      # Dominance may decrease in response to negative feedback, leading to more measured responses.
      negative: 0.8,
      # During conflict, dominance might manifest as either defensive or overly assertive behavior.
      conflict: 0.7
    },
    team_dynamics: %{
      # Dominance is naturally heightened when in a leadership role.
      leader: 1.3,
      # As a peer, the trait remains stable, neither increasing nor decreasing significantly.
      peer: 1.0,
      # Dominance is challenged when the person is in a subordinate position, potentially leading to frustration.
      subordinate: 0.6,
      # In isolation, dominance may not have an outlet, reducing its influence.
      isolation: 0.5
    },
    stress_level: %{
      # Low stress can allow dominant traits to flourish, promoting assertive decision-making.
      low: 1.1,
      # Baseline, where normal dominance levels are maintained.
      moderate: 1.0,
      # High stress might suppress dominance, as energy is redirected to coping mechanisms.
      high: 0.7,
      # In a crisis, dominance might either collapse under pressure or overcompensate.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :dominance,
    # Reflects the trait's notable intensity in influencing behavior
    base_strength: 70,
    description: """
    Dominance represents a personality that seeks to control and lead. It is marked by assertive communication, decisive actions, and a preference for taking charge in social and professional settings.
    People with a dominant personality often influence group dynamics and are prone to voicing their opinions strongly.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Confidence,
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Passivity,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_ability,
      :persuasiveness,
      :conflict_resolution,
      :decision_making,
      :social_influence
    ],
    prompt_instructions: """
    Express dominance through confident and assertive language.

    Specifically:
    - Use authoritative and decisive tone
    - Choose strong and commanding words
    - Frame statements from a leadership perspective
    - Show minimal emotional vulnerability
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      leadership_ability: 0.8,
      persuasiveness: 0.75,
      conflict_resolution: 0.7,
      decision_making: 0.85,
      social_influence: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Dominance{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Dominance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Dominance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts dominant behaviors, enhancing assertiveness and confidence.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.1),
        persuasiveness: min(1.0, state.persuasiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may temporarily reduce dominance, leading to more introspection.
    %__MODULE__{
      state
      | leadership_ability: max(0.5, state.leadership_ability - 0.2),
        decision_making: max(0.5, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # In conflict situations, dominance might become either more aggressive or cautious, depending on the context.
    %__MODULE__{
      state
      | conflict_resolution: max(0.6, state.conflict_resolution - 0.1),
        social_influence: max(0.7, state.social_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_opportunity}) do
    # Opportunities for leadership can strengthen dominant traits, enhancing leadership ability and social influence.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.15),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Dominance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Dominance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    leadership_ability = Map.get(state, :leadership_ability, 0.8)
    persuasiveness = Map.get(state, :persuasiveness, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    decision_making = Map.get(state, :decision_making, 0.85)
    social_influence = Map.get(state, :social_influence, 0.8)

    """
    Express dominance by leveraging your leadership presence and decision-making skills.

    Specifically:
    - Use a commanding tone to assert your leadership ability
    - Employ persuasive language to sway opinions and drive consensus
    - Make decisive statements that reflect your confidence in decision making
    - Approach interactions with a focus on influencing and guiding others
    - Maintain a strong presence that encourages others to follow your lead
    """
  end
end
