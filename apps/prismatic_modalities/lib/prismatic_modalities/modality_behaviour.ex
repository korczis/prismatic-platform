defmodule PrismaticModalities.ModalityBehaviour do
  @moduledoc """
  Behaviour definition for all modality modules.

  Each modality represents an observable behavioral dimension that is
  driven by underlying psychological traits. Modalities translate
  scalar trait scores into specific behavioral expressions.

  ## Required Callbacks

  - `name/0` - Human-readable modality name
  - `category/0` - Category this modality belongs to
  - `description/0` - Detailed description of the behavioral dimension
  - `new_state/0` - Initialize modality state
  - `translate_traits/2` - Translate trait profile to expression level
  - `express/2` - Generate behavioral expression for a situation
  - `driving_traits/0` - List of traits that influence this modality

  ## Optional Callbacks

  - `trait_weights/0` - Weight coefficients for driving traits
  - `context_modifiers/0` - Context-sensitive behavior modifications
  - `compatible_modalities/0` - Modalities that synergize with this one
  - `opposing_modalities/0` - Modalities that may conflict

  ## Example Implementation

      defmodule PrismaticModalities.VerbalCommunication.VocabularyComplexity do
        use PrismaticModalities.ModalityBehaviour

        @impl true
        def name, do: "Vocabulary Complexity"

        @impl true
        def category, do: :verbal_communication

        @impl true
        def description do
          "Word sophistication and technical language use in verbal expression"
        end

        @impl true
        def driving_traits do
          [:analytical_rigor, :verbal_fluency, :education_level, :curiosity]
        end

        @impl true
        def translate_traits(trait_profile, context) do
          # Calculate expression level from trait scores
          analytical = Map.get(trait_profile, :analytical_rigor, 0.5)
          verbal = Map.get(trait_profile, :verbal_fluency, 0.5)
          education = Map.get(trait_profile, :education_level, 0.5)

          base_level = (analytical * 0.4 + verbal * 0.3 + education * 0.3)
          apply_context_modifier(base_level, context)
        end
      end
  """

  @type state :: map()
  @type trait_profile :: map()
  @type context :: map()
  @type expression_level :: float()
  @type behavioral_expression :: map()

  @doc "Returns the human-readable name of this modality"
  @callback name() :: String.t()

  @doc "Returns the category this modality belongs to"
  @callback category() :: atom()

  @doc "Returns a detailed description of this behavioral dimension"
  @callback description() :: String.t()

  @doc "Initializes a new modality state"
  @callback new_state() :: state()

  @doc "Translates a trait profile to an expression level (0.0-1.0)"
  @callback translate_traits(trait_profile(), context()) :: expression_level()

  @doc "Generates a behavioral expression for a given situation"
  @callback express(state(), context()) :: behavioral_expression()

  @doc "Returns the list of traits that drive this modality"
  @callback driving_traits() :: [atom()]

  @optional_callbacks [
    trait_weights: 0,
    context_modifiers: 0,
    compatible_modalities: 0,
    opposing_modalities: 0
  ]

  @doc "Returns weight coefficients for driving traits (optional)"
  @callback trait_weights() :: map()

  @doc "Returns context-sensitive behavior modifications (optional)"
  @callback context_modifiers() :: map()

  @doc "Returns modalities that synergize with this one (optional)"
  @callback compatible_modalities() :: [atom()]

  @doc "Returns modalities that may conflict (optional)"
  @callback opposing_modalities() :: [atom()]

  @doc """
  Uses this behaviour in a modality module.

  Provides default implementations and helper functions.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticModalities.ModalityBehaviour

      @doc false
      def new_state do
        %{
          expression_level: 0.5,
          activation_count: 0,
          last_expressed: nil,
          history: []
        }
      end

      @doc false
      def trait_weights do
        driving_traits()
        |> Enum.map(&{&1, 1.0 / length(driving_traits())})
        |> Enum.into(%{})
      end

      @doc false
      def context_modifiers do
        %{
          formal: 1.0,
          casual: 1.0,
          professional: 1.0,
          social: 1.0,
          stressful: 1.0
        }
      end

      @doc false
      def compatible_modalities, do: []

      @doc false
      def opposing_modalities, do: []

      @doc false
      def express(state, context) do
        %{
          modality: name(),
          category: category(),
          level: Map.get(state, :expression_level, 0.5),
          context: context,
          timestamp: DateTime.utc_now()
        }
      end

      # Helper function to apply context modifiers
      defp apply_context_modifier(base_level, context) do
        context_type = Map.get(context, :type, :neutral)
        modifier = Map.get(context_modifiers(), context_type, 1.0)
        min(1.0, max(0.0, base_level * modifier))
      end

      # Helper to calculate weighted trait contribution
      defp calculate_weighted_traits(trait_profile) do
        weights = trait_weights()

        driving_traits()
        |> Enum.reduce(0.0, fn trait, acc ->
          trait_value = Map.get(trait_profile, trait, 0.5)
          weight = Map.get(weights, trait, 0.0)
          acc + trait_value * weight
        end)
      end

      defoverridable [
        new_state: 0,
        trait_weights: 0,
        context_modifiers: 0,
        compatible_modalities: 0,
        opposing_modalities: 0,
        express: 2
      ]
    end
  end
end
