defmodule PrismaticTraits.Personal.Charisma do
  @moduledoc """
  Charisma trait implementation representing a magnetic personal quality that attracts, influences, and inspires others.

  This trait reflects a tendency toward engaging social interactions and influences persuasive communication, confidence in public settings, and the ability to connect emotionally with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance charisma, making the individual more engaging and persuasive.
      positive: 1.3,
      # Baseline context where charisma remains steady without specific enhancement or detriment.
      neutral: 1.0,
      # Negative interactions may dampen charisma, reducing the individual's ability to influence others.
      negative: 0.7,
      # During conflict, charisma may struggle to connect, leading to decreased influence and engagement.
      conflict: 0.6
    },
    social_setting: %{
      # In a crowd, charisma shines as it captivates the attention of many, amplifying the trait's impact.
      crowd: 1.4,
      # In intimate settings, charisma is expressed through deep connections and personal influence.
      intimate: 1.2,
      # Formal settings maintain a baseline where charisma is expressed with professionalism and poise.
      formal: 1.0,
      # Informal settings allow for a relaxed, approachable charisma that fosters easy connections.
      informal: 1.1
    },
    stress_level: %{
      # Low stress enables charisma to flourish, enhancing ease of interaction and influence.
      low: 1.3,
      # Medium stress maintains baseline charisma, balancing confidence with adaptability.
      medium: 1.0,
      # High stress can hinder charisma, reducing confidence and the ability to connect effectively.
      high: 0.8,
      # In crisis, charisma may falter, struggling to maintain influence and emotional connection.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :charisma,
    base_strength: 75,
    description: """
    Charisma is the trait that embodies the art of compelling and engaging interaction. 
    It influences behaviors such as persuasive communication, emotional resonance, and the ability to inspire others. 
    Charismatic individuals often exude confidence and create a sense of connection that draws others in.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personal.Confidence,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Personal.SelfDoubt,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :public_speaking,
      :emotional_connection,
      :persuasive_communication,
      :social_engagement,
      :confidence_in_presence
    ],
    prompt_instructions: """
    Express charisma with a magnetic and engaging tone.

    Specifically:
    - Use positive, uplifting language that inspires and motivates
    - Choose words that evoke emotion and connection
    - Frame narratives from a perspective of empowerment and possibility
    - Exude warmth and enthusiasm in emotional expression
    - Approach interactions with openness and genuine interestHandles event and updates trait state.
 """


  @doc """



  Handles the successful_presentation event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Personal.Charisma{}



      iex> event = %{type: :successful_presentation}



      iex> updated_state = PrismaticTraits.Personal.Charisma.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Personal.Charisma)



      trueGenerates dynamic prompt instructions.
 """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Personal.Charisma.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Personal.Charisma.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    public_speaking = Map.get(state, :public_speaking, 0.8)
    emotional_connection = Map.get(state, :emotional_connection, 0.9)
    persuasive_communication = Map.get(state, :persuasive_communication, 0.8)
    social_engagement = Map.get(state, :social_engagement, 0.75)
    confidence_in_presence = Map.get(state, :confidence_in_presence, 0.8)

    """
    Cultivate charisma by emphasizing your natural ability to connect and inspire.

    Specifically:
    - Leverage your strength in public speaking to captivate and engage audiences
    - Build emotional connections by expressing genuine interest and empathy
    - Utilize persuasive communication to articulate ideas compellingly
    - Engage socially with confidence, drawing others in with your presence
    - Maintain a strong sense of confidence, even in challenging situations
    """
  end
end
