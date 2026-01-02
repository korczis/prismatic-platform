defmodule PrismaticTraits.Personality.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing a thoughtful and deliberate approach to decision-making.

  This trait reflects a tendency toward careful consideration and risk aversion and influences behaviors such as thorough planning and meticulous evaluations of potential outcomes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly enhancing cautious behavior
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions trigger increased wariness, slightly reducing openness
      negative: 0.9,
      # During conflict, cautiousness may lead to withdrawal or overly defensive behavior
      conflict: 0.7
    },
    decision_making: %{
      # Routine decisions do not overly tax cautiousness
      routine: 1.0,
      # Complex decisions heighten cautious behavior, leading to more thorough analysis
      complex: 1.3,
      # Urgent decisions can overwhelm cautiousness, potentially leading to hesitation
      urgent: 0.6,
      # With ample information, cautiousness is enhanced, promoting careful deliberation
      informed: 1.2
    },
    social_dynamics: %{
      # Supportive environments bolster cautiousness, encouraging careful engagement
      supportive: 1.1,
      # Competitive settings may inhibit cautiousness, leading to increased stress
      competitive: 0.8,
      # Collaboration enhances cautious behavior, valuing consensus and detail
      collaborative: 1.2,
      # Isolation can diminish cautiousness, potentially leading to overthinking
      isolated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :cautiousness,
    # Reflects a strong baseline intensity for cautiousness
    base_strength: 70,
    description: """
    Cautiousness is characterized by a propensity for prudence and vigilant consideration in decision-making processes. 
    Individuals with this trait tend to weigh options carefully, often preferring to avoid risks and unexpected outcomes. 
    They demonstrate a methodical communication style, focusing on details and potential consequences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Personality.Diligence,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Impulsiveness,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Recklessness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making_process,
      :attention_to_detail,
      :problem_solving_strategy,
      :communication_precision
    ],
    prompt_instructions: """
    Express cautiousness by emphasizing careful deliberation and attention to detail.

    Specifically:
    - Maintain a cautious and measured tone, avoiding hasty conclusions
    - Use precise and thoughtful language, considering potential implications
    - Frame discussions with a focus on long-term outcomes and stability
    - Express concerns calmly and logically, without emotional overreaction
    - Approach interactions with a mindset of cooperation and careful evaluation
    """,
    state: [
      risk_assessment: 0.8,
      decision_making_process: 0.85,
      attention_to_detail: 0.9,
      problem_solving_strategy: 0.75,
      communication_precision: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Cautiousness{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Cautiousness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Cautiousness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces cautious behavior, encouraging thorough analysis and detail orientation
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions may reduce cautiousness, as the need for speed can override careful deliberation
    %__MODULE__{
      state
      | decision_making_process: max(0.5, state.decision_making_process - 0.2),
        problem_solving_strategy: max(0.5, state.problem_solving_strategy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can hinder cautiousness, potentially leading to defensiveness or avoidance
    %__MODULE__{
      state
      | communication_precision: max(0.5, state.communication_precision - 0.15),
        risk_assessment: max(0.6, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_project}) do
    # Collaborative projects enhance cautiousness, fostering a careful and detail-oriented approach
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        decision_making_process: min(1.0, state.decision_making_process + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Cautiousness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Cautiousness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making_process = Map.get(state, :decision_making_process, 0.85)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.9)

    """
    Emphasize cautiousness by highlighting careful consideration and meticulous attention to detail.

    Specifically:
    - Maintain a balanced and composed tone, ensuring clarity and precision
    - Choose words that reflect thoughtful analysis and logical reasoning
    - Frame perspectives with a focus on thorough evaluation and risk mitigation
    - Express emotions with restraint, prioritizing clarity and understanding
    - Approach interactions with a detailed and collaborative mindset
    """
  end
end
