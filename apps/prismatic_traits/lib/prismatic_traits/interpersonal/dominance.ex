defmodule PrismaticTraits.Interpersonal.Dominance do
  @moduledoc """
  Dominance trait implementation representing a strong influence and control over social interactions.

  This trait reflects a tendency toward assertiveness, authority, and influence, and it influences leadership behaviors and decision-making processes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, dominance expresses itself as confident leadership and assertive communication.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, dominance can become overbearing or controlling.
      negative: 0.8,
      # During conflict, dominance may manifest as aggressive or confrontational behavior.
      conflict: 0.7
    },
    social_hierarchy: %{
      # With superiors, dominance can be moderated, showing respect while maintaining assertiveness.
      superior: 1.3,
      # Baseline
      peer: 1.0,
      # With subordinates, dominance often increases, emphasizing authority and leadership.
      subordinate: 1.4
    },
    decision_making: %{
      # In consensus decision-making, dominance is moderated to allow input from others.
      consensus: 0.9,
      # In autocratic settings, dominance is heightened, focusing on control and direction.
      autocratic: 1.5,
      # In democratic scenarios, dominance balances with participatory engagement.
      democratic: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :dominance,
    base_strength: 70,
    description: """
    The Dominance trait embodies a strong presence and assertiveness in social contexts. Individuals with a high dominance trait are often seen leading groups, making decisions swiftly, and influencing others' actions and opinions.

    This trait influences behaviors such as direct communication, authoritative decision-making, and a preference for taking charge in group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Interpersonal.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.HesitantThinking,
      PrismaticTraits.Emotional.Vulnerability,
      PrismaticTraits.Interpersonal.Submissiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_ability,
      :decision_making_speed,
      :persuasiveness,
      :assertive_communication,
      :conflict_resolution_style
    ],
    prompt_instructions: """
    Express dominance with confidence and authority in your interactions.

    Specifically:
    - Maintain a commanding tone and assertive style
    - Use decisive and impactful language
    - Frame statements with clarity and authority
    - Express emotions with confidence and control
    - Approach interactions with a focus on leadership and influence
    """,
    state: [
      assertive_communication: 0.85,
      leadership_ability: 0.9,
      decision_making_speed: 0.8,
      persuasive_power: 0.75,
      conflict_resolution_style: 0.7
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Dominance{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Interpersonal.Dominance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Dominance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster confidence in assertive communication and leadership.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        leadership_ability: min(1.0, state.leadership_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # In conflict scenarios, dominance may become confrontational, affecting resolution styles.
    %__MODULE__{
      state
      | conflict_resolution_style: max(0.5, state.conflict_resolution_style - 0.15),
        persuasive_power: max(0.5, state.persuasive_power - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_leadership}) do
    # Taking a leadership role enhances decision-making speed and leadership ability.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.15),
        leadership_ability: min(1.0, state.leadership_ability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Dominance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Dominance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    assertive_communication = Map.get(state, :assertive_communication, 0.8)
    _leadership_ability = Map.get(state, :leadership_ability, 0.7)
    _decision_making_speed = Map.get(state, :decision_making_speed, 0.7)

    """
    Express dominance by maintaining control and authority in interactions.

    Specifically:
    - Use a commanding and assertive tone
    - Choose language that is direct and impactful
    - Present ideas with clarity and authority
    - Show confidence in emotional expression
    - Lead interactions with a focus on influence and control
    """
  end
end
