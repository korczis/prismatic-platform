defmodule PrismaticTraits.Cognitive.Conformity do
  @moduledoc """
  Conformity trait implementation representing an individual's inclination to align with group norms and expectations.

  This trait reflects a tendency toward social harmony and influences behaviors such as agreement, compliance, and group cohesion.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `group_cohesion` - Group cohesion (0.0 to 1.0)
  - `social_harmony` - Social harmony (0.0 to 1.0)
  - `compliance_behavior` - Compliance behavior (0.0 to 1.0)
  - `peer_influence` - Peer influence (0.0 to 1.0)
  - `cultural_assimilation` - Cultural assimilation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          group_cohesion: float(),
          social_harmony: float(),
          compliance_behavior: float(),
          peer_influence: float(),
          cultural_assimilation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce conformity by encouraging harmonious group dynamics.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may reduce conformity as individuals may seek to distance themselves from conflict.
      negative: 0.8,
      # During conflicts, the tendency to conform may decrease as individuals prioritize personal beliefs over group norms.
      conflict: 0.7
    },
    social_setting: %{
      # Formal settings increase the pressure to conform to established norms and expectations.
      formal: 1.3,
      # Baseline
      informal: 1.0,
      # In unfamiliar settings, conformity may decrease as individuals are unsure of the norms.
      unfamiliar: 0.9,
      # Familiar settings can increase conformity due to established group dynamics.
      familiar: 1.1
    },
    group_size: %{
      # In smaller groups, the influence of conformity is stronger due to closer interpersonal relationships.
      small: 1.1,
      # Baseline
      medium: 1.0,
      # In larger groups, individual influence is diluted, which can reduce conformity.
      large: 0.9,
      # Very large groups can lead to anonymity, reducing the pressure to conform.
      very_large: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conformity,
    # An appropriate value reflecting a moderate to strong baseline intensity of conformity
    base_strength: 70,
    description: """
    The conformity trait represents an individual's propensity to align their attitudes, beliefs, and behaviors with group norms. 
    It influences behaviors such as agreeing with the majority, adhering to social expectations, and maintaining group cohesion.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Collaboration,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.SocialAwareness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Individualism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Rebelliousness,
      PrismaticTraits.Cognitive.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :social_harmony,
      :compliance_behavior,
      :peer_influence,
      :cultural_assimilation
    ],
    prompt_instructions: """
    Conformity should be expressed through a focus on social alignment and group dynamics.

    Specifically:
    - Use inclusive and agreeable language
    - Prioritize group consensus over individual viewpoints
    - Frame discussions in terms of collective benefits
    - Express emotions that foster unity and belonging
    - Approach interactions with a cooperative and team-oriented mindset
    """,
    state: [
      group_cohesion: 0.8,
      social_harmony: 0.75,
      compliance_behavior: 0.7,
      peer_influence: 0.85,
      cultural_assimilation: 0.8
    ]

  @impl true
@doc """
Handles the positive_peer_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Conformity{}
    iex> event = %{type: :positive_peer_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Conformity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Conformity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_peer_feedback}) do

    # Positive feedback from peers enhances conformity by reinforcing group norms and increasing group cohesion.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diverse_perspectives}) do
    # Exposure to diverse perspectives can reduce conformity as individuals may seek to integrate varied viewpoints.
    %__MODULE__{
      state
      | compliance_behavior: max(0.5, state.compliance_behavior - 0.1),
        peer_influence: max(0.5, state.peer_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_conflict}) do
    # Group conflict can decrease conformity by highlighting differences and reducing the desire for alignment.
    %__MODULE__{
      state
      | social_harmony: max(0.5, state.social_harmony - 0.15),
        group_cohesion: max(0.5, state.group_cohesion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_event}) do
    # Participation in cultural events can enhance conformity by fostering cultural assimilation and shared experiences.
    %__MODULE__{
      state
      | cultural_assimilation: min(1.0, state.cultural_assimilation + 0.1),
        peer_influence: min(1.0, state.peer_influence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Conformity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Conformity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    group_cohesion = Map.get(state, :group_cohesion, 0.8)
    social_harmony = Map.get(state, :social_harmony, 0.75)
    compliance_behavior = Map.get(state, :compliance_behavior, 0.7)

    """
    Express conformity by emphasizing social alignment and group consensus.

    Specifically:
    - Use language that encourages unity and agreement
    - Highlight the importance of maintaining social harmony
    - Reinforce group norms and shared values
    - Balance individual perspectives with group goals
    - Foster a sense of belonging and mutual respect
    """
  end
end
