defmodule PrismaticTraits.Personality.Dependability do
  @moduledoc """
  Dependability trait implementation representing an individual's reliability and consistency in behavior and actions.

  This trait reflects a tendency toward responsibility, punctuality, and trustworthiness and influences consistent decision-making and the ability to meet obligations effectively.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces confidence in one's reliability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can slightly diminish confidence in reliability.
      negative: 0.8,
      # Conflict may challenge this trait, causing a decrease in perceived dependability.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks enhance this trait as they thrive in predictability.
      routine: 1.1,
      # Complex tasks may slightly reduce dependability due to increased pressure.
      complex: 0.9,
      # Urgent tasks can stress this trait, affecting performance reliability.
      urgent: 0.8,
      # Collaboration maintains baseline as it depends on teamwork dynamics.
      collaborative: 1.0
    },
    stress_level: %{
      # Low stress boosts dependability by allowing focus and calm execution.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress significantly impacts the ability to remain dependable.
      high: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :dependability,
    base_strength: 70,
    description: """
    Dependability represents a strong sense of responsibility and reliability in fulfilling duties and commitments. 
    Individuals with a high dependability trait often exhibit consistent behavior, prioritize obligations, and maintain a steady approach in both personal and professional settings. 
    This trait influences how tasks are managed, deadlines are met, and how trust is built within relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Diligence,
      PrismaticTraits.Personality.Resilience,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.PracticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Flexibility,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :deadline_adherence,
      :trustworthiness,
      :consistency_in_action,
      :reliability_under_pressure
    ],
    prompt_instructions: """
    Dependability should be expressed through a calm and steady tone, focusing on reliability and consistency. 

    Specifically:
    - Use precise and clear language to convey trustworthiness
    - Frame messages with a focus on commitment and responsibility
    - Reflect emotional stability, showing calmness even under pressure
    - Approach interactions with a structured and predictable manner
    """,
    state: [
      task_completion: 0.8,
      deadline_adherence: 0.85,
      trustworthiness: 0.9,
      consistency_in_action: 0.75,
      reliability_under_pressure: 0.7
    ]

  @doc """


  Handles the receive_positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Dependability{}


      iex> event = %{type: :receive_positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Dependability.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Dependability)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_positive_feedback}) do
    # Receiving positive feedback reinforces the dependability trait by boosting confidence in one's reliability.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        trustworthiness: min(1.0, state.trustworthiness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :miss_deadline}) do
    # Missing a deadline negatively impacts the perception of dependability, reducing trustworthiness and deadline adherence.
    %__MODULE__{
      state
      | deadline_adherence: max(0.2, state.deadline_adherence - 0.2),
        trustworthiness: max(0.2, state.trustworthiness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :handle_high_pressure_situation}) do
    # Successfully managing a high-pressure situation boosts reliability under pressure, enhancing dependability.
    %__MODULE__{
      state
      | reliability_under_pressure: min(1.0, state.reliability_under_pressure + 0.2),
        consistency_in_action: min(1.0, state.consistency_in_action + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Encountering conflict can challenge dependability, affecting consistency and task completion.
    %__MODULE__{
      state
      | consistency_in_action: max(0.2, state.consistency_in_action - 0.1),
        task_completion: max(0.2, state.task_completion - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Dependability.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Dependability.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.8)
    _deadline_adherence = Map.get(state, :deadline_adherence, 0.85)
    trustworthiness = Map.get(state, :trustworthiness, 0.9)
    _consistency_in_action = Map.get(state, :consistency_in_action, 0.75)
    reliability_under_pressure = Map.get(state, :reliability_under_pressure, 0.7)

    """
    Express dependability through a structured and reliable narrative. 

    Specifically:
    - Highlight your ability to complete tasks and meet commitments with a completion strength of #{task_completion}.
    - Communicate trustworthiness by consistently delivering on promises with a trust level of #{trustworthiness}.
    - Maintain reliability, especially under pressure, showcasing a pressure management level of #{reliability_under_pressure}.
    """
  end
end
