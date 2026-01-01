defmodule PrismaticTraits.TraitBehaviour do
  @moduledoc """
  Defines a fully declarative behavior system for personality traits.

  This module provides a rich framework for defining personality traits
  with detailed context modifiers, state tracking, and influence aspects.

  ## Usage

  ```elixir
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
    def handle_event(state, %{type: :complex_problem}) do
      %__MODULE__{state | systematic_approach: min(1.0, state.systematic_approach + 0.1)}
    end

    def handle_event(state, _), do: state
  end
  ```

  ## Trait Types

  - `:cognitive` - Thinking patterns and mental processes
  - `:emotional` - Emotional responses and states
  - `:behavioral` - Action patterns and habits
  - `:motivational` - Drives and goals
  - `:interpersonal` - Social interaction styles
  - `:ethical` - Moral reasoning patterns
  - `:adaptive` - Flexibility and change responses
  - `:personality` - Core personality dimensions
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

  # Define the expected behaviour
  @callback trait_type() :: trait_type()
  @callback category() :: atom()
  @callback name() :: String.t()
  @callback description() :: String.t()
  @callback base_strength() :: integer()
  @callback compatible_traits() :: list(module())
  @callback opposing_traits() :: list(module())
  @callback context_modifiers() :: map()
  @callback influence_aspects() :: list(atom())

  # State handling
  @callback new_state() :: state()
  @callback handle_event(state :: state(), event :: event()) :: state()
  @callback calculate_weight(state :: state(), context :: context()) :: float()
  @callback prompt_instructions(state :: state()) :: String.t()

  # Define defaults
  @default_base_strength 50
  @default_description "A personality trait that influences behavior and cognition."
  @default_prompt_instructions """
  Consider the following aspects when applying this trait:
  - Impact on decision making
  - Effect on interaction style
  - Influence on behavioral patterns
  """

  defmacro __using__(opts \\ []) do
    quote bind_quoted: [
            opts: opts,
            default_base_strength: @default_base_strength,
            default_description: @default_description,
            default_prompt_instructions: @default_prompt_instructions
          ] do
      @behaviour PrismaticTraits.TraitBehaviour

      # Extract options with proper handling of complex data structures
      trait_type = Keyword.fetch!(opts, :trait_type)
      category = Keyword.fetch!(opts, :category)
      base_strength = Keyword.get(opts, :base_strength, default_base_strength)
      description = Keyword.get(opts, :description, default_description)
      compatible_traits = Keyword.get(opts, :compatible_traits, [])
      opposing_traits = Keyword.get(opts, :opposing_traits, [])
      influence_aspects = Keyword.get(opts, :influence_aspects, [])
      prompt_instructions = Keyword.get(opts, :prompt_instructions, default_prompt_instructions)
      context_modifiers = Keyword.get(opts, :context_modifiers, %{})
      state_fields = Keyword.get(opts, :state, [])

      # Define module attributes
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

      # Assign attributes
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

      # Define the struct for state if state fields are provided
      if @state_fields != [] do
        defstruct @state_fields
      end

      # Implement the required functions
      @impl true
      def trait_type, do: @trait_type

      @impl true
      def category, do: @category

      @impl true
      def name do
        @category
        |> Atom.to_string()
        |> String.split("_")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
      end

      @impl true
      def description, do: @description

      @impl true
      def base_strength, do: @base_strength

      @impl true
      def compatible_traits, do: @compatible_traits

      @impl true
      def opposing_traits, do: @opposing_traits

      @impl true
      def context_modifiers, do: @context_modifiers

      @impl true
      def influence_aspects, do: @influence_aspects

      @impl true
      def new_state do
        if @state_fields != [] do
          struct!(__MODULE__, @state_fields)
        else
          %{}
        end
      end

      @impl true
      def handle_event(state, _event), do: state

      @impl true
      def calculate_weight(state, context) do
        base = @base_strength / 100.0

        # Apply context modifiers
        context_multiplier = apply_context_modifiers(@context_modifiers, context, 1.0)

        # Calculate state multiplier if state is a struct with fields
        state_multiplier =
          if is_struct(state) and map_size(state) > 0 do
            # Average the values in the state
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

        # Return the calculated weight
        base * context_multiplier * state_multiplier
      end

      @impl true
      def prompt_instructions(state) do
        if is_struct(state) and map_size(state) > 0 do
          # Generate dynamic instructions based on state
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

      # Helper for applying context modifiers
      defp apply_context_modifiers(modifiers, context, base_multiplier) do
        Enum.reduce(context, base_multiplier, fn {key, value}, acc ->
          case get_in(modifiers, [key, value]) do
            nil -> acc
            mod when is_number(mod) -> acc * mod
          end
        end)
      end

      # Format helpers for state display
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
                     prompt_instructions: 1
    end
  end
end
