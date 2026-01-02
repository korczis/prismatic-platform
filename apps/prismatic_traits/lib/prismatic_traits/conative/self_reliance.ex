defmodule PrismaticTraits.Conative.SelfReliance do
  @moduledoc """
  Self_reliance trait implementation representing a strong inclination towards independence and self-sufficiency.

  This trait reflects a tendency toward taking initiative, problem-solving independently, and influences behaviors such as decision-making without reliance on others and a preference for self-directed learning.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases self-reliance when interactions encourage independence
      positive: 1.2,
      # Baseline, no significant effect
      neutral: 1.0,
      # May decrease self-reliance due to discouragement or obstruction
      negative: 0.8,
      # Conflict situations might lead to decreased reliance due to stress or undermining
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can boost confidence in self-reliance
      simple: 1.1,
      # Baseline, moderate tasks maintain current self-reliance
      moderate: 1.0,
      # Complex tasks may challenge self-reliance due to increased difficulty
      complex: 0.9,
      # Overwhelming tasks can significantly reduce self-reliance due to stress
      overwhelming: 0.6
    },
    social_environment: %{
      # A supportive environment enhances self-reliance
      supportive: 1.3,
      # Neutral environments do not affect self-reliance
      neutral: 1.0,
      # Unsupportive environments decrease self-reliance
      unsupportive: 0.7,
      # Hostile environments severely undermine self-reliance
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :conative,
    category: :self_reliance,
    base_strength: 70,
    description: """
    The Self-Reliance trait embodies a strong preference for working independently and making decisions autonomously. 
    It influences behaviors such as self-directed problem-solving, a preference for solitude in task completion, and a tendency to resist external guidance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Affective.Resilience,
      PrismaticTraits.Behavioral.Initiative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Dependency,
      PrismaticTraits.Affective.Anxiety,
      PrismaticTraits.Behavioral.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :independent_thinking,
      :self_motivation,
      :initiative
    ],
    prompt_instructions: """
    Express the Self-Reliance trait by emphasizing independence and self-direction.

    Specifically:
    - Maintain a confident and assertive tone
    - Use language that reflects autonomy and self-assurance
    - Frame perspectives from a self-sufficient standpoint
    - Express emotions with a focus on internal validation
    - Approach interactions with a preference for autonomy and minimal reliance on external input
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      independent_thinking: 0.85,
      self_motivation: 0.9,
      initiative: 0.8
    ]

  @doc """


  Handles the encouraging_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Conative.SelfReliance{}


      iex> event = %{type: :encouraging_feedback}


      iex> updated_state = PrismaticTraits.Conative.SelfReliance.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Conative.SelfReliance)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encouraging_feedback}) do
    # Encouraging feedback boosts aspects of self-reliance by validating independent actions and decisions
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_motivation: min(1.0, state.self_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :obstacle_encounter}) do
    # Encountering obstacles can challenge self-reliance, requiring self-motivation to overcome
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        initiative: max(0.2, state.initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances the individual's trust in their abilities to act independently
    %__MODULE__{
      state
      | independent_thinking: min(1.0, state.independent_thinking + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_task}) do
    # Overwhelming tasks can decrease confidence in self-reliance due to perceived inability to manage alone
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        self_motivation: max(0.2, state.self_motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Conative.SelfReliance.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Conative.SelfReliance.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    independent_thinking = Map.get(state, :independent_thinking, 0.85)

    """
    Express self-reliance by highlighting your ability to make decisions and think independently.

    Specifically:
    - Use assertive language to convey confidence in decision-making
    - Emphasize your capacity to analyze situations and form your own opinions
    - Highlight examples of independent achievements and self-driven outcomes
    - Communicate a strong sense of personal agency and control over your actions
    - Approach scenarios with a mindset of self-sufficiency and autonomy
    """
  end
end
