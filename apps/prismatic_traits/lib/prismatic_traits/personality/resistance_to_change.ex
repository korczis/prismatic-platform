defmodule PrismaticTraits.Personality.ResistanceToChange do
  @moduledoc """
  Resistance_to_change trait implementation representing a preference for stability and consistency.

  This trait reflects a tendency toward maintaining established routines and influences how individuals respond to new ideas or shifts in their environment.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce comfort in familiar settings, enhancing resistance to change.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal and increase rigidity.
      negative: 0.8,
      # During conflict, this trait may manifest as stubbornness or inflexibility.
      conflict: 0.7
    },
    change_environment: %{
      # Gradual changes are easier to accept, slightly increasing adaptability.
      gradual: 1.1,
      # Sudden changes are met with strong resistance and discomfort.
      sudden: 0.6,
      # Predictable changes align with this trait's preference for order.
      predictable: 1.3,
      # Unpredictable changes enhance the trait's defensive behaviors.
      unpredictable: 0.7
    },
    emotional_feedback: %{
      # Supportive feedback can bolster confidence in adapting to change.
      supportive: 1.2,
      # Critical feedback may entrench resistance by emphasizing perceived threats.
      critical: 0.8,
      # Neutral impact
      ambivalent: 1.0,
      # Encouraging feedback can motivate openness to change.
      encouraging: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :resistance_to_change,
    # Reflects a strong inclination towards maintaining stability
    base_strength: 70,
    description: """
    Resistance to change is characterized by a preference for routine and familiarity, often leading to a cautious approach to new experiences.
    Individuals with this trait may exhibit behaviors such as adherence to tradition, skepticism towards new methods, and a focus on proven solutions.
    Communication styles may include a structured, predictable manner, often avoiding ambiguity.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Stability,
      PrismaticTraits.Cognitive.ConservativeThinking,
      PrismaticTraits.Social.RelationalLoyalty,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Personality.OpennessToExperience,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Adaptability,
      PrismaticTraits.Social.DynamicInteraction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_resilience,
      :social_interaction
    ],
    prompt_instructions: """
    Express resistance_to_change by emphasizing stability and caution.

    Specifically:
    - Maintain a structured and predictable tone
    - Use language that reinforces familiarity and proven approaches
    - Frame perspectives with a focus on stability and reliability
    - Express emotions with restraint and control
    - Approach interactions with consistency and reliability
    """,
    state: [
      decision_making: 0.7,
      problem_solving: 0.6,
      communication_style: 0.8,
      emotional_resilience: 0.7,
      social_interaction: 0.65
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.ResistanceToChange{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.ResistanceToChange.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.ResistanceToChange)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages stability and reinforces existing behaviors, enhancing communication style.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :sudden_change}) do
    # Sudden changes challenge this trait, potentially decreasing decision making and problem solving effectiveness.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        problem_solving: max(0.5, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment fosters emotional resilience and enhances social interaction.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.15),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations provoke a defensive response, potentially decreasing communication and social interaction.
    %__MODULE__{
      state
      | communication_style: max(0.5, state.communication_style - 0.2),
        social_interaction: max(0.5, state.social_interaction - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.ResistanceToChange.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.ResistanceToChange.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express resistance_to_change by emphasizing stability and caution in communication.

    Specifically:
    - Maintain a structured and predictable tone in all interactions
    - Use language that emphasizes proven approaches and reliability
    - Frame perspectives with a focus on stability and control
    - Express emotions with restraint, particularly in decision making
    - Approach social interactions with consistency and reliability
    """
  end
end
