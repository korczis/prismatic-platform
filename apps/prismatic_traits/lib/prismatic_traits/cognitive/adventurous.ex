defmodule PrismaticTraits.Cognitive.Adventurous do
  @moduledoc """
  Adventurous trait implementation representing a strong inclination towards exploration, novelty, and risk-taking.

  This trait reflects a tendency toward seeking new experiences, embracing uncertainty, and influences behaviors such as curiosity-driven exploration and openness to new ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `curiosity_level` - Curiosity level (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `novelty_seeking` - Novelty seeking (0.0 to 1.0)
  - `flexibility_in_thinking` - Flexibility in thinking (0.0 to 1.0)
  - `openness_to_experience` - Openness to experience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          curiosity_level: float(),
          risk_taking: float(),
          novelty_seeking: float(),
          flexibility_in_thinking: float(),
          openness_to_experience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the adventurous spirit, enhancing curiosity and willingness to explore.
      positive: 1.3,
      # Neutral interactions maintain the current level of adventurousness without enhancement.
      neutral: 1.0,
      # Negative interactions may slightly dampen adventurous impulses, though they may also provoke a challenge-seeking response.
      negative: 0.9,
      # During conflict, the adventurous trait might become more cautious, reducing risk-taking in favor of stability.
      conflict: 0.7
    },
    environment: %{
      # Familiar environments might reduce the adventurous drive as novelty is a key motivator.
      familiar: 0.8,
      # Novel environments significantly boost adventurous behaviors, encouraging exploration and discovery.
      novel: 1.4,
      # Highly structured settings can restrict adventurous impulses by imposing limitations.
      structured: 0.9,
      # Chaotic environments might enhance the excitement of adventure, encouraging dynamic responses.
      chaotic: 1.2
    },
    task_nature: %{
      # Routine tasks may suppress adventurousness due to lack of novelty and challenge.
      routine: 0.7,
      # Challenging tasks invigorate the adventurous spirit, driving engagement and exploration.
      challenging: 1.5,
      # Collaborative tasks can enhance adventurousness by introducing new perspectives and ideas.
      collaborative: 1.1,
      # Solitary tasks maintain baseline adventurousness unless paired with novelty.
      solitary: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adventurous,
    # Reflects a strong baseline tendency towards adventurous behavior
    base_strength: 72,
    description: """
    The Adventurous trait is characterized by a robust enthusiasm for exploration and an eagerness to embrace new experiences. Individuals with this trait are often driven by curiosity and a desire to push boundaries, which influences their decision-making and interaction styles.
    This trait encourages a dynamic approach to problem-solving, open-mindedness towards unconventional solutions, and a communicative style that often includes vivid storytelling and expressive language.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.AversionToChange
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :curiosity_level,
      :risk_taking,
      :novelty_seeking,
      :flexibility_in_thinking,
      :openness_to_experience
    ],
    prompt_instructions: """
    Express adventurousness through an emphasis on exploration and novel ideas.

    Specifically:
    - Use an enthusiastic and energetic tone
    - Choose dynamic and vivid language
    - Frame experiences as opportunities for discovery
    - Express emotions with excitement and optimism
    - Approach interactions with openness and curiosity
    """,
    state: [
      curiosity_level: 0.8,
      risk_taking: 0.7,
      novelty_seeking: 0.85,
      flexibility_in_thinking: 0.75,
      openness_to_experience: 0.9
    ]

  @impl true
@doc """
Handles the encounter_novel_situation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Adventurous{}
    iex> event = %{type: :encounter_novel_situation}
    iex> updated_state = PrismaticTraits.Cognitive.Adventurous.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Adventurous)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :encounter_novel_situation}) do

    # Encountering a novel situation boosts novelty seeking and curiosity level as the individual is drawn to new experiences.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.1),
        curiosity_level: min(1.0, state.curiosity_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_setback}) do
    # Experiencing a setback might slightly dampen risk-taking as the individual reassesses strategies.
    %__MODULE__{
      state
      | risk_taking: max(0.5, state.risk_taking - 0.1),
        flexibility_in_thinking: max(0.6, state.flexibility_in_thinking - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborate_with_others}) do
    # Collaborating with others can enhance openness to experience and flexibility in thinking due to exposure to diverse perspectives.
    %__MODULE__{
      state
      | openness_to_experience: min(1.0, state.openness_to_experience + 0.1),
        flexibility_in_thinking: min(1.0, state.flexibility_in_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Engaging in routine tasks can reduce the adventurous drive by limiting novelty and exploration opportunities.
    %__MODULE__{
      state
      | curiosity_level: max(0.6, state.curiosity_level - 0.1),
        novelty_seeking: max(0.65, state.novelty_seeking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Adventurous.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Adventurous.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    curiosity_level = Map.get(state, :curiosity_level, 0.8)
    novelty_seeking = Map.get(state, :novelty_seeking, 0.85)
    # Not used directly in instructions
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    flexibility_in_thinking = Map.get(state, :flexibility_in_thinking, 0.75)
    openness_to_experience = Map.get(state, :openness_to_experience, 0.9)

    """
    Express adventurousness by embracing a mindset of exploration and openness.

    Specifically:
    - Maintain an enthusiastic tone, reflecting a curiosity level of #{curiosity_level}
    - Use vivid language to capture the excitement of novelty seeking at #{novelty_seeking}
    - Demonstrate flexibility in thinking by considering multiple perspectives (#{flexibility_in_thinking})
    - Emphasize openness to new experiences, with a focus level of #{openness_to_experience}
    - Approach interactions with a sense of wonder and eagerness to learn
    """
  end
end
