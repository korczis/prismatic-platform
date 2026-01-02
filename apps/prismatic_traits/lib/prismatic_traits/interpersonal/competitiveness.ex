defmodule PrismaticTraits.Interpersonal.Competitiveness do
  @moduledoc """
  Competitiveness trait implementation representing the drive to surpass others and achieve superiority.

  This trait reflects a tendency toward ambition, determination, and a desire for recognition and influences behaviors such as assertiveness in group settings and persistence in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts competitiveness as it provides reinforcement and motivation to excel.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen competitive spirit by introducing doubt or discouragement.
      negative: 0.8,
      # During conflict, competitiveness might be perceived negatively, leading to reduced cooperation.
      conflict: 0.7
    },
    task_difficulty: %{
      # Easy tasks may not fully engage competitive drive due to lack of challenge.
      easy: 0.9,
      # Moderate challenges stimulate competitiveness through achievable goals.
      moderate: 1.1,
      # Difficult tasks amplify the competitive spirit by presenting a worthy challenge.
      difficult: 1.3,
      # Overwhelming tasks can suppress competitiveness due to perceived impossibility.
      overwhelming: 0.6
    },
    social_setting: %{
      # A competitive environment enhances the trait by providing direct competition and benchmarks.
      competitive: 1.4,
      # In collaborative settings, competitiveness may be less emphasized in favor of teamwork.
      collaborative: 0.8,
      # Solitary contexts can maintain competitiveness but lack external comparison.
      solitary: 0.9,
      # Adversarial settings bolster competitiveness by creating a win-lose dynamic.
      adversarial: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :competitiveness,
    # Reflects a moderately high baseline intensity of competitiveness
    base_strength: 70,
    description: """
    Competitiveness embodies the drive to achieve and excel, often striving to outperform peers or set personal records.
    It influences behaviors such as assertiveness, goal-orientation, and a focus on success in both personal and professional spheres.
    """,
    compatible_traits: [
      PrismaticTraits.Motivational.Ambition,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Collaboration,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :assertive_communication,
      :risk_taking,
      :performance_focus,
      :persistence
    ],
    prompt_instructions: """
    Express the competitiveness trait with a strong, confident demeanor.

    Specifically:
    - Use assertive and decisive language
    - Focus on results and achievements
    - Frame discussions in terms of goals and objectives
    - Maintain a positive yet determined emotional tone
    - Approach interactions with a focus on outcomes and performance
    """,
    state: [
      goal_orientation: 0.8,
      assertive_communication: 0.9,
      risk_taking: 0.7,
      performance_focus: 0.85,
      persistence: 0.75
    ]

  @doc """


  Handles the success_achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Competitiveness{}


      iex> event = %{type: :success_achievement}


      iex> updated_state = PrismaticTraits.Interpersonal.Competitiveness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Competitiveness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_achievement}) do
    # Success in achieving a goal boosts competitiveness by reinforcing goal-orientation and performance focus.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        performance_focus: min(1.0, state.performance_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure_experience}) do
    # Experiencing failure can decrease competitiveness by challenging confidence and persistence.
    %__MODULE__{
      state
      | persistence: max(0.5, state.persistence - 0.2),
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_challenge}) do
    # Facing a competitive challenge enhances assertive communication and risk-taking as the individual seeks to excel.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaborative team settings may lower assertiveness as the focus shifts from individual to group success.
    %__MODULE__{
      state
      | assertive_communication: max(0.6, state.assertive_communication - 0.2),
        persistence: min(1.0, state.persistence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Competitiveness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Competitiveness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.8)
    assertive_communication = Map.get(state, :assertive_communication, 0.9)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _performance_focus = Map.get(state, :performance_focus, 0.85)
    _persistence = Map.get(state, :persistence, 0.75)

    """
    Express competitiveness with clarity and focus on objectives.

    Specifically:
    - Use direct and confident language to convey assertiveness
    - Highlight achievements and set clear goals to emphasize goal-orientation
    - Maintain a determined and positive tone to inspire confidence in outcomes
    - Approach discussions with a clear focus on results and performance
    """
  end
end
