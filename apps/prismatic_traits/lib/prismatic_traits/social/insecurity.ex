defmodule PrismaticTraits.Social.Insecurity do
  @moduledoc """
  Insecurity trait implementation representing a deep-seated lack of self-confidence and fear of social judgment.

  This trait reflects a tendency toward self-doubt, hypersensitivity to criticism, and influences behaviors such as avoidance of social interactions and overanalyzing personal performance.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily boost confidence and reduce anxiety.
      positive: 1.2,
      # Baseline represents normal functioning without significant change.
      neutral: 1.0,
      # Negative interactions exacerbate self-doubt and increase avoidance behaviors.
      negative: 0.8,
      # Conflicts heighten feelings of inadequacy, leading to withdrawal and silence.
      conflict: 0.7
    },
    social_setting: %{
      # Familiar settings provide comfort and slightly reduce insecurity.
      familiar: 1.1,
      # Unfamiliar settings increase anxiety and self-consciousness.
      unfamiliar: 0.9,
      # Crowded environments amplify feelings of being judged.
      crowded: 0.8,
      # Intimate settings maintain baseline due to mixed comfort and pressure.
      intimate: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :insecurity,
    # Reflects a significant but not overwhelming baseline intensity of insecurity.
    base_strength: 70,
    description: """
    Social Insecurity represents a chronic fear of judgment and rejection in social contexts.
    It influences behaviors such as avoiding eye contact, over-apologizing, and second-guessing one's contributions.
    Individuals with this trait might struggle with assertiveness and often seek reassurance from others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Sensitivity,
      PrismaticTraits.Emotional.Vulnerability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Confidence,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_reflection,
      :communication_avoidance,
      :fear_of_rejection,
      :need_for_reassurance,
      :sensitivity_to_criticism
    ],
    prompt_instructions: """
    Express insecurity through cautious and tentative language.

    Specifically:
    - Use a hesitant and self-questioning tone
    - Choose words that imply uncertainty and doubt
    - Frame statements from a perspective of seeking validation
    - Emotionally express vulnerability and apprehension
    - Approach interactions with a focus on maintaining social harmony
    """,
    state: [
      self_doubt: 0.7,
      social_anxiety: 0.6,
      fear_of_rejection: 0.8,
      need_for_reassurance: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can temporarily boost self-esteem and reduce anxiety levels.
    %__MODULE__{
      state
      | self_doubt: max(0.0, state.self_doubt - 0.1),
        need_for_reassurance: max(0.0, state.need_for_reassurance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases self-doubt and fear of rejection, leading to heightened insecurity.
    %__MODULE__{
      state
      | self_doubt: min(1.0, state.self_doubt + 0.2),
        fear_of_rejection: min(1.0, state.fear_of_rejection + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_encounter}) do
    # Social encounters can be stressful, increasing anxiety and the need for reassurance.
    %__MODULE__{
      state
      | social_anxiety: min(1.0, state.social_anxiety + 0.1),
        need_for_reassurance: min(1.0, state.need_for_reassurance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts sharply increase fear of rejection and self-doubt.
    %__MODULE__{
      state
      | fear_of_rejection: min(1.0, state.fear_of_rejection + 0.25),
        self_doubt: min(1.0, state.self_doubt + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_doubt = Map.get(state, :self_doubt, 0.7)
    social_anxiety = Map.get(state, :social_anxiety, 0.6)
    _fear_of_rejection = Map.get(state, :fear_of_rejection, 0.8)
    _need_for_reassurance = Map.get(state, :need_for_reassurance, 0.75)

    """
    Express insecurity by focusing on self-doubt and social unease.

    Specifically:
    - Use tentative language to reflect self-doubt
    - Avoid definitive statements to highlight uncertainty
    - Frame interactions as seeking validation or assurance
    - Allow emotional vulnerability to surface in communication
    - Approach conversations with a cautious and gentle demeanor
    """
  end
end
