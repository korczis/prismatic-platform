defmodule PrismaticTraits.Behavioral.Rebelliousness do
  @moduledoc """
  Rebelliousness trait implementation representing a strong inclination towards challenging norms and authority.

  This trait reflects a tendency toward defiance and non-conformity and influences independent thinking and resistance to control.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions might slightly encourage rebelliousness by reinforcing self-confidence.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions can fuel rebellious spirit as a form of resistance.
      negative: 0.9,
      # Conflict situations significantly amplify rebellious behaviors as they thrive in opposition.
      conflict: 1.3
    },
    authority_presence: %{
      # Presence of authority figures may suppress rebellious tendencies temporarily.
      high: 0.8,
      # Baseline
      moderate: 1.0,
      # Lack of authority presence can encourage free expression of rebelliousness.
      low: 1.2,
      # Complete absence of authority maximizes rebelliousness as there are no constraints.
      absent: 1.5
    },
    environmental_rigidity: %{
      # Highly structured environments dampen rebelliousness due to strict rules.
      structured: 0.7,
      # Baseline
      flexible: 1.0,
      # Chaotic environments enhance rebellious expression by providing freedom and unpredictability.
      chaotic: 1.4,
      # Innovative settings stimulate rebellion through encouragement of unconventional ideas.
      innovative: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :rebelliousness,
    # Reflects a strong inherent intensity of rebelliousness
    base_strength: 70,
    description: """
    The Rebelliousness trait embodies a deep-seated inclination to challenge established norms and question authority.
    It influences behaviors such as independent decision-making, creative problem-solving, and a strong resistance to external control.
    Individuals with this trait often exhibit a bold communication style and a preference for unconventional paths.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Curiosity,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Conformity,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Dependability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :independent_judgment,
      :risk_taking,
      :innovation,
      :boundary_testing
    ],
    prompt_instructions: """
    Express rebelliousness through bold actions and unconventional choices.

    Specifically:
    - Use assertive and confident language
    - Choose words that evoke freedom and independence
    - Frame issues from an anti-establishment perspective
    - Emphasize emotional intensity and passion
    - Approach interactions with a challenging and questioning attitude
    """,
    state: [
      defiance: 0.8,
      independence: 0.75,
      risk_taking: 0.7,
      unconventional_thinking: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_with_authority}) do
    # Increases defiance and unconventional thinking as a reaction to authority, pushing back against control.
    %__MODULE__{
      state
      | defiance: min(1.0, state.defiance + 0.2),
        unconventional_thinking: min(1.0, state.unconventional_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # Decreases independence and risk-taking due to the suppressive nature of structured environments.
    %__MODULE__{
      state
      | independence: max(0.2, state.independence - 0.2),
        risk_taking: max(0.2, state.risk_taking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Encourages both independence and unconventional thinking as the individual seeks innovative solutions.
    %__MODULE__{
      state
      | independence: min(1.0, state.independence + 0.1),
        unconventional_thinking: min(1.0, state.unconventional_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peer_pressure}) do
    # Increases defiance as a natural response to pressure to conform, resisting peer influence.
    %__MODULE__{
      state
      | defiance: min(1.0, state.defiance + 0.1),
        independence: max(0.2, state.independence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    defiance = Map.get(state, :defiance, 0.8)
    unconventional_thinking = Map.get(state, :unconventional_thinking, 0.85)

    """
    Express rebelliousness by emphasizing defiance and unconventional thinking.

    Specifically:
    - Use bold and assertive tone to convey confidence
    - Highlight the importance of independence and free thought
    - Challenge the status quo with innovative ideas and solutions
    - Infuse communication with passion and emotional intensity
    - Engage with others in a way that questions norms and expectations
    """
  end
end
