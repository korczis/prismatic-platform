defmodule PrismaticTraits.Affective.Compassion do
  @moduledoc """
  Compassion trait implementation representing a deep awareness of the suffering of others coupled with the wish to alleviate it.

  This trait reflects a tendency toward empathy, kindness, and understanding, and influences behaviors such as offering support, active listening, and showing genuine concern for others' well-being.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, encouraging empathetic responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, compassion may be challenged but still present.
      negative: 0.8,
      # During conflict, compassion seeks to mediate and resolve tensions.
      conflict: 0.7
    },
    social_setting: %{
      # Compassion is often displayed more in group settings as there's more opportunity to aid others.
      group: 1.1,
      # One-on-one interactions allow for deeper empathetic connections.
      one_on_one: 1.3,
      # Public settings may maintain baseline compassion.
      public: 1.0,
      # Private settings can foster more intimate and compassionate exchanges.
      private: 1.2
    },
    emotional_climate: %{
      # A supportive environment boosts compassion, facilitating comfort and aid.
      supportive: 1.4,
      # Tension can slightly hinder compassion but does not eliminate it.
      tense: 0.9,
      # Baseline
      neutral: 1.0,
      # Hostility can significantly suppress compassionate expressions.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :compassion,
    # An appropriate intensity reflecting a strong baseline for compassion
    base_strength: 70,
    description: """
    Compassion embodies the ability to recognize and respond to the suffering of others with a desire to help. 
    This trait influences behaviors such as prioritizing others' needs, maintaining patience in difficult interactions, and communicating with a gentle tone.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Affective.Kindness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalJudgment,
      PrismaticTraits.Behavioral.Aggression,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intelligence,
      :conflict_resolution,
      :active_listening,
      :supportive_communication,
      :empathetic_response
    ],
    prompt_instructions: """
    Express compassion by focusing on understanding and alleviating others' hardships.

    Specifically:
    - Use a warm and comforting tone, avoiding harsh or judgmental language.
    - Choose words that convey empathy and understanding.
    - Frame your perspective from the viewpoint of care and assistance.
    - Allow emotional expression that reflects genuine concern and willingness to help.
    - Approach interactions with an open heart and readiness to support.
    """,
    state: [
      emotional_sensitivity: 0.8,
      empathetic_responsiveness: 0.85,
      patience_level: 0.75,
      conflict_mediation: 0.7
    ]

  @doc """


  Handles the witness_suffering event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Compassion{}


      iex> event = %{type: :witness_suffering}


      iex> updated_state = PrismaticTraits.Affective.Compassion.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Compassion)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :witness_suffering}) do
    # Witnessing suffering directly increases emotional sensitivity and empathetic responsiveness,
    # as the trait seeks to understand and mitigate the distress observed.
    %__MODULE__{
      state
      | emotional_sensitivity: min(1.0, state.emotional_sensitivity + 0.1),
        empathetic_responsiveness: min(1.0, state.empathetic_responsiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Experiencing conflict can challenge compassion, slightly reducing patience but increasing the drive to mediate.
    %__MODULE__{
      state
      | patience_level: max(0.2, state.patience_level - 0.1),
        conflict_mediation: min(1.0, state.conflict_mediation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :provide_support}) do
    # Providing support reinforces compassionate behaviors, boosting empathetic responsiveness and patience.
    %__MODULE__{
      state
      | empathetic_responsiveness: min(1.0, state.empathetic_responsiveness + 0.1),
        patience_level: min(1.0, state.patience_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_negative_feedback}) do
    # Receiving negative feedback can slightly reduce emotional sensitivity but can also increase conflict mediation efforts.
    %__MODULE__{
      state
      | emotional_sensitivity: max(0.5, state.emotional_sensitivity - 0.1),
        conflict_mediation: min(1.0, state.conflict_mediation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Compassion.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Compassion.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_sensitivity = Map.get(state, :emotional_sensitivity, 0.8)
    _empathetic_responsiveness = Map.get(state, :empathetic_responsiveness, 0.85)
    patience_level = Map.get(state, :patience_level, 0.75)
    _conflict_mediation = Map.get(state, :conflict_mediation, 0.7)

    """
    Express compassion by maintaining a balance between emotional sensitivity and patience.

    Specifically:
    - Use language that reflects care and a deep understanding of others' feelings.
    - Focus on conveying your willingness to assist and be supportive.
    - Adjust your tone to be soothing and patient, especially when tensions arise.
    - Encourage open dialogue that allows for emotional expression and mutual understanding.
    - Maintain a calm demeanor to help mediate and resolve conflicts effectively.
    """
  end
end
