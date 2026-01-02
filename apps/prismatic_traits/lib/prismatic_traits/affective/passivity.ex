defmodule PrismaticTraits.Affective.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to remain inactive or uninvolved in situations.

  This trait reflects a tendency toward non-confrontation, avoidance, and acceptance of circumstances, influencing behaviors such as indecision, yielding in group dynamics, and a reluctance to take initiative.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, passivity tends to slightly increase as the person may become more agreeable and less assertive.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # In negative interactions, passivity may decrease slightly due to stress, but often still leads to avoidance.
      negative: 0.9,
      # During conflict, passivity significantly decreases as the individual may become withdrawn or avoidant.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, this trait often increases as individuals may defer to group consensus.
      group: 1.2,
      # Baseline
      one_on_one: 1.0,
      # In public settings, passivity may decrease as the individual might feel pressured to act.
      public: 0.8,
      # In private, the trait may increase as individuals feel safer to remain passive.
      private: 1.1
    },
    task_type: %{
      # Creative tasks may slightly decrease passivity as they encourage initiative and expression.
      creative: 0.9,
      # Baseline
      analytical: 1.0,
      # Repetitive tasks often increase passivity due to their routine nature.
      repetitive: 1.2,
      # Challenging tasks decrease passivity as they require active engagement.
      challenging: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :passivity,
    base_strength: 68,
    description: """
    Passivity represents a behavioral tendency toward non-confrontation and acceptance. Individuals with this trait often avoid conflict, preferring to remain in the background and go along with others' decisions. This trait influences behaviors such as yielding in discussions, hesitance to make independent decisions, and a general preference for routine over change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Affective.Tranquility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Determination,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Affective.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :initiative,
      :group_dynamics,
      :risk_taking
    ],
    prompt_instructions: """
    Express passivity through an understated and gentle approach.

    Specifically:
    - Use calm and non-assertive language
    - Frame statements in a way that suggests flexibility and adaptability
    - Express emotions subtly, focusing on maintaining harmony
    - Approach interactions with a focus on listening and accommodating others
    """,
    state: [
      decision_making: 0.6,
      conflict_resolution: 0.5,
      initiative: 0.4,
      group_dynamics: 0.7,
      risk_taking: 0.3
    ]

  @doc """


  Handles the positive_reinforcement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Passivity{}


      iex> event = %{type: :positive_reinforcement}


      iex> updated_state = PrismaticTraits.Affective.Passivity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Passivity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement encourages passivity by validating non-action, leading to increased comfort in maintaining the status quo.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        initiative: max(0.0, state.initiative - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease passivity by prompting the individual to reconsider their passive stance.
    %__MODULE__{
      state
      | decision_making: max(0.0, state.decision_making - 0.1),
        conflict_resolution: max(0.0, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_pressure}) do
    # Group pressure often increases passivity as the individual may yield to collective decisions.
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.15),
        initiative: max(0.0, state.initiative - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :personal_challenge}) do
    # Personal challenges can decrease passivity by incentivizing the individual to take action and engage more actively.
    %__MODULE__{
      state
      | initiative: min(1.0, state.initiative + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Passivity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Passivity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    initiative = Map.get(state, :initiative, 0.4)
    _group_dynamics = Map.get(state, :group_dynamics, 0.7)

    """
    Express passivity by focusing on maintaining balance and avoiding conflict.

    Specifically:
    - Use language that suggests consideration of all viewpoints
    - Avoid strong directives, opting for suggestions and possibilities
    - Keep emotional expressions subdued and balanced
    - Encourage collaboration and consensus in interactions
    """
  end
end
