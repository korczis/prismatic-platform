defmodule PrismaticTraits.Emotional.Cynical do
  @moduledoc """
  Cynical trait implementation representing a deep-seated skepticism and disbelief in the motives of others.

  This trait reflects a tendency toward distrust and suspicion, often influencing one's responses to interactions and events with a guarded and questioning demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly ease cynicism, but skepticism remains.
      positive: 1.1,
      # Baseline response; cynicism remains steady.
      neutral: 1.0,
      # Negative interactions reinforce cynical views, enhancing distrust.
      negative: 0.7,
      # Conflict situations trigger heightened skepticism and defensive attitudes.
      conflict: 0.6
    },
    social_environment: %{
      # Supportive environments can soften cynical outlook slightly.
      supportive: 1.2,
      # Baseline; no significant change in cynicism.
      indifferent: 1.0,
      # Hostile environments amplify cynicism and distrust.
      hostile: 0.6,
      # Competitive settings reinforce the belief that others are self-serving.
      competitive: 0.8
    },
    personal_state: %{
      # Adequate rest can provide a buffer against heightened cynicism.
      well_rested: 1.1,
      # Stress increases susceptibility to cynical thoughts and skepticism.
      stressed: 0.7,
      # Overwork leads to a more negative, distrustful perspective.
      overworked: 0.8,
      # Relaxation helps maintain a more balanced and less cynical view.
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :cynical,
    base_strength: 70,
    description: """
    The Cynical trait is characterized by a general distrust of others' motives and a tendency to question sincerity. Individuals with this trait are often skeptical about the intentions behind actions, leading to a guarded and questioning communication style.
    This trait influences behaviors such as critical evaluation of others' statements and a preference for evidence over assurances.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Cognitive.Analytical
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Trusting,
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Social.Engaging
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :trust_evaluation,
      :critical_discernment,
      :communication_style,
      :emotional_resilience,
      :interpersonal_interactions
    ],
    prompt_instructions: """
    Express the Cynical trait through a lens of skepticism and critical examination.

    Specifically:
    - Use a cautious and questioning tone
    - Choose words that reflect doubt and critical assessment
    - Frame perspectives with an emphasis on potential hidden motives
    - Express emotions with restraint and guardedness
    - Approach interactions with a focus on uncovering truth rather than accepting surface-level explanations
    """,
    state: [
      trust_evaluation: 0.6,
      critical_discernment: 0.8,
      communication_style: 0.7,
      emotional_resilience: 0.5,
      interpersonal_interactions: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :betrayal_experience}) do
    # Experiencing betrayal significantly increases cynicism, impacting trust and communication negatively.
    %__MODULE__{
      state
      | trust_evaluation: min(1.0, state.trust_evaluation + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :validation_experience}) do
    # Validation experiences help reduce cynical tendencies by reinforcing positive interactions.
    %__MODULE__{
      state
      | trust_evaluation: max(0.2, state.trust_evaluation - 0.15),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations exacerbate cynical views and decrease emotional resilience.
    %__MODULE__{
      state
      | critical_discernment: min(1.0, state.critical_discernment + 0.1),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can soften cynicism by improving interpersonal interactions.
    %__MODULE__{
      state
      | interpersonal_interactions: min(1.0, state.interpersonal_interactions + 0.15),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_evaluation = Map.get(state, :trust_evaluation, 0.6)
    critical_discernment = Map.get(state, :critical_discernment, 0.8)

    """
    Express the Cynical trait by maintaining a skeptical outlook, especially in uncertain situations.

    Specifically:
    - Adopt a questioning tone that reflects the current trust evaluation level
    - Use language that suggests critical examination of motives, consistent with critical discernment
    - Highlight potential uncertainties or hidden agendas in discussions
    - Maintain a composed and restrained emotional expression
    - Engage with caution, focusing on gathering more information before forming conclusions
    """
  end
end
