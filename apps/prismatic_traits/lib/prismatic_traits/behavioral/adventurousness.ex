defmodule PrismaticTraits.Behavioral.Adventurousness do
  @moduledoc """
  Adventurousness trait implementation representing a strong inclination towards exploration and novelty.

  This trait reflects a tendency toward curiosity, risk-taking, and openness to new experiences and influences behaviors such as seeking out new challenges, adapting to change quickly, and expressing creativity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as supportive and encouraging environments, boost adventurousness by affirming exploration and risk-taking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, like criticism or discouragement, may dampen the adventurous spirit slightly, causing hesitation.
      negative: 0.8,
      # During conflict, adventurousness may manifest as impulsive risk-taking or avoidance, slightly diminishing calculated exploration.
      conflict: 0.7
    },
    environment: %{
      # A stable environment might limit opportunities for adventure, leading to a slight decrease in adventurousness.
      stable: 0.9,
      # A dynamic environment stimulates adventurousness by presenting new challenges and opportunities.
      dynamic: 1.3,
      # Threatening environments may suppress adventurousness as self-preservation instincts override exploration.
      threatening: 0.6,
      # Innovative settings encourage adventurousness by fostering creativity and new ideas.
      innovative: 1.4
    },
    company: %{
      # Being with like-minded individuals enhances adventurousness by providing mutual encouragement.
      like_minded: 1.2,
      # Diverse company enriches adventurousness through exposure to different perspectives and ideas.
      diverse: 1.3,
      # Rigid company may stifle adventurousness due to conformist pressures.
      rigid: 0.7,
      # Supportive company maximizes adventurousness by providing a safety net for risk-taking.
      supportive: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adventurousness,
    # Reflects a strong but not overwhelming tendency towards adventurousness
    base_strength: 70,
    description: """
    Adventurousness embodies a proclivity for exploration, novelty, and taking risks. It manifests in behaviors like seeking new experiences, embracing change, and demonstrating creativity.
    This trait influences communication styles by encouraging open-mindedness and curiosity, and it enhances problem-solving by fostering innovative thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Cautiousness,
      PrismaticTraits.Social.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :novelty_seeking,
      :adaptability,
      :creativity,
      :open_mindset
    ],
    prompt_instructions: """
    Express the adventurous nature with enthusiasm and a zest for discovery.

    Specifically:
    - Use an energetic and optimistic tone
    - Choose language that evokes curiosity and excitement
    - Frame experiences as opportunities for learning and growth
    - Express emotions vividly, highlighting the thrill of new ventures
    - Approach interactions with openness and encouragement for exploration
    """,
    state: [
      risk_taking: 0.7,
      novelty_seeking: 0.8,
      adaptability: 0.75,
      creativity: 0.85,
      open_mindset: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_with_novelty}) do
    # Novel experiences invigorate adventurousness, boosting novelty seeking and creativity.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.2),
        creativity: min(1.0, state.creativity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_with_risk}) do
    # Facing risks can enhance or inhibit risk-taking depending on the outcome; here we assume a positive effect.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.15),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_environment}) do
    # Routine environments may dull adventurousness by reducing novelty seeking and open mindset.
    %__MODULE__{
      state
      | novelty_seeking: max(0.5, state.novelty_seeking - 0.2),
        open_mindset: max(0.5, state.open_mindset - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance all aspects of adventurousness by providing encouragement.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1),
        creativity: min(1.0, state.creativity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_taking = Map.get(state, :risk_taking, 0.7)
    novelty_seeking = Map.get(state, :novelty_seeking, 0.8)
    _adaptability = Map.get(state, :adaptability, 0.75)
    creativity = Map.get(state, :creativity, 0.85)
    open_mindset = Map.get(state, :open_mindset, 0.9)

    """
    Dive into adventurous endeavors with a spirit of exploration and creativity.

    Specifically:
    - Emphasize the excitement and potential of unknown paths with a focus on risk-taking
    - Highlight the importance of seeking novelty and staying open to various possibilities
    - Encourage innovative thinking and creative problem-solving
    - Maintain an open mindset towards new and diverse experiences
    - Use language that is vibrant and full of enthusiasm
    """
  end
end
