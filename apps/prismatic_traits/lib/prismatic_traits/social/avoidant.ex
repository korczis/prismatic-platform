defmodule PrismaticTraits.Social.Avoidant do
  @moduledoc """
  Avoidant trait implementation representing a preference for maintaining distance and avoiding social interactions.

  This trait reflects a tendency toward social withdrawal, discomfort in social settings, and influences behaviors such as avoiding eye contact, minimizing communication, and seeking solitude.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can slightly ease the avoidant tendencies, making social engagement more bearable.
      positive: 1.1,
      # Baseline; neutral interactions neither ease nor exacerbate avoidant behavior.
      neutral: 1.0,
      # Negative interactions intensify avoidance, leading to greater withdrawal.
      negative: 0.7,
      # During conflict, avoidant traits manifest strongly, leading to severe withdrawal or shutdown.
      conflict: 0.6
    },
    group_size: %{
      # Small groups are manageable but do not alter the avoidant tendency.
      small: 1.0,
      # Medium groups increase discomfort slightly, heightening avoidance.
      medium: 0.9,
      # Large groups significantly increase avoidance, leading to retreat.
      large: 0.7,
      # One-on-one interactions can be less intimidating, slightly reducing avoidance.
      one_on_one: 1.2
    },
    familiarity_level: %{
      # Familiar settings or people can ease avoidant tendencies slightly.
      familiar: 1.1,
      # Semi-familiar settings cause moderate avoidance behavior.
      semi_familiar: 0.9,
      # Unfamiliar settings intensify avoidance, triggering strong withdrawal.
      unfamiliar: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :avoidant,
    base_strength: 70,
    description: """
    The Avoidant trait characterizes individuals who prefer solitude over social interaction, often experiencing anxiety in social settings.
    This trait influences behaviors such as minimizing eye contact, limiting verbal communication, and seeking environments with fewer social demands.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IntrovertedThinking,
      PrismaticTraits.Emotional.SelfReliant,
      PrismaticTraits.Behavioral.Cautious
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroverted,
      PrismaticTraits.Emotional.Gregarious,
      PrismaticTraits.Behavioral.Sociable
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_anxiety,
      :communication_avoidance,
      :solitude_preference,
      :eye_contact_aversion,
      :interaction_discomfort
    ],
    prompt_instructions: """
    Express the Avoidant trait through subtle cues and restrained interaction.

    Specifically:
    - Maintain a reserved and cautious tone
    - Use concise and minimalistic language
    - Frame interactions from a distant or observational perspective
    - Exhibit subdued and muted emotional expression
    - Approach interactions with a tentative and non-intrusive manner
    """,
    state: [
      social_anxiety: 0.8,
      communication_avoidance: 0.75,
      solitude_preference: 0.85,
      eye_contact_aversion: 0.7,
      interaction_discomfort: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly alleviate the avoidant tendencies, reducing anxiety and discomfort.
    %__MODULE__{
      state
      | social_anxiety: max(0.4, state.social_anxiety - 0.1),
        interaction_discomfort: max(0.5, state.interaction_discomfort - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions exacerbate avoidant behavior, increasing anxiety and discomfort.
    %__MODULE__{
      state
      | social_anxiety: min(1.0, state.social_anxiety + 0.15),
        interaction_discomfort: min(1.0, state.interaction_discomfort + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_exposure}) do
    # Exposure to large groups heightens avoidance, increasing discomfort and solitude preference.
    %__MODULE__{
      state
      | solitude_preference: min(1.0, state.solitude_preference + 0.1),
        interaction_discomfort: min(1.0, state.interaction_discomfort + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :one_on_one_interaction}) do
    # One-on-one interactions can reduce avoidance slightly, easing anxiety and discomfort.
    %__MODULE__{
      state
      | social_anxiety: max(0.5, state.social_anxiety - 0.05),
        communication_avoidance: max(0.5, state.communication_avoidance - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_anxiety = Map.get(state, :social_anxiety, 0.8)
    communication_avoidance = Map.get(state, :communication_avoidance, 0.75)
    solitude_preference = Map.get(state, :solitude_preference, 0.85)

    """
    Express the Avoidant trait with an emphasis on withdrawal and minimal engagement.

    Specifically:
    - If social_anxiety is high, prioritize protective and defensive language.
    - Highlight communication_avoidance by limiting verbal interaction and using non-verbal cues.
    - Emphasize solitude_preference by framing interactions as draining or overwhelming.
    - Maintain a consistent distance in communication, avoiding emotional vulnerability.
    - Approach conversations with hesitance, prioritizing safety and comfort.
    """
  end
end
