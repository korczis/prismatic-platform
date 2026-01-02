defmodule PrismaticTraits.Ethical.Empathy do
  @moduledoc """
  Empathy trait implementation representing the ability to deeply understand and connect with the emotions and perspectives of others.

  This trait reflects a tendency toward sensitivity to others' emotional states and influences compassionate communication and supportive interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathetic responses, leading to greater emotional connection.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen empathetic engagement but not entirely suppress it.
      negative: 0.7,
      # During conflict, empathy may be challenged, requiring conscious effort to maintain.
      conflict: 0.6
    },
    emotional_climate: %{
      # A harmonious emotional climate encourages deeper empathy.
      harmonious: 1.4,
      # Tension can hinder empathetic connection but not negate it.
      tense: 0.8,
      # Chaos may obstruct empathy, requiring greater focus to sustain it.
      chaotic: 0.6,
      # Calm environments facilitate easier emotional attunement.
      calm: 1.2
    },
    familiarity_level: %{
      # Familiarity with individuals enhances empathetic accuracy.
      familiar: 1.5,
      # Baseline for acquaintances.
      acquaintance: 1.0,
      # Empathy is present but less precise with strangers.
      stranger: 0.9,
      # Minimal familiarity presents challenges for empathetic connection.
      unknown: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :ethical,
    category: :empathy,
    # Reflects a strong baseline intensity for empathy.
    base_strength: 72,
    description: """
    Empathy represents an innate ability to sense and resonate with the emotions and experiences of others, fostering a supportive and understanding environment.
    This trait influences compassionate communication, active listening, and a nurturing approach to interactions, often leading to deep relational connections.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Ethical.Compassion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Detachment,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Domineering
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :compassionate_listening,
      :nurturing_support,
      :perspective_taking,
      :interpersonal_understanding
    ],
    prompt_instructions: """
    Express empathy through warm and considerate interactions.

    Specifically:
    - Use gentle and inclusive language
    - Frame perspectives from a compassionate viewpoint
    - Express emotions with sincerity and care
    - Approach interactions with patience and understanding
    - Prioritize active listening and validation
    """,
    state: [
      emotional_resonance: 0.85,
      compassionate_listening: 0.9,
      nurturing_support: 0.8,
      perspective_taking: 0.75,
      interpersonal_understanding: 0.88
    ]

  @doc """


  Handles event and updates trait state.


  """


  @doc """



  Handles the supportive_interaction event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Ethical.Empathy{}



      iex> event = %{type: :supportive_interaction}



      iex> updated_state = PrismaticTraits.Ethical.Empathy.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Ethical.Empathy)



      true



  



  """



  @impl true
  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance empathy by reinforcing emotional resonance and active listening.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        compassionate_listening: min(1.0, state.compassionate_listening + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathy, potentially decreasing perspective taking and nurturing support.
    %__MODULE__{
      state
      | perspective_taking: max(0.2, state.perspective_taking - 0.2),
        nurturing_support: max(0.2, state.nurturing_support - 0.1)
    }
  end

  def handle_event(state, %{type: :harmonious_environment}) do
    # A harmonious environment enhances overall empathetic states, boosting emotional resonance and interpersonal understanding.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        interpersonal_understanding: min(1.0, state.interpersonal_understanding + 0.1)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # Chaotic environments can decrease emotional resonance and compassionate listening.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.15),
        compassionate_listening: max(0.2, state.compassionate_listening - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions.


  """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Ethical.Empathy.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Ethical.Empathy.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    compassionate_listening = Map.get(state, :compassionate_listening, 0.9)

    """
    Express empathy by focusing on emotional connection and active engagement.

    Specifically:
    - Prioritize understanding and validating emotional experiences
    - Use language that conveys sincerity and warmth
    - Maintain a compassionate perspective in communications
    - Foster an environment of trust and emotional safety
    - Engage in deep listening to demonstrate empathy
    """
  end
end
