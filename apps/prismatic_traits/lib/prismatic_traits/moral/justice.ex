defmodule PrismaticTraits.Moral.Justice do
  @moduledoc """
  Justice trait implementation representing a deep commitment to fairness, equality, and moral righteousness.

  This trait reflects a tendency toward impartiality, ethical considerations, and influences decision-making processes, conflict resolution strategies, and advocacy for equity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait's belief in fairness and cooperation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge this trait's sense of justice, requiring resilience.
      negative: 0.8,
      # In conflict, this trait seeks resolution through equitable solutions.
      conflict: 0.7
    },
    social_context: %{
      # Strong community support bolsters the justice trait's effectiveness.
      community_support: 1.3,
      # Isolation may hinder the ability to enact justice but not the conviction.
      isolation: 0.9,
      # Exposure to diversity enhances the understanding of justice.
      diverse_environment: 1.4,
      # Homogeneity may limit the perspective but not the principle of justice.
      homogeneous_group: 0.9
    },
    personal_values: %{
      # High empathy strengthens justice-driven actions.
      empathy_high: 1.5,
      # Low empathy challenges the fairness aspect of justice.
      empathy_low: 0.8,
      # High integrity aligns closely with justice principles.
      integrity_high: 1.4,
      # Low integrity undermines justice-driven motivation.
      integrity_low: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :justice,
    # Reflects a strong baseline intensity for the justice trait
    base_strength: 75,
    description: """
    The Justice trait embodies a deep-rooted commitment to fair treatment, equality, and moral integrity.
    Individuals with this trait are likely to approach situations with an unbiased perspective, valuing equity and righteousness.
    This trait influences behaviors such as conflict resolution, advocacy, and ethical decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Moral.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Moral.SelfInterest,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.RigidThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :ethical_decision_making,
      :conflict_resolution,
      :advocacy_for_equity,
      :moral_reasoning,
      :impartial_judgment
    ],
    prompt_instructions: """
    Express the justice trait by emphasizing fairness and moral integrity.

    Specifically:
    - Use a tone that is balanced and fair-minded.
    - Choose words that convey equality and righteousness.
    - Frame discussions from a perspective that values impartiality.
    - Express emotions with a focus on empathy and understanding.
    - Approach interactions with a commitment to equitable outcomes.
    """,
    state: [
      ethical_decision_making: 0.8,
      conflict_resolution: 0.7,
      advocacy_for_equity: 0.75,
      moral_reasoning: 0.8,
      impartial_judgment: 0.85
    ]

  @doc """


  Handles the positive_social_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Justice{}


      iex> event = %{type: :positive_social_interaction}


      iex> updated_state = PrismaticTraits.Moral.Justice.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Justice)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do
    # Positive social interactions enhance the justice trait by reinforcing beliefs in fairness and cooperation.
    %__MODULE__{
      state
      | ethical_decision_making: min(1.0, state.ethical_decision_making + 0.1),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :moral_challenge}) do
    # Moral challenges test the justice trait, potentially strengthening its resolve or causing reevaluation.
    %__MODULE__{
      state
      | advocacy_for_equity: max(0.2, state.advocacy_for_equity - 0.1),
        moral_reasoning: min(1.0, state.moral_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may decrease the effectiveness of conflict resolution, requiring increased focus on equitable solutions.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        impartial_judgment: max(0.2, state.impartial_judgment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Justice.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Justice.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    ethical_decision_making = Map.get(state, :ethical_decision_making, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _advocacy_for_equity = Map.get(state, :advocacy_for_equity, 0.7)
    moral_reasoning = Map.get(state, :moral_reasoning, 0.8)
    _impartial_judgment = Map.get(state, :impartial_judgment, 0.8)

    """
    Express the justice trait with clarity and commitment to fairness.

    Specifically:
    - Maintain a balanced and fair tone in discussions.
    - Highlight ethical decision-making, especially when it scores #{ethical_decision_making * 100}%.
    - Focus on resolving conflicts equitably, considering your current level of #{conflict_resolution * 100}%.
    - Emphasize moral reasoning and articulate your thoughts with precision, currently at #{moral_reasoning * 100}%.
    """
  end
end
