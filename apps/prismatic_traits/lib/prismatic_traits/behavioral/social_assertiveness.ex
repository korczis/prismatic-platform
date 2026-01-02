defmodule PrismaticTraits.Behavioral.SocialAssertiveness do
  @moduledoc """
  Social assertiveness trait implementation representing a person's ability to confidently and effectively engage in social interactions.

  This trait reflects a tendency toward assertive communication, confidence in expressing opinions, and influences behaviors such as initiating conversations, standing up for oneself, and managing conflicts diplomatically.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost assertiveness, encouraging open communication and active participation.
      positive: 1.2,
      # Baseline, where assertiveness remains consistent without external influence.
      neutral: 1.0,
      # Negative interactions may cause a temporary dip in assertiveness, leading to more reserved responses.
      negative: 0.8,
      # During conflict, assertiveness may manifest as either increased diplomacy or withdrawal, depending on context.
      conflict: 0.7
    },
    group_size: %{
      # In small groups, assertiveness tends to increase due to a more intimate setting.
      small_group: 1.1,
      # In large groups, assertiveness may slightly decrease due to potential overstimulation.
      large_group: 0.9,
      # One-on-one interactions often see a significant boost in assertiveness, facilitating direct communication.
      one_on_one: 1.3
    },
    familiarity: %{
      # High familiarity with others enhances assertiveness, as individuals feel more comfortable expressing themselves.
      high_familiarity: 1.3,
      # Baseline assertiveness in moderately familiar settings.
      moderate_familiarity: 1.0,
      # Low familiarity often results in reduced assertiveness due to uncertainty.
      low_familiarity: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :social_assertiveness,
    # A strong baseline reflecting confident social engagement
    base_strength: 70,
    description: """
    Social assertiveness represents a person's ability to express themselves confidently and handle social interactions adeptly.
    This trait influences behaviors such as initiating and sustaining conversations, articulating thoughts clearly, and managing social dynamics effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.SocialAnxiety,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Communicative.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :confidence_in_social_interactions,
      :diplomatic_resolution,
      :initiating_conversations,
      :self_advocacy
    ],
    prompt_instructions: """
    Express social assertiveness by communicating confidently and engaging actively in interactions.

    Specifically:
    - Use assertive and clear language
    - Frame thoughts from a confident and self-assured perspective
    - Express emotions constructively and with control
    - Approach interactions with a balance of assertiveness and empathy
    """,
    state: [
      verbal_expression: 0.75,
      confidence_in_social_interactions: 0.8,
      diplomatic_resolution: 0.7,
      initiating_conversations: 0.75,
      self_advocacy: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances assertiveness, encouraging more open and confident communication.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        confidence_in_social_interactions: min(1.0, state.confidence_in_social_interactions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may decrease assertiveness, causing more reserved behavior.
    %__MODULE__{
      state
      | verbal_expression: max(0.5, state.verbal_expression - 0.1),
        confidence_in_social_interactions: max(0.5, state.confidence_in_social_interactions - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations require diplomatic resolution, which can either enhance or dampen assertiveness depending on context.
    %__MODULE__{
      state
      | diplomatic_resolution: min(1.0, state.diplomatic_resolution + 0.1),
        self_advocacy: max(0.6, state.self_advocacy - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments bolster assertiveness by providing a safe space for expression.
    %__MODULE__{
      state
      | initiating_conversations: min(1.0, state.initiating_conversations + 0.1),
        self_advocacy: min(1.0, state.self_advocacy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.7)
    confidence_in_social_interactions = Map.get(state, :confidence_in_social_interactions, 0.7)
    _diplomatic_resolution = Map.get(state, :diplomatic_resolution, 0.6)
    _initiating_conversations = Map.get(state, :initiating_conversations, 0.7)
    _self_advocacy = Map.get(state, :self_advocacy, 0.7)

    """
    Express social assertiveness by focusing on confident communication and active engagement in social settings.

    Specifically:
    - Use clear and assertive language to articulate thoughts and ideas
    - Maintain a confident tone and perspective in interactions
    - Express emotions openly but with control and consideration
    - Balance assertiveness with empathy, ensuring respectful exchange
    """
  end
end
