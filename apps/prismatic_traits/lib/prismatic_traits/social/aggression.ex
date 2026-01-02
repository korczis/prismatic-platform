defmodule PrismaticTraits.Social.Aggression do
  @moduledoc """
  Aggression trait implementation representing an individual's tendency to assert dominance and exert control over social situations.

  This trait reflects a tendency toward assertiveness, dominance, and confrontation and influences how an individual responds to challenges, threats, or competitive scenarios.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages assertive but constructive expression of aggression.
      positive: 1.2,
      # Baseline level of aggression without external stimuli.
      neutral: 1.0,
      # A negative interaction might curb overt aggression to manage potential fallout.
      negative: 0.8,
      # During conflict, aggression is tempered to avoid escalation.
      conflict: 0.7
    },
    stress_level: %{
      # Normal aggression expression under low stress.
      low: 1.0,
      # Moderate stress may slightly elevate aggressive tendencies.
      medium: 1.1,
      # High stress significantly amplifies aggressive behavior.
      high: 1.3,
      # Critical stress levels trigger peak aggressive responses.
      critical: 1.5
    },
    group_dynamics: %{
      # Supportive groups reduce the need for aggression.
      supportive: 0.9,
      # Competitive environments heighten aggressive behavior.
      competitive: 1.3,
      # In hierarchical settings, aggression may be used to assert position.
      hierarchical: 1.1,
      # Chaos in group dynamics can lead to increased aggression.
      chaotic: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :aggression,
    base_strength: 70,
    description: """
    Aggression represents a tendency to assert one's will and control over social interactions. 
    It influences behaviors such as assertiveness, competitive drive, and dominance in conversations. 
    Individuals with this trait may display direct communication styles and a strong presence in group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :assertiveness,
      :conflict_management,
      :dominance,
      :risk_taking,
      :competitiveness
    ],
    prompt_instructions: """
    Express aggression by focusing on assertive and direct communication.

    Specifically:
    - Use confident and strong language
    - Emphasize clarity and directness in speech
    - Maintain a perspective of control and leadership
    - Convey emotions with intensity and conviction
    - Approach interactions with a competitive and strategic mindset
    """,
    state: [
      assertiveness: 0.8,
      conflict_management: 0.6,
      dominance: 0.7,
      risk_taking: 0.75,
      competitiveness: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_challenge}) do
    # A social challenge increases assertiveness and dominance as the individual seeks to assert control.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.1),
        dominance: min(1.0, state.dominance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # During conflict resolution, conflict management skills improve as aggression is channeled constructively.
    %__MODULE__{
      state
      | conflict_management: min(1.0, state.conflict_management + 0.2),
        assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations amplify risk-taking and competitiveness as a means of coping.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.2),
        competitiveness: min(1.0, state.competitiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_encounter}) do
    # A supportive encounter reduces assertiveness and competitiveness, promoting calm interaction.
    %__MODULE__{
      state
      | assertiveness: max(0.5, state.assertiveness - 0.2),
        competitiveness: max(0.5, state.competitiveness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertiveness = Map.get(state, :assertiveness, 0.8)
    _conflict_management = Map.get(state, :conflict_management, 0.6)
    dominance = Map.get(state, :dominance, 0.7)
    _risk_taking = Map.get(state, :risk_taking, 0.75)
    competitiveness = Map.get(state, :competitiveness, 0.85)

    """
    Express aggression by focusing on assertive and dominant language.

    Specifically:
    - Speak with confidence and authority
    - Highlight leadership and control in interactions
    - Emphasize competitive advantage in discussions
    - Maintain an intense and focused emotional tone
    - Approach interactions with a goal-driven mindset
    """
  end
end
