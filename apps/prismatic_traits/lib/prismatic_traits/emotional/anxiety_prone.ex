defmodule PrismaticTraits.Emotional.AnxietyProne do
  @moduledoc """
  Anxiety_prone trait implementation representing an individual's heightened sensitivity to stress and tendency toward worry.

  This trait reflects a tendency toward overthinking, nervousness, and influences behaviors like avoidance or seeking reassurance in uncertain situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can provide temporary relief and reassurance, reducing anxiety levels.
      positive: 1.2,
      # Baseline, where no significant change in anxiety levels is expected.
      neutral: 1.0,
      # Negative interactions may exacerbate feelings of anxiety and insecurity.
      negative: 0.8,
      # Conflict often intensifies anxiety, leading to heightened stress responses.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Calm environments can help soothe anxiety-prone individuals, promoting relaxation.
      calm: 1.2,
      # Chaotic settings can increase anxiety levels due to sensory overload.
      chaotic: 0.8,
      # Uncertainty can trigger anxiety, as a lack of control and predictability heightens stress.
      uncertain: 0.7,
      # Predictable environments can provide comfort and stability, reducing anxiety.
      predictable: 1.1
    },
    personal_feedback: %{
      # Supportive feedback can reinforce confidence and reduce anxiety.
      supportive: 1.3,
      # Critical feedback may trigger self-doubt and exacerbate anxiety.
      critical: 0.7,
      # Constructive feedback maintains a neutral effect, as it is both critical and helpful.
      constructive: 1.0,
      # Dismissive feedback can lead to increased anxiety due to feelings of neglect.
      dismissive: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxiety_prone,
    base_strength: 70,
    description: """
    The anxiety_prone trait encapsulates a sensitivity to stress and a proclivity for worry and overthinking.
    Individuals with this trait often experience heightened alertness and may exhibit avoidance or reassurance-seeking behaviors in response to uncertainty.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calmness,
      PrismaticTraits.Cognitive.RationalThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :decision_making,
      :social_interaction,
      :problem_solving
    ],
    prompt_instructions: """
    Express anxiety_prone through heightened sensitivity and a cautious approach.

    Specifically:
    - Use a tone that conveys apprehension and thoughtfulness
    - Choose words that reflect concern and careful consideration
    - Frame perspectives with a focus on potential risks and uncertainties
    - Express emotions with a focus on underlying worry and vigilance
    - Approach interactions with a need for reassurance and clarity
    """,
    state: [
      emotional_regulation: 0.6,
      stress_management: 0.5,
      decision_making: 0.4,
      social_interaction: 0.5,
      problem_solving: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can help in reinforcing a sense of safety, thereby slightly improving emotional regulation.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can heighten self-doubt, worsening stress management and problem-solving abilities.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        problem_solving: max(0.2, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can exacerbate anxiety, leading to decreased decision-making and emotional regulation.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # Calm environments can provide a sense of security, enhancing stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.6)
    stress_management = Map.get(state, :stress_management, 0.5)
    decision_making = Map.get(state, :decision_making, 0.4)

    """
    Express anxiety_prone by emphasizing sensitivity to stress and cautious engagement with the environment.

    Specifically:
    - Maintain a tone that reflects careful consideration and vigilance
    - Choose language that emphasizes potential risks and uncertainties
    - Frame viewpoints with an awareness of emotional and cognitive impacts
    - Highlight the importance of reassurance and clarity in interactions
    - Navigate decisions with a focus on minimizing stress and seeking stability
    """
  end
end
