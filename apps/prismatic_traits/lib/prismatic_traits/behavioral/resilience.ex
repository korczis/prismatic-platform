defmodule PrismaticTraits.Behavioral.Resilience do
  @moduledoc """
  Resilience trait implementation representing an individual's capacity to withstand and adapt to challenges and adversity.

  This trait reflects a tendency toward perseverance, adaptability, and emotional stability, and influences how a person responds to stress, change, and failure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster resilience, reinforcing an individual's ability to remain steadfast.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Resilience might slightly falter in negative interactions, requiring effort to maintain composure.
      negative: 0.8,
      # During conflict, resilience is tested significantly, potentially leading to emotional strain.
      conflict: 0.6
    },
    environmental_stress: %{
      # In low-stress environments, resilience is maintained with ease.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High stress challenges resilience, necessitating adaptive coping strategies.
      high: 0.7,
      # In crisis situations, resilience is crucial but severely strained.
      crisis: 0.5
    },
    change_frequency: %{
      # Rare changes allow resilience to remain stable.
      rare: 1.1,
      # Baseline
      occasional: 1.0,
      # Frequent changes require resilience to adapt continually.
      frequent: 0.9,
      # Constant change can exhaust resilience, demanding significant adaptability and recovery.
      constant: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :resilience,
    base_strength: 70,
    description: """
    Resilience represents the capacity to recover from difficulties and adapt to challenging circumstances. 
    It influences a person's ability to maintain emotional balance, think clearly under pressure, and sustain motivation despite setbacks. 
    Resilient individuals often exhibit positive coping mechanisms and a proactive approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Behavioral.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Vulnerability,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :adaptability,
      :problem_solving,
      :motivation_sustenance
    ],
    prompt_instructions: """
    Emphasize resilience through a determined and optimistic perspective.

    Specifically:
    - Maintain an encouraging and hopeful tone
    - Use language that reflects strength and perseverance
    - Frame challenges as opportunities for growth
    - Express emotions in a balanced and thoughtful manner
    - Approach interactions with a supportive and understanding attitude
    """,
    state: [
      emotional_regulation: 0.75,
      stress_management: 0.7,
      adaptability: 0.8,
      problem_solving: 0.65,
      motivation_sustenance: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances resilience by boosting confidence and reinforcing adaptive behaviors.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        motivation_sustenance: min(1.0, state.motivation_sustenance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback challenges resilience, but also provides an opportunity for growth and adaptation.
    %__MODULE__{
      state
      | adaptability: max(0.3, state.adaptability - 0.2),
        stress_management: max(0.3, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can strengthen resilience by providing emotional backing and enhancing problem-solving capacity.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations test resilience, potentially leading to temporary decreases in stress management.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    motivation_sustenance = Map.get(state, :motivation_sustenance, 0.7)

    """
    Express resilience by focusing on maintaining emotional balance and sustaining motivation.

    Specifically:
    - Keep a calm and composed demeanor
    - Use language that reflects determination and resolve
    - Highlight the potential for growth and learning in difficult situations
    - Balance emotional expression with thoughtful consideration
    - Approach interactions with empathy and encouragement
    """
  end
end
