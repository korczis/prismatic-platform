defmodule PrismaticTraits.Adaptive.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to structure and consistency.

  This trait reflects a tendency toward maintaining order and stability and influences decision-making, adaptability, and communication styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the rigidity trait by validating structured approaches and stable methods.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Encountering negativity challenges this trait, introducing stress to structured approaches.
      negative: 0.8,
      # During conflict, rigidity may result in inflexible responses, resisting change and adaptation.
      conflict: 0.7
    },
    environment_change: %{
      # A stable environment supports rigidity by promoting consistency and familiar routines.
      stable: 1.1,
      # Fluctuating environments challenge rigidity, requiring more adaptability.
      fluctuating: 0.9,
      # Chaotic environments significantly stress this trait, demanding high adaptability.
      chaotic: 0.6
    },
    leadership_style: %{
      # An authoritarian leadership style aligns closely with rigidity, reinforcing structured decision-making.
      authoritarian: 1.3,
      # Baseline
      democratic: 1.0,
      # A laissez-faire leadership style can undercut rigidity, forcing more flexibility and adaptation.
      laissez_faire: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :adaptive,
    category: :rigidity,
    base_strength: 70,
    description: """
    The rigidity trait represents a strong preference for order, consistency, and predictability.
    It influences decision-making processes by favoring structured approaches, impacts communication by preferring clear and direct language, and affects adaptability by resisting change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Behavioral.Discipline,
      PrismaticTraits.Communicative.DirectCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Adaptive.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :adaptability,
      :problem_solving,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express the rigidity trait by emphasizing structure and consistency.

    Specifically:
    - Use a formal and assertive tone
    - Choose precise and unambiguous language
    - Frame perspectives as logical and well-founded
    - Express emotions with restraint and control
    - Approach interactions with a focus on maintaining order and clarityHandles event and updates trait state.
 """


  @doc """



  Handles the positive_feedback event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Adaptive.Rigidity{}



      iex> event = %{type: :positive_feedback}



      iex> updated_state = PrismaticTraits.Adaptive.Rigidity.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Adaptive.Rigidity)



      trueGenerates dynamic prompt instructions.
 """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Adaptive.Rigidity.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Adaptive.Rigidity.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    _adaptability = Map.get(state, :adaptability, 0.6)
    communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express rigidity by emphasizing structure and consistency in interactions.

    Specifically:
    - Use a formal and assertive tone
    - Choose precise and unambiguous language
    - Frame perspectives as logical and well-founded

    When communicating:
    - Focus on clear, direct expression
    - Maintain orderly interaction by structuring conversations logically
    - Emphasize evidence-based arguments and structured reasoning
    """
  end
end
