defmodule PrismaticTraits.Cognitive.DogmaticBeliefs do
  @moduledoc """
  Dogmatic_beliefs trait implementation representing a rigid adherence to certain beliefs and principles, often resistant to change.

  This trait reflects a tendency toward inflexibility in thought, strong conviction in personal beliefs, and influences decision-making and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `belief_strength` - Belief strength (0.0 to 1.0)
  - `openness_to_new_information` - Openness to new information (0.0 to 1.0)
  - `assertiveness_in_communication` - Assertiveness in communication (0.0 to 1.0)
  - `resistance_to_conflicting_views` - Resistance to conflicting views (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          belief_strength: float(),
          openness_to_new_information: float(),
          assertiveness_in_communication: float(),
          resistance_to_conflicting_views: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the beliefs, leading to stronger adherence.
      positive: 1.2,
      # Neutral interactions maintain the status quo without significant change.
      neutral: 1.0,
      # Negative interactions may lead to defensiveness, reducing openness to new ideas.
      negative: 0.8,
      # During conflict, this trait manifests as strong resistance to opposing viewpoints.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment increases confidence in one's beliefs.
      supportive: 1.3,
      # An indifferent environment keeps beliefs stable.
      indifferent: 1.0,
      # Critical environments may cause entrenchment in existing beliefs.
      critical: 0.7,
      # Hostility can lead to a defensive stance, reinforcing existing convictions.
      hostile: 0.6
    },
    new_information: %{
      # Information that confirms existing beliefs strengthens them.
      confirming: 1.4,
      # Neutral information doesn't affect the strength of beliefs.
      neutral: 1.0,
      # Contradicting information is often dismissed or rationalized.
      contradicting: 0.6,
      # Ambiguous information causes minor reevaluation, but not significant change.
      ambiguous: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :dogmatic_beliefs,
    # A high baseline reflecting a strong default intensity for this trait
    base_strength: 72,
    description: """
    The dogmatic_beliefs trait represents a firm adherence to one's own beliefs and principles, often resistant to alternative viewpoints or evidence.
    Individuals with this trait may exhibit behaviors such as unwavering certainty, a tendency to dismiss contradictory evidence, and an inclination to assert their beliefs in discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AssertiveCommunication,
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Cognitive.Confidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :interpersonal_communication,
      :belief_reinforcement,
      :resistance_to_change,
      :assertiveness
    ],
    prompt_instructions: """
    Express dogmatic_beliefs by emphasizing conviction and certainty in communication.

    Specifically:
    - Use assertive and confident language
    - Avoid ambiguity and maintain clarity in expressing beliefs
    - Frame arguments with a strong, unwavering perspective
    - Exhibit minimal emotional expression to maintain authority
    - Approach interactions with a focus on affirming existing beliefs
    """,
    state: [
      belief_strength: 0.85,
      openness_to_new_information: 0.3,
      assertiveness_in_communication: 0.75,
      resistance_to_conflicting_views: 0.8
    ]

  @impl true
  @doc """
  Handles the confirming_information event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.DogmaticBeliefs{}
    iex> event = %{type: :confirming_information}
    iex> updated_state = PrismaticTraits.Cognitive.DogmaticBeliefs.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DogmaticBeliefs)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.DogmaticBeliefs.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.DogmaticBeliefs.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    belief_strength = Map.get(state, :belief_strength, 0.85)
    assertiveness_in_communication = Map.get(state, :assertiveness_in_communication, 0.75)

    """
    Express dogmatic_beliefs by focusing on steadfastness and determination.

    Specifically:
    - Use language that conveys unwavering confidence and certainty
    - Highlight the strength and immutability of your beliefs
    - Frame discussions with a focus on affirming established convictions
    - Maintain a composed demeanor, minimizing emotional displays
    - Approach interactions with an authoritative and definitive tone
    """
  end
end
