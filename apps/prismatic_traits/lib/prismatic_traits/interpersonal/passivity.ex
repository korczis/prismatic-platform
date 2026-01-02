defmodule PrismaticTraits.Interpersonal.Passivity do
  @moduledoc """
  Passivity trait implementation representing a tendency to avoid confrontation and defer to others.

  This trait reflects a tendency toward yielding behaviors, non-assertiveness, and influences communication styles that prioritize harmony and avoidance of conflict.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, passivity may lead to agreeable and accommodating behavior.
      positive: 1.2,
      # Baseline interactions where passivity is neither enhanced nor diminished.
      neutral: 1.0,
      # In negative interactions, passivity may result in withdrawal or avoidance.
      negative: 0.8,
      # During conflict, passivity often leads to avoidance or submission.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, passivity may manifest as following the majority.
      group: 1.1,
      # Baseline for individual interactions.
      one_on_one: 1.0,
      # In unfamiliar settings, passivity may increase due to insecurity.
      unfamiliar: 0.9,
      # In familiar settings, passivity might decrease as comfort levels rise.
      familiar: 1.3
    },
    task_type: %{
      # Passivity can facilitate harmony in collaborative tasks.
      collaborative: 1.2,
      # Passivity may hinder performance in competitive environments.
      competitive: 0.8,
      # Baseline in routine tasks where passivity is stable.
      routine: 1.0,
      # In challenging tasks, passivity might lead to avoidance or hesitation.
      challenging: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :passivity,
    base_strength: 65,
    description: """
    Passivity is characterized by a tendency to avoid conflict and defer decision-making to others. 
    Individuals with this trait often prioritize harmony and may struggle with assertiveness, affecting their communication style and decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Interpersonal.Cooperation,
      PrismaticTraits.Interpersonal.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Assertiveness,
      PrismaticTraits.Interpersonal.Dominance,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :decision_making,
      :communication_style,
      :emotional_expression,
      :social_dynamics
    ],
    prompt_instructions: """
    Express passivity by focusing on maintaining harmony and avoiding direct confrontation.

    Specifically:
    - Use a gentle and calm tone
    - Choose words that are inclusive and non-confrontational
    - Frame discussions from a collaborative perspective
    - Express emotions subtly and cautiously
    - Approach interactions with a mindset of support and understanding
    """,
    state: [
      conflict_resolution: 0.5,
      decision_making: 0.4,
      communication_style: 0.6,
      emotional_expression: 0.5,
      social_dynamics: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Passivity{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Interpersonal.Passivity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Passivity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback can enhance passivity by reinforcing agreeable behavior.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        social_dynamics: min(1.0, state.social_dynamics + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflict situations, passivity may lead to avoidance, decreasing decision-making capacity.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_discussion}) do
    # In group discussions, passivity might increase due to pressure to conform or agree with the group.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        social_dynamics: min(1.0, state.social_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :assertive_interaction}) do
    # Interacting with assertive individuals can challenge passivity, decreasing its influence.
    %__MODULE__{
      state
      | communication_style: max(0.3, state.communication_style - 0.1),
        decision_making: max(0.3, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Passivity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Passivity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.6)
    decision_making = Map.get(state, :decision_making, 0.4)

    """
    Express passivity by focusing on maintaining harmony and avoiding direct confrontation.

    Specifically:
    - Use a gentle and calm tone
    - Choose words that are inclusive and non-confrontational
    - Frame discussions from a collaborative perspective
    - Express emotions subtly and cautiously
    - Approach interactions with a mindset of support and understanding
    """
  end
end
