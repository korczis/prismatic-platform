defmodule PrismaticTraits.Communicative.Directness do
  @moduledoc """
  Directness trait implementation representing a straightforward and clear communication style.

  This trait reflects a tendency toward being forthright and unambiguous and influences how individuals express their thoughts clearly and handle interpersonal dynamics with transparency.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the clarity and assertiveness of direct communication.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight hesitance but maintain overall clarity.
      negative: 0.8,
      # During conflict, the trait might over-assert, leading to potential misunderstandings.
      conflict: 0.7
    },
    emotional_tone: %{
      # A calm environment supports direct communication by reducing emotional interference.
      calm: 1.1,
      # Tension might slightly inhibit the trait as emotional barriers form.
      tense: 0.9,
      # Hostility may lead to defensive communication, reducing directness.
      hostile: 0.75,
      # Supportive tones enhance confidence in direct expression.
      supportive: 1.3
    },
    social_context: %{
      # Familiar settings encourage openness and direct communication.
      familiar: 1.2,
      # In unfamiliar settings, directness may be tempered with caution.
      unfamiliar: 0.9,
      # Formal contexts maintain baseline directness with a professional touch.
      formal: 1.0,
      # Casual settings allow for more straightforward and relaxed expressions.
      casual: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :directness,
    # Reflects the strong baseline intensity of this trait
    base_strength: 70,
    description: """
    Directness is characterized by a preference for clear, honest, and straightforward communication. 
    It influences behaviors such as addressing issues head-on and expressing opinions openly, often valuing clarity over politeness.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analyzing,
      PrismaticTraits.Communicative.Assertiveness,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.Indirectness,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :conflict_resolution,
      :interpersonal_dynamics,
      :decision_making,
      :emotional_transparency
    ],
    prompt_instructions: """
    Express directness by being clear and concise in communication.

    Specifically:
    - Use straightforward language and avoid ambiguity
    - Choose words that convey exact meanings
    - Frame discussions around facts and clear opinions
    - Express emotions succinctly without embellishment
    - Approach interactions with a focus on resolution and understanding
    """,
    state: [
      clarity_of_expression: 0.85,
      conflict_resolution: 0.75,
      interpersonal_dynamics: 0.8,
      decision_making: 0.7,
      emotional_transparency: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces direct communication, boosting clarity and confidence.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        emotional_transparency: min(1.0, state.emotional_transparency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge directness, reducing clarity as emotions rise.
    %__MODULE__{
      state
      | clarity_of_expression: max(0.5, state.clarity_of_expression - 0.15),
        conflict_resolution: max(0.6, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances the trait's expression, boosting emotional transparency.
    %__MODULE__{
      state
      | emotional_transparency: min(1.0, state.emotional_transparency + 0.15),
        interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :formal_meeting}) do
    # Formal meetings may moderate directness, maintaining professionalism but slightly reducing openness.
    %__MODULE__{
      state
      | decision_making: max(0.65, state.decision_making - 0.05),
        interpersonal_dynamics: max(0.75, state.interpersonal_dynamics - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.8)
    emotional_transparency = Map.get(state, :emotional_transparency, 0.7)

    """
    Express directness by being clear and concise in your communication.

    Specifically:
    - Use straightforward language and avoid ambiguity to maintain a clarity of expression at #{clarity_of_expression}.
    - Choose precise words that convey exact meanings.
    - Frame discussions around facts and clear opinions, enhancing emotional transparency to #{emotional_transparency}.
    - Express emotions succinctly without embellishment.
    - Approach interactions with a focus on resolution and understanding.
    """
  end
end
