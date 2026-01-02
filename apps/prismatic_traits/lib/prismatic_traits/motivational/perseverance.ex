defmodule PrismaticTraits.Motivational.Perseverance do
  @moduledoc """
  Perseverance trait implementation representing the unwavering determination to overcome obstacles and persist in the face of adversity.

  This trait reflects a tendency toward resilience, tenacity, and a proactive approach to challenges. It influences behaviors such as maintaining focus during difficult tasks and a strong commitment to long-term goals despite setbacks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Encouragement and support bolster perseverance, enhancing determination.
      positive: 1.3,
      # Baseline, where usual perseverance levels are maintained.
      neutral: 1.0,
      # Criticism can dampen determination but not eliminate it.
      negative: 0.9,
      # During conflict, perseverance may be challenged but not lost.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks reinforce perseverance through quick successes.
      simple: 1.1,
      # Baseline, where perseverance is neither bolstered nor hindered.
      moderate: 1.0,
      # Complex tasks test perseverance, requiring increased effort.
      complex: 0.8,
      # Overwhelming tasks severely challenge perseverance, risking discouragement.
      overwhelming: 0.6
    },
    emotional_state: %{
      # Optimism fuels perseverance, encouraging sustained effort.
      optimistic: 1.4,
      # Baseline, where perseverance remains stable.
      neutral: 1.0,
      # Anxiety can hinder perseverance, making focus difficult.
      anxious: 0.8,
      # Discouragement heavily impacts perseverance, risking withdrawal.
      discouraged: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :perseverance,
    base_strength: 70,
    description: """
    Perseverance embodies the relentless drive to achieve goals despite challenges and setbacks. 
    It influences a person's ability to maintain focus, demonstrate resilience, and exhibit a proactive approach to overcoming obstacles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Behavioral.Consistency
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Doubt,
      PrismaticTraits.Motivational.Procrastination,
      PrismaticTraits.Behavioral.Capriciousness,
      PrismaticTraits.Cognitive.Distraction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :stress_management,
      :focus_under_pressure,
      :commitment_to_tasks,
      :problem_solving,
      :endurance
    ],
    prompt_instructions: """
    Exhibit perseverance by highlighting determination and resilience.

    Specifically:
    - Use assertive and confident language
    - Choose words that denote strength and resolve
    - Maintain a perspective of growth and learning from challenges
    - Express emotions with controlled passion and dedication
    - Approach interactions with a focus on solutions and forward momentum
    """,
    state: [
      focus_under_pressure: 0.8,
      commitment_to_tasks: 0.85,
      stress_management: 0.75,
      problem_solving: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Perseverance{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.Perseverance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Perseverance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances perseverance by reinforcing commitment and boosting morale.
    %__MODULE__{
      state
      | commitment_to_tasks: min(1.0, state.commitment_to_tasks + 0.1),
        stress_management: min(1.0, state.stress_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles challenge perseverance, potentially increasing stress but also testing resilience.
    %__MODULE__{
      state
      | focus_under_pressure: max(0.5, state.focus_under_pressure - 0.1),
        stress_management: max(0.5, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals boosts perseverance by proving capability and increasing resilience for future tasks.
    %__MODULE__{
      state
      | commitment_to_tasks: min(1.0, state.commitment_to_tasks + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_stress}) do
    # Prolonged stress can diminish perseverance, making it harder to maintain focus and commitment.
    %__MODULE__{
      state
      | focus_under_pressure: max(0.3, state.focus_under_pressure - 0.15),
        stress_management: max(0.4, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Perseverance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Perseverance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    focus_under_pressure = Map.get(state, :focus_under_pressure, 0.7)
    commitment_to_tasks = Map.get(state, :commitment_to_tasks, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.6)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Demonstrate perseverance by channeling determination and a relentless pursuit of objectives.

    Specifically:
    - Maintain a clear and unwavering focus, especially when pressure is high
    - Use language that emphasizes commitment and dedication to tasks
    - Frame challenges as opportunities for growth and learning
    - Exhibit controlled emotional responses that inspire confidence in others
    - Prioritize solution-oriented interactions and maintain a forward-looking perspective
    """
  end
end
