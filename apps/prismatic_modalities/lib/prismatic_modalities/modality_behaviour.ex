defmodule PrismaticModalities.ModalityBehaviour do
  @moduledoc """
  Behaviour definition for all modality modules.

  Each modality represents an observable behavioral dimension that is
  driven by underlying psychological traits. Modalities translate
  scalar trait scores into specific behavioral expressions.

  ## Quick Start

      defmodule MyApp.Modalities.SpeakingPace do
        use PrismaticModalities.ModalityBehaviour,
          category: :verbal_communication,
          driving_traits: [:extraversion, :energy_level]

        @impl true
        def name, do: "Speaking Pace"

        @impl true
        def description, do: "Speed and rhythm of verbal communication"

        @impl true
        def translate_traits(trait_profile, context) do
          calculate_weighted_traits(trait_profile)
          |> apply_context_modifier(context)
        end
      end

  ## Full Example

      defmodule PrismaticModalities.VerbalCommunication.VocabularyComplexity do
        use PrismaticModalities.ModalityBehaviour,
          category: :verbal_communication,
          driving_traits: [:analytical_rigor, :verbal_fluency, :education_level],
          trait_weights: %{
            analytical_rigor: 0.4,
            verbal_fluency: 0.3,
            education_level: 0.3
          },
          context_modifiers: %{
            formal: 1.2,
            casual: 0.8,
            technical: 1.3
          }

        @impl true
        def name, do: "Vocabulary Complexity"

        @impl true
        def description do
          "Word sophistication and technical language use in verbal expression"
        end

        @impl true
        def translate_traits(trait_profile, context) do
          base_level = calculate_weighted_traits(trait_profile)
          apply_context_modifier(base_level, context)
        end
      end

  ## Callbacks

  ### Required
  - `name/0` - Human-readable modality name
  - `category/0` - Category this modality belongs to
  - `description/0` - Detailed description of the behavioral dimension
  - `driving_traits/0` - List of traits that influence this modality
  - `translate_traits/2` - Translate trait profile to expression level

  ### Optional (with defaults)
  - `new_state/0` - Initialize modality state
  - `express/2` - Generate behavioral expression for a situation
  - `trait_weights/0` - Weight coefficients for driving traits
  - `context_modifiers/0` - Context-sensitive behavior modifications
  - `compatible_modalities/0` - Modalities that synergize
  - `opposing_modalities/0` - Modalities that may conflict

  ## Expression Levels

  Expression levels are floats between 0.0 and 1.0:
  - `0.0 - 0.3` - Low expression (muted behavior)
  - `0.3 - 0.7` - Moderate expression (balanced)
  - `0.7 - 1.0` - High expression (pronounced behavior)
  """

  @type state :: map()
  @type trait_profile :: %{atom() => float()}
  @type context :: map()
  @type expression_level :: float()
  @type behavioral_expression :: map()

  # Required callbacks
  @doc "Returns the human-readable name of this modality"
  @callback name() :: String.t()

  @doc "Returns the category this modality belongs to"
  @callback category() :: atom()

  @doc "Returns a detailed description of this behavioral dimension"
  @callback description() :: String.t()

  @doc "Returns the list of traits that drive this modality"
  @callback driving_traits() :: [atom()]

  @doc "Translates a trait profile to an expression level (0.0-1.0)"
  @callback translate_traits(trait_profile(), context()) :: expression_level()

  # Optional callbacks
  @doc "Initializes a new modality state"
  @callback new_state() :: state()

  @doc "Generates a behavioral expression for a given situation"
  @callback express(state(), context()) :: behavioral_expression()

  @doc "Returns weight coefficients for driving traits (optional)"
  @callback trait_weights() :: %{atom() => float()}

  @doc "Returns context-sensitive behavior modifications (optional)"
  @callback context_modifiers() :: %{atom() => float()}

  @doc "Returns modalities that synergize with this one (optional)"
  @callback compatible_modalities() :: [atom()]

  @doc "Returns modalities that may conflict (optional)"
  @callback opposing_modalities() :: [atom()]

  @doc "Validates a trait profile for this modality"
  @callback validate_profile(trait_profile()) :: :ok | {:error, String.t()}

  @optional_callbacks [
    new_state: 0,
    express: 2,
    trait_weights: 0,
    context_modifiers: 0,
    compatible_modalities: 0,
    opposing_modalities: 0,
    validate_profile: 1
  ]

  @doc """
  Uses this behaviour in a modality module.

  Provides default implementations and helper functions.

  ## Options

  - `:category` - (required) The category this modality belongs to
  - `:driving_traits` - (required) List of traits influencing this modality
  - `:trait_weights` - Map of trait => weight (default: equal weights)
  - `:context_modifiers` - Map of context => modifier (default: neutral)
  - `:compatible_modalities` - List of compatible modalities
  - `:opposing_modalities` - List of opposing modalities

  ## Examples

      iex> defmodule TestModality do
      ...>   use PrismaticModalities.ModalityBehaviour,
      ...>     category: :test,
      ...>     driving_traits: [:trait_a, :trait_b]
      ...>
      ...>   @impl true
      ...>   def name, do: "Test"
      ...>   @impl true
      ...>   def description, do: "A test modality"
      ...>   @impl true
      ...>   def translate_traits(profile, ctx), do: calculate_weighted_traits(profile) |> apply_context_modifier(ctx)
      ...> end
      iex> TestModality.category()
      :test
      iex> TestModality.driving_traits()
      [:trait_a, :trait_b]
  """
  defmacro __using__(opts \\ []) do
    quote bind_quoted: [opts: opts] do
      @behaviour PrismaticModalities.ModalityBehaviour

      # Extract and validate options
      @modality_category Keyword.get(opts, :category)
      @modality_driving_traits Keyword.get(opts, :driving_traits, [])
      @modality_trait_weights Keyword.get(opts, :trait_weights, %{})
      @modality_context_modifiers Keyword.get(opts, :context_modifiers, %{
        formal: 1.0,
        casual: 1.0,
        professional: 1.0,
        social: 1.0,
        stressful: 1.0
      })
      @modality_compatible Keyword.get(opts, :compatible_modalities, [])
      @modality_opposing Keyword.get(opts, :opposing_modalities, [])

      # Compile-time validation (warning only, not error)
      if @modality_category == nil do
        IO.warn("Missing :category option in use PrismaticModalities.ModalityBehaviour")
      end

      # ========== Optional Callbacks with Defaults ==========

      @doc """
      Returns the modality category.

      ## Examples

          iex> #{__MODULE__}.category()
          #{inspect(@modality_category)}
      """
      @impl true
      def category, do: @modality_category

      @doc """
      Returns the list of traits driving this modality.

      ## Examples

          iex> #{__MODULE__}.driving_traits()
          #{inspect(@modality_driving_traits)}
      """
      @impl true
      def driving_traits, do: @modality_driving_traits

      @doc """
      Creates a new modality state.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> is_map(state)
          true
          iex> Map.has_key?(state, :expression_level)
          true
      """
      @impl true
      def new_state do
        %{
          expression_level: 0.5,
          activation_count: 0,
          last_expressed: nil,
          history: []
        }
      end

      @doc """
      Returns trait weight coefficients.

      If no custom weights are provided, returns equal weights
      for all driving traits.

      ## Examples

          iex> weights = #{__MODULE__}.trait_weights()
          iex> is_map(weights)
          true
      """
      @impl true
      def trait_weights do
        if map_size(@modality_trait_weights) > 0 do
          @modality_trait_weights
        else
          # Equal weights for all driving traits
          count = length(@modality_driving_traits)
          weight = if count > 0, do: 1.0 / count, else: 0.0

          @modality_driving_traits
          |> Enum.map(&{&1, weight})
          |> Enum.into(%{})
        end
      end

      @doc """
      Returns context modifiers.

      ## Examples

          iex> mods = #{__MODULE__}.context_modifiers()
          iex> is_map(mods)
          true
      """
      @impl true
      def context_modifiers, do: @modality_context_modifiers

      @doc """
      Returns compatible modalities.
      """
      @impl true
      def compatible_modalities, do: @modality_compatible

      @doc """
      Returns opposing modalities.
      """
      @impl true
      def opposing_modalities, do: @modality_opposing

      @doc """
      Generates a behavioral expression for the given context.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> expression = #{__MODULE__}.express(state, %{type: :casual})
          iex> Map.has_key?(expression, :modality)
          true
          iex> Map.has_key?(expression, :level)
          true
      """
      @impl true
      def express(state, context) do
        %{
          modality: name(),
          category: category(),
          level: Map.get(state, :expression_level, 0.5),
          context: context,
          timestamp: DateTime.utc_now()
        }
      end

      @doc """
      Validates a trait profile for this modality.

      ## Examples

          iex> #{__MODULE__}.validate_profile(%{trait_a: 0.5})
          :ok

          iex> #{__MODULE__}.validate_profile(%{trait_a: 1.5})
          {:error, "trait_a must be between 0.0 and 1.0"}
      """
      @impl true
      def validate_profile(trait_profile) do
        invalid =
          trait_profile
          |> Enum.filter(fn {_k, v} ->
            not (is_number(v) and v >= 0.0 and v <= 1.0)
          end)

        case invalid do
          [] -> :ok
          [{key, _} | _] -> {:error, "#{key} must be between 0.0 and 1.0"}
        end
      end

      # ========== Introspection ==========

      @doc """
      Returns modality metadata for introspection.

      ## Examples

          iex> info = #{__MODULE__}.__modality_info__()
          iex> info.category
          #{inspect(@modality_category)}
      """
      def __modality_info__ do
        %{
          module: __MODULE__,
          category: @modality_category,
          driving_traits: @modality_driving_traits,
          trait_weights: trait_weights(),
          context_modifiers: @modality_context_modifiers,
          compatible: @modality_compatible,
          opposing: @modality_opposing
        }
      end

      # ========== Helper Functions ==========

      @doc """
      Applies context modifier to base expression level.

      Clamps result to [0.0, 1.0] range.

      ## Examples

          iex> #{__MODULE__}.apply_context_modifier(0.5, %{type: :formal})
          # Returns modified value between 0.0 and 1.0
      """
      def apply_context_modifier(base_level, context) do
        context_type = Map.get(context, :type, :neutral)
        modifier = Map.get(context_modifiers(), context_type, 1.0)
        min(1.0, max(0.0, base_level * modifier))
      end

      @doc """
      Calculates weighted contribution from trait profile.

      ## Examples

          iex> #{__MODULE__}.calculate_weighted_traits(%{trait_a: 0.8, trait_b: 0.6})
          # Returns weighted average based on trait_weights()
      """
      def calculate_weighted_traits(trait_profile) do
        weights = trait_weights()

        driving_traits()
        |> Enum.reduce(0.0, fn trait, acc ->
          trait_value = Map.get(trait_profile, trait, 0.5)
          weight = Map.get(weights, trait, 0.0)
          acc + trait_value * weight
        end)
      end

      # Make functions overridable
      defoverridable [
        category: 0,
        driving_traits: 0,
        new_state: 0,
        trait_weights: 0,
        context_modifiers: 0,
        compatible_modalities: 0,
        opposing_modalities: 0,
        express: 2,
        validate_profile: 1,
        apply_context_modifier: 2,
        calculate_weighted_traits: 1
      ]
    end
  end

  # ========== Module-Level Functions ==========

  @doc """
  Checks if a module implements the ModalityBehaviour.

  ## Examples

      iex> PrismaticModalities.ModalityBehaviour.modality_module?(PrismaticModalities.VerbalCommunication.VocabularyComplexity)
      true

      iex> PrismaticModalities.ModalityBehaviour.modality_module?(Enum)
      false
  """
  @spec modality_module?(module()) :: boolean()
  def modality_module?(module) when is_atom(module) do
    function_exported?(module, :name, 0) and
      function_exported?(module, :category, 0) and
      function_exported?(module, :driving_traits, 0) and
      function_exported?(module, :translate_traits, 2)
  end

  @doc """
  Returns all modality modules implementing this behaviour.

  ## Examples

      iex> modules = PrismaticModalities.ModalityBehaviour.all_modality_modules()
      iex> is_list(modules)
      true
  """
  @spec all_modality_modules() :: [module()]
  def all_modality_modules do
    :code.all_loaded()
    |> Enum.map(fn {module, _} -> module end)
    |> Enum.filter(&modality_module?/1)
  end

  @doc """
  Groups modality modules by their category.

  ## Examples

      iex> by_category = PrismaticModalities.ModalityBehaviour.group_by_category()
      iex> is_map(by_category)
      true
  """
  @spec group_by_category() :: %{atom() => [module()]}
  def group_by_category do
    all_modality_modules()
    |> Enum.group_by(& &1.category())
  end

  @doc """
  Calculates expression level across multiple modalities.

  ## Examples

      iex> modules = [ModA, ModB]
      iex> profile = %{trait_a: 0.8}
      iex> PrismaticModalities.ModalityBehaviour.batch_translate(modules, profile, %{})
      %{ModA => 0.75, ModB => 0.65}
  """
  @spec batch_translate([module()], trait_profile(), context()) :: %{module() => expression_level()}
  def batch_translate(modules, trait_profile, context) do
    modules
    |> Enum.map(fn module ->
      {module, module.translate_traits(trait_profile, context)}
    end)
    |> Enum.into(%{})
  end
end
