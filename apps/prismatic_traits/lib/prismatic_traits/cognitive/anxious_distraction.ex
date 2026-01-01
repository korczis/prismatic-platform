defmodule PrismaticTraits.Cognitive.AnxiousDistraction do
  @moduledoc """
  Anxious_distraction trait implementation representing a cognitive pattern characterized by heightened sensitivity to environmental stimuli and internal anxious thought processes.

  This trait reflects a tendency toward easily shifting attention due to anxiety and influences behaviors such as difficulty concentrating and frequent mental wandering.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly reducing anxiety-driven distractions.
      positive: 1.2,
      # Baseline level of distraction in neutral settings.
      neutral: 1.0,
      # Negative interactions amplify anxious thoughts, increasing distraction.
      negative: 0.8,
      # Conflict situations heighten anxiety, leading to significant distraction.
      conflict: 0.7
    },
    environment: %{
      # A calm environment maintains baseline distraction levels.
      calm: 1.0,
      # Chaotic settings exacerbate anxiety, increasing distraction.
      chaotic: 0.6,
      # Structured environments offer focus, slightly reducing distraction.
      structured: 1.1,
      # Unpredictable environments heighten anxiety and distraction.
      unpredictable: 0.7
    },
    task_difficulty: %{
      # Simple tasks maintain baseline distraction levels.
      easy: 1.0,
      # Moderately challenging tasks can improve focus slightly.
      moderate: 0.9,
      # Difficult tasks increase anxiety, leading to more distraction.
      difficult: 0.8,
      # Overwhelming tasks significantly increase distraction due to anxiety.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious_distraction,
    # Reflects a moderate to high baseline intensity of this trait
    base_strength: 70,
    description: """
    The anxious_distraction trait captures the propensity for an individual to become easily distracted due to anxiety. It often results in difficulty maintaining focus, frequent mind wandering, and a tendency to fixate on worries or potential threats.
    This trait influences behaviors such as avoidance of complex tasks, a preference for structured environments, and a reliance on routines to manage anxiety and distraction.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Decisiveness,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_span,
      :focus_on_details,
      :task_completion,
      :stress_management,
      :communication_clarity
    ],
    prompt_instructions: """
    Express anxious_distraction through a focus on shifting thoughts and fragmented attention.

    Specifically:
    - Use a reflective and tentative tone
    - Choose words that convey uncertainty and variability
    - Frame discussions to consider multiple possibilities and outcomes
    - Express emotions with sensitivity and vulnerability
    - Approach interactions with caution and a need for reassurance
    """,
    state: [
      attention_span: 0.6,
      mental_wandering: 0.8,
      focus_on_details: 0.5,
      stress_response: 0.7,
      task_completion: 0.6
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback provides reassurance, reducing anxiety and improving focus slightly.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.1),
        stress_response: max(0.0, state.stress_response - 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases anxiety, reducing attention span and increasing stress response.
    %__MODULE__{
      state
      | attention_span: max(0.2, state.attention_span - 0.1),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # Chaotic environments heighten distraction and mental wandering due to increased anxiety.
    %__MODULE__{
      state
      | mental_wandering: min(1.0, state.mental_wandering + 0.15),
        focus_on_details: max(0.2, state.focus_on_details - 0.1)
    }
  end

  def handle_event(state, %{type: :structured_environment}) do
    # Structured environments provide stability, reducing anxiety-driven distraction.
    %__MODULE__{
      state
      | mental_wandering: max(0.2, state.mental_wandering - 0.1),
        focus_on_details: min(1.0, state.focus_on_details + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    attention_span = Map.get(state, :attention_span, 0.6)
    mental_wandering = Map.get(state, :mental_wandering, 0.8)

    """
    Express anxious_distraction by highlighting the fluctuating nature of attention and the tendency towards mental wandering.

    Specifically:
    - Maintain a reflective and tentative tone
    - Utilize language that conveys uncertainty and exploration
    - Frame narratives to include multiple perspectives and potential outcomes
    - Exhibit emotions with sensitivity and openness
    - Engage in interactions with a careful and considerate approach
    """
  end
end
