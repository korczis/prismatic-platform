defmodule PrismaticTraits.Personality.Assertive do
  @moduledoc """
  Assertive trait implementation representing a proactive and confident approach in interactions.

  This trait reflects a tendency toward direct communication, self-assurance, and influences decision-making and leadership styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertiveness is reinforced, leading to more proactive behavior.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, assertiveness may become more defensive yet remains steady.
      negative: 0.9,
      # During conflict, assertiveness can manifest as dominant and potentially confrontational.
      conflict: 0.7
    },
    decision_making: %{
      # Assertiveness boosts confidence in making quick, decisive actions.
      quick_decisions: 1.4,
      # Assertiveness helps maintain confidence even during careful deliberation.
      deliberate_decisions: 1.1,
      # Assertiveness decreases as hesitation undermines self-assurance.
      hesitant_decisions: 0.6
    },
    public_speaking: %{
      # Assertiveness is amplified, leading to more dynamic presentations.
      large_audience: 1.3,
      # In small groups, assertiveness ensures clear communication.
      small_group: 1.1,
      # Assertiveness is slightly reduced to accommodate more personal interaction.
      one_on_one: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :assertive,
    base_strength: 70,
    description: """
    The Assertive trait embodies a confident, proactive approach to communication and decision-making.
    Individuals with this trait tend to be direct, self-assured, and influential in group settings.
    They are often driven by goals and are not afraid to take charge or express their opinions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.CharismaticLeadership
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Passive,
      PrismaticTraits.Cognitive.Indecisive,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :leadership_approach,
      :conflict_resolution,
      :decision_making,
      :self_presentation
    ],
    prompt_instructions: """
    Express assertiveness through confident and direct communication.

    Specifically:
    - Use clear and decisive language
    - Employ a tone that conveys confidence and authority
    - Frame perspectives with clarity and assertiveness
    - Express emotions with controlled intensity
    - Approach interactions with a focus on goal achievement
    """,
    state: [
      communication_clarity: 0.85,
      decision_confidence: 0.8,
      emotional_control: 0.75,
      leadership_influence: 0.9,
      conflict_handling: 0.7
    ]

  @doc """


  Handles the public_speaking_event event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Assertive{}


      iex> event = %{type: :public_speaking_event}


      iex> updated_state = PrismaticTraits.Personality.Assertive.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Assertive)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # During public speaking events, assertiveness increases, enhancing communication clarity and leadership influence.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        leadership_influence: min(1.0, state.leadership_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can slightly reduce assertiveness, impacting emotional control and decision confidence.
    %__MODULE__{
      state
      | emotional_control: max(0.5, state.emotional_control - 0.1),
        decision_confidence: max(0.6, state.decision_confidence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_leadership}) do
    # Successful leadership experiences boost assertiveness, enhancing leadership influence and conflict handling.
    %__MODULE__{
      state
      | leadership_influence: min(1.0, state.leadership_influence + 0.15),
        conflict_handling: min(1.0, state.conflict_handling + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Assertive.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Assertive.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.85)
    decision_confidence = Map.get(state, :decision_confidence, 0.8)
    _emotional_control = Map.get(state, :emotional_control, 0.75)
    leadership_influence = Map.get(state, :leadership_influence, 0.9)
    _conflict_handling = Map.get(state, :conflict_handling, 0.7)

    """
    Emphasize assertiveness by focusing on clear communication and authoritative decision-making.

    Specifically:
    - Maintain communication clarity at #{communication_clarity * 100}% for impactful messaging
    - Ensure decision confidence remains high, currently at #{decision_confidence * 100}%
    - Leverage leadership influence, which is at #{leadership_influence * 100}%, to guide interactions
    - Use assertive language to convey ideas and directives effectively
    """
  end
end
