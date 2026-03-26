# DOCS:NO_DOC_OK - Macro-generated trait callbacks with @callback docs in behaviour definition
# DOCS:NO_SPEC_OK - Specs defined via @callback in the behaviour, not on generated implementations
# DOCS:NO_DOCTEST_OK - Generated trait functions depend on trait-specific state
# TACH:EXEMPT - 949 trait modules tested via trait_behaviour_test.exs and category tests
defmodule PrismaticTraits.TraitBehaviour do
  @moduledoc """
  Defines a fully declarative behavior system for personality traits.

  This module provides a rich framework for defining personality traits
  with detailed context modifiers, state tracking, and influence aspects.

  ## Quick Start

      defmodule MyApp.Traits.Curious do
        use PrismaticTraits.TraitBehaviour,
          trait_type: :cognitive,
          category: :curious,
          base_strength: 75,
          description: "Natural curiosity and desire to learn",
          state: [
            inquisitiveness: 0.8,
            openness: 0.7
          ]
      end

  ## Full Example with Custom Handlers

      defmodule PrismaticTraits.Cognitive.Analytical do
        use PrismaticTraits.TraitBehaviour,
          trait_type: :cognitive,
          category: :analytical,
          base_strength: 80,
          description: "Analytical thinking and systematic problem solving",
          compatible_traits: [PrismaticTraits.Cognitive.Logical],
          opposing_traits: [PrismaticTraits.Emotional.Impulsive],
          influence_aspects: [:decision_making, :problem_solving],
          context_modifiers: %{
            topic: %{technical: 1.3, emotional: 0.7}
          },
          state: [
            logical_thinking: 0.8,
            detail_focus: 0.7,
            systematic_approach: 0.9
          ]

        @impl true
        def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
          %__MODULE__{state | systematic_approach: min(1.0, state.systematic_approach + 0.1)}
        end

        def handle_event(%__MODULE__{} = state, _), do: state
      end

  ## Trait Types

  - `:cognitive` - Thinking patterns and mental processes
  - `:emotional` - Emotional responses and states
  - `:behavioral` - Action patterns and habits
  - `:motivational` - Drives and goals
  - `:interpersonal` - Social interaction styles
  - `:ethical` - Moral reasoning patterns
  - `:adaptive` - Flexibility and change responses
  - `:personality` - Core personality dimensions

  ## Callbacks

  ### Required (auto-generated with defaults)
  - `trait_type/0` - Returns the trait type atom
  - `category/0` - Returns the category atom
  - `name/0` - Returns human-readable name
  - `description/0` - Returns trait description
  - `base_strength/0` - Returns base strength (0-100)
  - `new_state/0` - Creates initial state struct
  - `handle_event/2` - Handles events that may modify state
  - `calculate_weight/2` - Calculates context-sensitive weight
  - `prompt_instructions/1` - Generates LLM prompt text

  ### Optional
  - `compatible_traits/0` - List of compatible trait modules
  - `opposing_traits/0` - List of opposing trait modules
  - `influence_aspects/0` - Areas this trait influences
  - `context_modifiers/0` - Context-based weight modifiers
  - `validate_state/1` - Custom state validation

  ## Protocol Support

  All trait state structs automatically implement:
  - `PrismaticTraits.Protocols.Expressible`
  - `PrismaticTraits.Protocols.Weighted`
  - `PrismaticTraits.Protocols.Introspectable`
  """

  @type trait_type ::
          :cognitive
          | :emotional
          | :behavioral
          | :motivational
          | :interpersonal
          | :ethical
          | :adaptive
          | :personality
          | :social
          | :spiritual
          | :creative
          | :resilience
          | atom()

  @type state :: map() | struct()
  @type context :: map()
  @type event :: map()
  @type validation_result :: :ok | {:error, String.t()}

  # Required callbacks
  @callback trait_type() :: trait_type()
  @callback category() :: atom()
  @callback name() :: String.t()
  @callback description() :: String.t()
  @callback base_strength() :: integer()
  @callback compatible_traits() :: [module()]
  @callback opposing_traits() :: [module()]
  @callback context_modifiers() :: map()
  @callback influence_aspects() :: [atom()]

  # State handling callbacks
  @callback new_state() :: state()
  @callback handle_event(state :: state(), event :: event()) :: state()
  @callback calculate_weight(state :: state(), context :: context()) :: float()
  @callback prompt_instructions(state :: state()) :: String.t()

  # Optional callbacks
  @callback validate_state(state :: state()) :: validation_result()
  @callback decay_state(state :: state(), elapsed_ms :: integer()) :: state()
  @callback merge_states(state_a :: state(), state_b :: state()) :: state()
  @callback state_diff(state_a :: state(), state_b :: state()) :: map()

  @optional_callbacks [
    validate_state: 1,
    decay_state: 2,
    merge_states: 2,
    state_diff: 2
  ]

  # Compile-time defaults
  @default_base_strength 50
  @default_description "A personality trait that influences behavior and cognition."
  @default_prompt_instructions """
  Consider the following aspects when applying this trait:
  - Impact on decision making
  - Effect on interaction style
  - Influence on behavioral patterns
  """

  @doc """
  Injects trait behaviour implementation into the using module.

  ## Options

  - `:trait_type` - (required) Atom representing the trait category
  - `:category` - (required) Specific category within the trait type
  - `:base_strength` - Integer 0-100, default 50
  - `:description` - Human-readable description
  - `:compatible_traits` - List of compatible trait modules
  - `:opposing_traits` - List of opposing trait modules
  - `:influence_aspects` - List of areas this trait influences
  - `:context_modifiers` - Map of context-based weight modifiers
  - `:prompt_instructions` - Custom LLM prompt instructions
  - `:state` - Keyword list of state fields with default values

  ## Examples

      iex> defmodule TestTrait do
      ...>   use PrismaticTraits.TraitBehaviour,
      ...>     trait_type: :cognitive,
      ...>     category: :test,
      ...>     base_strength: 70
      ...> end
      iex> TestTrait.trait_type()
      :cognitive
      iex> TestTrait.base_strength()
      70
  """
  defmacro __using__(opts \\ []) do
    quote bind_quoted: [
            opts: opts,
            default_base_strength: @default_base_strength,
            default_description: @default_description,
            default_prompt_instructions: @default_prompt_instructions
          ] do
      @behaviour PrismaticTraits.TraitBehaviour

      # Derive trait_type and category from module name if not provided
      # Module name pattern: PrismaticTraits.{TraitType}.{Category}
      {derived_trait_type, derived_category} =
        case Module.split(__MODULE__) do
          ["PrismaticTraits", type_str, category_str | _] ->
            # Safe: finite controlled set - trait types and categories are internal module naming conventions
            # NOTE: String.to_atom is correct here (not to_existing_atom) because these atoms
            # may not exist yet during fresh compilation of the trait modules themselves.
            type_atom = type_str |> Macro.underscore() |> String.to_atom()
            category_atom = category_str |> Macro.underscore() |> String.to_atom()
            {type_atom, category_atom}

          _ ->
            {:unknown, :unknown}
        end

      # Extract options with proper handling (use derived values as fallback)
      trait_type = Keyword.get(opts, :trait_type, derived_trait_type)
      category = Keyword.get(opts, :category, derived_category)
      base_strength = Keyword.get(opts, :base_strength, default_base_strength)
      description = Keyword.get(opts, :description, default_description)
      compatible_traits = Keyword.get(opts, :compatible_traits, [])
      opposing_traits = Keyword.get(opts, :opposing_traits, [])
      influence_aspects = Keyword.get(opts, :influence_aspects, [])
      prompt_instructions = Keyword.get(opts, :prompt_instructions, default_prompt_instructions)
      context_modifiers = Keyword.get(opts, :context_modifiers, %{})
      state_fields = Keyword.get(opts, :state, [])

      # Validate base_strength at compile time
      unless is_integer(base_strength) and base_strength >= 0 and base_strength <= 100 do
        raise CompileError,
          description:
            ":base_strength must be an integer between 0 and 100, got: #{inspect(base_strength)}"
      end

      # Define module attributes (persisted for introspection)
      Module.register_attribute(__MODULE__, :trait_type, persist: true)
      Module.register_attribute(__MODULE__, :category, persist: true)
      Module.register_attribute(__MODULE__, :base_strength, persist: true)
      Module.register_attribute(__MODULE__, :description, persist: true)
      Module.register_attribute(__MODULE__, :compatible_traits, persist: true)
      Module.register_attribute(__MODULE__, :opposing_traits, persist: true)
      Module.register_attribute(__MODULE__, :influence_aspects, persist: true)
      Module.register_attribute(__MODULE__, :prompt_instructions, persist: true)
      Module.register_attribute(__MODULE__, :context_modifiers, persist: true)
      Module.register_attribute(__MODULE__, :state_fields, persist: true)

      @trait_type trait_type
      @category category
      @base_strength base_strength
      @description description
      @compatible_traits compatible_traits
      @opposing_traits opposing_traits
      @influence_aspects influence_aspects
      @prompt_instructions prompt_instructions
      @context_modifiers context_modifiers
      @state_fields state_fields

      # Define struct if state fields are provided
      case @state_fields do
        [] -> :ok
        fields when is_list(fields) -> defstruct fields
      end

      # ========== Required Callbacks ==========

      @doc """
      Returns the trait type.

      ## Examples

          iex> #{__MODULE__}.trait_type()
          #{inspect(@trait_type)}
      """
      @impl true
      def trait_type, do: @trait_type

      @doc """
      Returns the trait category.

      ## Examples

          iex> #{__MODULE__}.category()
          #{inspect(@category)}
      """
      @impl true
      def category, do: @category

      @doc """
      Returns the human-readable trait name.

      ## Examples

          iex> #{__MODULE__}.name()
          "#{@category |> Atom.to_string() |> String.split("_") |> Enum.map(&String.capitalize/1) |> Enum.join(" ")}"
      """
      @impl true
      def name do
        @category
        |> Atom.to_string()
        |> String.split("_")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
      end

      @doc """
      Returns the trait description.
      """
      @impl true
      def description, do: @description

      @doc """
      Returns the base strength (0-100).

      ## Examples

          iex> #{__MODULE__}.base_strength()
          #{@base_strength}
      """
      @impl true
      def base_strength, do: @base_strength

      @doc """
      Returns list of compatible trait modules.
      """
      @impl true
      def compatible_traits, do: @compatible_traits

      @doc """
      Returns list of opposing trait modules.
      """
      @impl true
      def opposing_traits, do: @opposing_traits

      @doc """
      Returns context modifiers map.
      """
      @impl true
      def context_modifiers, do: @context_modifiers

      @doc """
      Returns list of influence aspects.
      """
      @impl true
      def influence_aspects, do: @influence_aspects

      @doc """
      Creates a new trait state.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> is_map(state) or is_struct(state)
          true
      """
      @impl true
      def new_state do
        case @state_fields do
          [] -> %{}
          fields when is_list(fields) -> struct!(__MODULE__, fields)
        end
      end

      @doc """
      Handles an event that may modify trait state.

      Override this in your module to handle specific events.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> new_state = #{__MODULE__}.handle_event(state, %{type: :test})
          iex> is_map(new_state) or is_struct(new_state)
          true
      """
      case @state_fields do
        [] ->
          @impl true
          def handle_event(state, _event), do: state

        fields when is_list(fields) ->
          @impl true
          def handle_event(%__MODULE__{} = state, _event), do: state
      end

      @doc """
      Calculates the context-sensitive weight of this trait.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> weight = #{__MODULE__}.calculate_weight(state, %{})
          iex> is_float(weight) and weight >= 0.0 and weight <= 2.0
          true
      """
      @impl true
      def calculate_weight(state, context) do
        base = @base_strength / 100.0

        # Apply context modifiers
        context_multiplier = apply_context_modifiers(@context_modifiers, context, 1.0)

        # Calculate state multiplier if state is a struct with fields
        state_multiplier =
          if is_struct(state) and map_size(state) > 0 do
            state
            |> Map.from_struct()
            |> Map.values()
            |> Enum.filter(&is_number/1)
            |> case do
              [] -> 1.0
              values -> Enum.sum(values) / length(values)
            end
          else
            1.0
          end

        base * context_multiplier * state_multiplier
      end

      @doc """
      Generates LLM prompt instructions based on current state.

      ## Examples

          iex> state = #{__MODULE__}.new_state()
          iex> instructions = #{__MODULE__}.prompt_instructions(state)
          iex> is_binary(instructions)
          true
      """
      @impl true
      def prompt_instructions(state) do
        if is_struct(state) and map_size(state) > 0 do
          state_description =
            state
            |> Map.from_struct()
            |> Enum.map_join("\n", fn {key, value} ->
              "- #{format_key(key)}: #{format_value(value)}"
            end)

          """
          #{@prompt_instructions}

          Current trait state:
          #{state_description}
          """
        else
          @prompt_instructions
        end
      end

      # ========== Introspection Functions ==========

      @doc """
      Returns module metadata for introspection.

      ## Examples

          iex> meta = #{__MODULE__}.__trait_info__()
          iex> is_map(meta)
          true

      """
      def __trait_info__ do
        %{
          trait_type: @trait_type,
          category: @category,
          base_strength: @base_strength,
          description: @description,
          compatible_traits: @compatible_traits,
          opposing_traits: @opposing_traits,
          influence_aspects: @influence_aspects,
          context_modifiers: @context_modifiers,
          state_fields: @state_fields
        }
      end

      @doc """
      Validates a state struct/map.
      """
      @impl true
      def validate_state(state) do
        case @state_fields do
          [] ->
            :ok

          fields when is_list(fields) and not is_struct(state, __MODULE__) ->
            {:error, "Expected #{__MODULE__} struct, got: #{inspect(state)}"}

          _ ->
            :ok
        end
      end

      # ========== Helper Functions ==========

      defp apply_context_modifiers(modifiers, context, base_multiplier) do
        Enum.reduce(context, base_multiplier, fn {key, value}, acc ->
          case get_in(modifiers, [key, value]) do
            nil -> acc
            mod when is_number(mod) -> acc * mod
          end
        end)
      end

      defp format_key(key) do
        key
        |> Atom.to_string()
        |> String.replace("_", " ")
        |> String.capitalize()
      end

      defp format_value(value) when is_float(value) do
        "#{Float.round(value * 100, 1)}%"
      end

      defp format_value(value), do: inspect(value)

      # Mark functions as overridable
      defoverridable trait_type: 0,
                     category: 0,
                     name: 0,
                     description: 0,
                     base_strength: 0,
                     compatible_traits: 0,
                     opposing_traits: 0,
                     context_modifiers: 0,
                     influence_aspects: 0,
                     new_state: 0,
                     handle_event: 2,
                     calculate_weight: 2,
                     prompt_instructions: 1,
                     validate_state: 1
    end
  end

  # ========== Module-Level Helper Functions ==========

  @doc """
  Checks if a module implements the TraitBehaviour.

  ## Examples

      iex> PrismaticTraits.TraitBehaviour.trait_module?(PrismaticTraits.Cognitive.Analytical)
      true

      iex> PrismaticTraits.TraitBehaviour.trait_module?(Enum)
      false
  """
  @spec trait_module?(module()) :: boolean()
  def trait_module?(module) when is_atom(module) do
    function_exported?(module, :trait_type, 0) and
      function_exported?(module, :category, 0) and
      function_exported?(module, :new_state, 0)
  end

  @doc """
  Returns all trait modules implementing this behaviour.

  Searches through loaded modules for those implementing TraitBehaviour.

  ## Examples

      iex> modules = PrismaticTraits.TraitBehaviour.all_trait_modules()
      iex> is_list(modules)
      true
  """
  @spec all_trait_modules() :: [module()]
  def all_trait_modules do
    :code.all_loaded()
    |> Enum.map(fn {module, _} -> module end)
    |> Enum.filter(&trait_module?/1)
  end

  @doc """
  Groups trait modules by their trait type.

  ## Examples

      iex> by_type = PrismaticTraits.TraitBehaviour.group_by_type()
      iex> is_map(by_type)
      true
  """
  @spec group_by_type() :: %{atom() => [module()]}
  def group_by_type do
    all_trait_modules()
    |> Enum.group_by(& &1.trait_type())
  end
end
