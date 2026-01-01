defmodule PrismaticTraits.Cognitive.Traditional do
  @moduledoc """
  Traditional trait implementation representing a preference for established norms and conventional thinking.

  This trait reflects a tendency toward valuing tried-and-true methods and influences behaviors such as adherence to routines and preference for stability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces traditional thinking, boosting confidence in established methods.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly undermine confidence in traditional approaches.
      negative: 0.8,
      # During conflict, traditional thinkers may struggle with adaptability, reducing effectiveness.
      conflict: 0.7
    },
    learning_environment: %{
      # In a structured environment, traditional traits thrive, enhancing learning and retention.
      structured: 1.3,
      # An unstructured setting may cause discomfort, slightly reducing engagement.
      unstructured: 0.9,
      # Innovative settings challenge traditional thinkers, potentially hindering performance.
      innovative: 0.8,
      # Collaboration can enhance traditional thinking by sharing and reinforcing established practices.
      collaborative: 1.1
    },
    decision_making: %{
      # Traditional thinkers excel when decisions are grounded in evidence and past success.
      evidence_based: 1.4,
      # Instinctive decisions may not align with the traditional preference for careful planning.
      instinctive: 0.9,
      # Flexibility can challenge traditional thinking, requiring adaptation to new methods.
      flexible: 0.8,
      # Authoritative decision-making aligns well with respect for hierarchy and tradition.
      authoritative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :traditional,
    base_strength: 70,
    description: """
    The Traditional cognitive trait embodies a preference for established norms and conventional thinking. Individuals with this trait tend to value consistency, reliability, and proven methods. They are often seen as reliable and steadfast, but may struggle with rapid change or unconventional ideas.
    This trait influences behaviors such as adherence to routines, respect for authority, and a preference for stability over novelty.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Innovative,
      PrismaticTraits.Social.Nonconformist,
      PrismaticTraits.Emotional.Spontaneous
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :routine_adherence,
      :consistency_preference,
      :authority_respect,
      :risk_aversion,
      :methodical_thinking
    ],
    prompt_instructions: """
    Express traditional thinking by emphasizing stability and proven methods.

    Specifically:
    - Use a formal and respectful tone
    - Choose language that reflects consistency and reliability
    - Frame discussions around established norms and practices
    - Express emotions with restraint and composure
    - Approach interactions with a focus on maintaining harmony and order
    """,
    state: [
      routine_adherence: 0.8,
      consistency_preference: 0.75,
      authority_respect: 0.85,
      risk_aversion: 0.7,
      methodical_thinking: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_reinforcement}) do
    # Positive reinforcement strengthens adherence to traditional methods, boosting confidence in routine and order.
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.1),
        consistency_preference: min(1.0, state.consistency_preference + 0.05)
    }
  end

  def handle_event(state, %{type: :exposure_to_change}) do
    # Exposure to change challenges traditional preferences, potentially reducing adherence to routines as adaptation is required.
    %__MODULE__{
      state
      | routine_adherence: max(0.2, state.routine_adherence - 0.15),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(state, %{type: :structured_environment}) do
    # A structured environment supports traditional thinking, enhancing methodical and consistent approaches.
    %__MODULE__{
      state
      | methodical_thinking: min(1.0, state.methodical_thinking + 0.1),
        authority_respect: min(1.0, state.authority_respect + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations may undermine traditional stability, requiring adjustments and potentially increasing stress.
    %__MODULE__{
      state
      | consistency_preference: max(0.2, state.consistency_preference - 0.1),
        authority_respect: max(0.2, state.authority_respect - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    routine_adherence = Map.get(state, :routine_adherence, 0.8)
    _consistency_preference = Map.get(state, :consistency_preference, 0.75)
    authority_respect = Map.get(state, :authority_respect, 0.85)
    _risk_aversion = Map.get(state, :risk_aversion, 0.7)
    _methodical_thinking = Map.get(state, :methodical_thinking, 0.8)

    """
    Emphasize traditional thinking by focusing on reliability and established norms.

    Specifically:
    - Highlight the importance of routines and consistent practices
    - Maintain a respectful tone towards authority and hierarchy
    - Use language that conveys stability and reliability
    - Frame discussions around the benefits of proven methods
    - Approach situations with a calm and composed demeanor
    """
  end
end
