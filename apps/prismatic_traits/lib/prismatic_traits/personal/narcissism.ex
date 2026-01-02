defmodule PrismaticTraits.Personal.Narcissism do
  @moduledoc """
  Narcissism trait implementation representing a heightened sense of self-importance and a strong need for admiration.

  This trait reflects a tendency toward self-centeredness and influences behaviors such as seeking validation and exhibiting a lack of empathy.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts self-esteem and reinforces narcissistic behaviors.
      positive: 1.3,
      # Baseline; neutral interactions do not significantly alter the expression of this trait.
      neutral: 1.0,
      # Negative interactions threaten self-image, potentially leading to defensive behaviors.
      negative: 0.7,
      # Conflict situations may heighten defensiveness and reduce empathy.
      conflict: 0.6
    },
    social_setting: %{
      # Public settings amplify the need for admiration and validation.
      public: 1.4,
      # Private settings maintain the baseline expression of this trait.
      private: 1.0,
      # Competitive environments can intensify self-promotional behaviors.
      competitive: 1.5,
      # Cooperative settings may slightly temper extreme self-focus.
      cooperative: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :narcissism,
    # Reflects a strong but not overwhelming baseline intensity of narcissism.
    base_strength: 70,
    description: """
    Narcissism represents an inflated sense of self-importance, along with a craving for admiration and a lack of empathy for others. 
    This trait influences behaviors such as self-promotion, sensitivity to criticism, and difficulty in maintaining meaningful relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Personal.Confidence,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personal.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Personal.Empathy,
      PrismaticTraits.Cognitive.Humility,
      PrismaticTraits.Personal.Altruism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_promotion,
      :sensitivity_to_criticism,
      :relationship_management,
      :empathy_reduction,
      :attention_seeking
    ],
    prompt_instructions: """
    Express narcissism with a focus on self-importance and validation seeking.

    Specifically:
    - Use assertive and grandiose language
    - Emphasize personal achievements and superiority
    - Frame interactions from a self-centric perspective
    - Express emotions that highlight self-confidence and entitlement
    - Approach interactions with an expectation of admiration and respect
    """,
    state: [
      self_promotion: 0.8,
      sensitivity_to_criticism: 0.85,
      relationship_management: 0.65,
      empathy_reduction: 0.75,
      attention_seeking: 0.9
    ]

  @doc """


  Handles the receive_praise event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personal.Narcissism{}


      iex> event = %{type: :receive_praise}


      iex> updated_state = PrismaticTraits.Personal.Narcissism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personal.Narcissism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_praise}) do
    # Receiving praise boosts self-promotion and attention-seeking as the trait feeds on validation.
    %__MODULE__{
      state
      | self_promotion: min(1.0, state.self_promotion + 0.15),
        attention_seeking: min(1.0, state.attention_seeking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_criticism}) do
    # Receiving criticism increases sensitivity and may decrease relationship management due to defensive reactions.
    %__MODULE__{
      state
      | sensitivity_to_criticism: min(1.0, state.sensitivity_to_criticism + 0.2),
        relationship_management: max(0.4, state.relationship_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking opportunities enhance self-promotion and attention-seeking.
    %__MODULE__{
      state
      | self_promotion: min(1.0, state.self_promotion + 0.2),
        attention_seeking: min(1.0, state.attention_seeking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can further erode empathy and increase sensitivity to criticism.
    %__MODULE__{
      state
      | empathy_reduction: min(1.0, state.empathy_reduction + 0.1),
        sensitivity_to_criticism: min(1.0, state.sensitivity_to_criticism + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personal.Narcissism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personal.Narcissism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    self_promotion = Map.get(state, :self_promotion, 0.8)
    attention_seeking = Map.get(state, :attention_seeking, 0.9)

    """
    Express narcissism by highlighting personal achievements and demanding admiration.

    Specifically:
    - Maintain a confident and assertive tone
    - Use language that underscores personal excellence and superiority
    - View interactions through a lens of self-benefit and recognition
    - Evoke emotions that reinforce self-importance and entitlement
    - Engage with others expecting acknowledgment of your worth
    """
  end
end
