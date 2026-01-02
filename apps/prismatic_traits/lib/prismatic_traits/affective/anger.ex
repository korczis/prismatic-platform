defmodule PrismaticTraits.Affective.Anger do
  @moduledoc """
  Anger trait implementation representing the emotional response to perceived threats or injustices.

  This trait reflects a tendency toward heightened arousal and influences assertive communication and impulsive behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can slightly elevate anger as it might include competitive elements.
      positive: 1.2,
      # Baseline where anger is neither suppressed nor heightened.
      neutral: 1.0,
      # Negative interactions can lead to a heightened state of anger due to perceived threats.
      negative: 0.8,
      # Conflict situations can significantly increase anger as they are direct triggers.
      conflict: 0.7
    },
    environmental_stress: %{
      # A calm environment can help mitigate anger.
      calm: 0.9,
      # Neither reducing nor inflating anger levels.
      moderate: 1.0,
      # A chaotic environment can exacerbate feelings of anger.
      chaotic: 1.3,
      # Oppressive conditions can sharply increase anger due to lack of control.
      oppressive: 1.4
    },
    personal_state: %{
      # Being well-rested can help manage anger more effectively.
      rested: 0.8,
      # Tiredness can lower patience, increasing the likelihood of anger.
      tired: 1.1,
      # High stress levels are directly correlated with increased anger.
      stressed: 1.3,
      # Relaxation can significantly reduce anger.
      relaxed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :anger,
    base_strength: 70,
    description: """
    Anger is an intense emotional state that arises in response to perceived provocation or threats.
    This trait influences assertive behaviors, quick decision-making, and direct communication styles.
    It often leads to a focus on perceived injustices and can result in conflict resolution or escalation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Affective.Assertiveness,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Patience,
      PrismaticTraits.Cognitive.Calmness,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :impulse_control,
      :emotional_expression,
      :stress_management,
      :assertive_communication
    ],
    prompt_instructions: """
    Express anger by focusing on the intensity of emotions and the urgency of responses.

    Specifically:
    - Use a direct and forceful tone to convey urgency
    - Choose words that emphasize immediacy and action
    - Frame situations from a perspective of personal impact and fairness
    - Allow emotional expression to be raw and unfiltered
    - Approach interactions with a focus on resolution or confrontation
    """,
    state: [
      emotional_arousal: 0.75,
      impulse_control: 0.6,
      assertiveness: 0.8,
      conflict_engagement: 0.7,
      stress_tolerance: 0.65
    ]

  @doc """


  Handles the provocation event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Anger{}


      iex> event = %{type: :provocation}


      iex> updated_state = PrismaticTraits.Affective.Anger.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Anger)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :provocation}) do
    # A provocation event directly triggers an increase in emotional arousal and conflict engagement.
    %__MODULE__{
      state
      | emotional_arousal: min(1.0, state.emotional_arousal + 0.2),
        conflict_engagement: min(1.0, state.conflict_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_influence}) do
    # A calming influence helps in reducing emotional arousal and improving impulse control.
    %__MODULE__{
      state
      | emotional_arousal: max(0.2, state.emotional_arousal - 0.2),
        impulse_control: min(1.0, state.impulse_control + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations increase emotional arousal and decrease stress tolerance.
    %__MODULE__{
      state
      | emotional_arousal: min(1.0, state.emotional_arousal + 0.15),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolution}) do
    # Successfully resolving conflict can lower emotional arousal and increase stress tolerance.
    %__MODULE__{
      state
      | emotional_arousal: max(0.2, state.emotional_arousal - 0.15),
        stress_tolerance: min(1.0, state.stress_tolerance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Anger.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Anger.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_arousal = Map.get(state, :emotional_arousal, 0.75)
    impulse_control = Map.get(state, :impulse_control, 0.6)
    _assertiveness = Map.get(state, :assertiveness, 0.8)

    """
    Channel your anger by focusing on the emotional depth and the immediacy of reactions.

    Specifically:
    - Allow your tone to reflect the heightened emotional arousal
    - Maintain a balance between expressing emotions and exercising impulse control
    - Frame your words to convey urgency while being mindful of potential consequences
    - Let your emotional expression be vivid but consider the impact on the situation
    - Engage in interactions with a clear goal of addressing the source of anger
    """
  end
end
