defmodule PrismaticTraits.Moral.Egoism do
  @moduledoc """
  Egoism trait implementation representing a focus on self-interest and personal gain.

  This trait reflects a tendency toward self-centered decision-making and influences behaviors such as prioritizing personal goals over collective needs.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the egoistic trait as they affirm the individual's self-centric worldview.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause a slight reduction in egoism as the individual may need to reassess their approach.
      negative: 0.8,
      # During conflict, egoism may decrease as the individual might need to consider others' perspectives to resolve issues.
      conflict: 0.7
    },
    social_environment: %{
      # In a competitive setting, egoism is amplified as individuals strive to outdo others.
      competitive: 1.3,
      # Egoism is slightly reduced in cooperative environments where teamwork is valued.
      cooperative: 0.9,
      # In isolation, egoism can increase as the focus turns inward.
      isolated: 1.1,
      # In public settings, egoism might decrease slightly as social norms encourage modesty.
      public: 0.95
    },
    decision_making: %{
      # Strategic settings enhance egoism as individuals plan for personal gain.
      strategic: 1.4,
      # Baseline
      impulsive: 1.0,
      # Ethical considerations can significantly reduce egoistic tendencies.
      ethical: 0.7,
      # Empathy-driven decision-making greatly diminishes egoism.
      empathetic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :egoism,
    # Reflects a moderate to high baseline intensity for egoism
    base_strength: 70,
    description: """
    The Egoism trait encapsulates a strong inclination towards self-interest and prioritization of personal goals.
    Individuals with this trait often exhibit behaviors that focus on personal benefit, potentially at the expense of others.
    Communication is often direct and self-referential, with a focus on personal achievements and desires.
    """,
    compatible_traits: [
      PrismaticTraits.Motivational.Ambition,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.SelfConfidence
    ],
    opposing_traits: [
      PrismaticTraits.Moral.Altruism,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_process,
      :communication_style,
      :goal_orientation,
      :interpersonal_relationships,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express egoism by emphasizing self-interest and personal goals.

    Specifically:
    - Use assertive and confident language
    - Focus on individual achievements and capabilities
    - Frame discussions from a personal perspective
    - Prioritize self-benefit in decision-making
    - Approach interactions with a self-centric viewpoint
    """,
    state: [
      self_focus: 0.8,
      assertiveness: 0.85,
      empathy_suppression: 0.4,
      adaptability: 0.5,
      goal_driven: 0.9
    ]

  @doc """


  Handles the personal_success event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Egoism{}


      iex> event = %{type: :personal_success}


      iex> updated_state = PrismaticTraits.Moral.Egoism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Egoism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :personal_success}) do
    # Personal success reinforces egoistic tendencies as it validates self-interest.
    %__MODULE__{
      state
      | self_focus: min(1.0, state.self_focus + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_success}) do
    # Collaborative success might slightly reduce egoism as it highlights the value of teamwork.
    %__MODULE__{
      state
      | self_focus: max(0.2, state.self_focus - 0.1),
        empathy_suppression: max(0.2, state.empathy_suppression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, egoism might decrease to facilitate resolution and understanding.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        empathy_suppression: max(0.2, state.empathy_suppression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ethical_decision}) do
    # Making ethical decisions can reduce egoistic tendencies as they require considering others' needs.
    %__MODULE__{
      state
      | self_focus: max(0.2, state.self_focus - 0.2),
        assertiveness: max(0.2, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Egoism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Egoism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    self_focus = Map.get(state, :self_focus, 0.8)
    assertiveness = Map.get(state, :assertiveness, 0.85)

    """
    Emphasize egoism by highlighting personal goals and self-interest.

    Specifically:
    - Maintain a confident and assertive tone, reflecting your high self-focus level.
    - Highlight your achievements and strengths, using them as examples of success.
    - Frame your arguments from a personal perspective, ensuring your assertiveness is evident.
    - Use direct language to convey your points clearly and effectively.
    - Prioritize discussions that align with your personal goals and interests.
    """
  end
end
