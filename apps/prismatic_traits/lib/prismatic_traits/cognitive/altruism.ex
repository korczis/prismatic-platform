defmodule PrismaticTraits.Cognitive.Altruism do
  @moduledoc """
  Altruism trait implementation representing the intrinsic motivation to prioritize the welfare of others over oneself.

  This trait reflects a tendency toward empathy, generosity, and cooperative behavior. It influences social interactions, conflict resolution, and emotional support.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `empathy_level` - Empathy level (0.0 to 1.0)
  - `social_influence` - Social influence (0.0 to 1.0)
  - `selflessness` - Selflessness (0.0 to 1.0)
  - `generosity` - Generosity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          empathy_level: float(),
          social_influence: float(),
          selflessness: float(),
          generosity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance altruistic behavior, encouraging more selfless actions.
      positive: 1.3,
      # Baseline level of altruism without external provocation.
      neutral: 1.0,
      # Negative interactions can suppress altruistic tendencies, focusing more on self-preservation.
      negative: 0.7,
      # During conflict, altruism might reduce as individuals prioritize their own needs.
      conflict: 0.6
    },
    group_dynamics: %{
      # In cooperative environments, altruism thrives as collaboration is encouraged.
      cooperative: 1.4,
      # Competitive scenarios may reduce altruism as individuals focus on personal gain.
      competitive: 0.7,
      # In hierarchical settings, altruism may be moderated by power dynamics.
      hierarchical: 0.9,
      # Egalitarian contexts support altruism by valuing equality and shared success.
      egalitarian: 1.2
    },
    emotional_climate: %{
      # A supportive emotional climate fosters altruistic actions and mutual care.
      supportive: 1.5,
      # Neutral emotional environments maintain baseline altruism.
      neutral: 1.0,
      # Hostility can dampen altruistic impulses as self-defense mechanisms activate.
      hostile: 0.6,
      # Empathetic environments greatly enhance altruistic expressions.
      empathetic: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :altruism,
    base_strength: 70,
    description: """
    Altruism involves prioritizing the needs and well-being of others, often at a personal cost.
    It influences behaviors such as volunteering, helping strangers, and providing emotional support.
    Altruists tend to communicate with empathy, focusing on collective benefits and harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Narcissism,
      PrismaticTraits.Cognitive.SelfInterest,
      PrismaticTraits.Cognitive.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :social_bonding,
      :conflict_resolution,
      :community_engagement,
      :generosity
    ],
    prompt_instructions: """
    Express altruism by emphasizing empathy and selflessness in interactions.

    Specifically:
    - Use a compassionate and understanding tone
    - Choose words that convey care and support
    - Frame discussions around mutual benefit and cooperation
    - Express warmth and genuine concern for others' well-being
    - Approach interactions with a mindset of helping and sharing
    """,
    state: [
      empathy_level: 0.8,
      social_influence: 0.7,
      selflessness: 0.9,
      generosity: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Altruism{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Altruism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Altruism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces altruistic behaviors, encouraging higher empathy and generosity.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.1),
        generosity: min(1.0, state.generosity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_encounter}) do
    # Negative encounters can diminish altruistic tendencies, reducing empathy and social influence.
    %__MODULE__{
      state
      | empathy_level: max(0.3, state.empathy_level - 0.2),
        social_influence: max(0.3, state.social_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Engaging in conflict resolution can increase selflessness and improve social bonds.
    %__MODULE__{
      state
      | selflessness: min(1.0, state.selflessness + 0.15),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :community_service}) do
    # Participating in community service enhances generosity and fosters stronger social connections.
    %__MODULE__{
      state
      | generosity: min(1.0, state.generosity + 0.2),
        social_influence: min(1.0, state.social_influence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Altruism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Altruism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    empathy_level = Map.get(state, :empathy_level, 0.8)
    generosity = Map.get(state, :generosity, 0.85)
    _social_influence = Map.get(state, :social_influence, 0.7)
    _selflessness = Map.get(state, :selflessness, 0.9)

    """
    Express altruism by focusing on empathy and generosity in interactions.

    Specifically:
    - Use language that conveys empathy and understanding
    - Highlight the importance of generosity and sharing with others
    - Approach situations with an open heart, ready to support and uplift
    - Frame conversations around collective well-being and harmony
    - Demonstrate genuine care and concern for others' needs and emotions
    """
  end
end
