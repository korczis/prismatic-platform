defmodule PrismaticTraits.Manager do
  @moduledoc """
  Manages collections of personality traits and provides operations for
  trait composition, event processing, and system message generation.

  ## Usage

      alias PrismaticTraits.{Manager, Cognitive, Emotional}

      # Create a trait collection
      traits = Manager.new([
        {Cognitive.Analytical, Cognitive.Analytical.new_state()},
        {Emotional.Calm, %{serenity: 0.8, composure: 0.9}}
      ])

      # Process events
      updated = Manager.process_event(traits, %{type: :complex_problem})

      # Calculate trait weights for context
      weights = Manager.calculate_weights(traits, %{topic: :technical})

      # Generate system message
      message = Manager.to_system_message(traits, %{}, name: "Assistant")
  """

  @type trait_module :: module()
  @type trait_state :: map() | struct()
  @type trait_collection :: %{trait_module() => trait_state()}
  @type context :: map()
  @type event :: map()

  @doc """
  Creates a new trait collection from a list of trait tuples.

  ## Examples

      iex> Manager.new([{Cognitive.Analytical, Cognitive.Analytical.new_state()}])
      %{Cognitive.Analytical => %Cognitive.Analytical{...}}

      iex> Manager.new([{Emotional.Happy, %{joy: 0.8}}])
      %{Emotional.Happy => %{joy: 0.8}}
  """
  @spec new([{trait_module(), trait_state()}]) :: trait_collection()
  def new(traits) when is_list(traits) do
    Map.new(traits)
  end

  @doc """
  Adds a trait to the collection with optional custom state.

  ## Examples

      iex> alias PrismaticTraits.Manager
      iex> traits = Manager.new([])
      iex> updated = Manager.add_trait(traits, String, %{value: "test"})
      iex> Map.has_key?(updated, String)
      true
      iex> Map.get(updated, String)
      %{value: "test"}

  """
  @spec add_trait(trait_collection(), trait_module(), trait_state() | nil) :: trait_collection()
  def add_trait(traits, module, state \\ nil) do
    state = state || module.new_state()
    Map.put(traits, module, state)
  end

  @doc """
  Removes a trait from the collection.

  ## Examples

      iex> alias PrismaticTraits.Manager
      iex> traits = Manager.new([{String, %{value: "test"}}, {:atom, %{active: true}}])
      iex> updated = Manager.remove_trait(traits, String)
      iex> Map.has_key?(updated, String)
      false
      iex> Map.size(updated)
      1

  """
  @spec remove_trait(trait_collection(), trait_module()) :: trait_collection()
  def remove_trait(traits, module) do
    Map.delete(traits, module)
  end

  @doc """
  Updates a trait's state in the collection.
  """
  @spec update_trait(trait_collection(), trait_module(), trait_state()) :: trait_collection()
  def update_trait(traits, module, new_state) do
    if Map.has_key?(traits, module) do
      Map.put(traits, module, new_state)
    else
      traits
    end
  end

  @doc """
  Processes an event through all traits in the collection.

  Each trait's `handle_event/2` callback is invoked, potentially
  modifying trait states based on the event.

  ## Examples

      iex> Manager.process_event(traits, %{type: :received_compliment})
      %{...updated states...}
  """
  @spec process_event(trait_collection(), event()) :: trait_collection()
  def process_event(traits, event) do
    Map.new(traits, fn {module, state} ->
      {module, module.handle_event(state, event)}
    end)
  end

  @doc """
  Calculates the weight of each trait in the current context.

  Returns a map of trait modules to their calculated weights.
  """
  @spec calculate_weights(trait_collection(), context()) :: %{trait_module() => float()}
  def calculate_weights(traits, context) do
    Map.new(traits, fn {module, state} ->
      {module, module.calculate_weight(state, context)}
    end)
  end

  @doc """
  Generates a system message from the trait collection.

  ## Options

  - `:name` - Name of the assistant (default: "Assistant")
  - `:format` - Message format: `:default`, `:minimal`, `:detailed`, `:instructional`
  - `:include_weights` - Include trait weights in output (default: false)

  ## Examples

      iex> Manager.to_system_message(traits, %{topic: :science}, name: "ScienceBot")
      "You are ScienceBot with the following personality traits..."
  """
  @spec to_system_message(trait_collection(), context(), keyword()) :: String.t()
  def to_system_message(traits, context, opts \\ []) do
    name = Keyword.get(opts, :name, "Assistant")
    format = Keyword.get(opts, :format, :default)
    include_weights = Keyword.get(opts, :include_weights, false)

    weights = calculate_weights(traits, context)

    # Sort traits by weight
    sorted_traits =
      traits
      |> Enum.map(fn {module, state} -> {module, state, weights[module]} end)
      |> Enum.sort_by(fn {_, _, weight} -> -weight end)

    case format do
      :minimal ->
        build_minimal_message(name, sorted_traits)

      :detailed ->
        build_detailed_message(name, sorted_traits, context, include_weights)

      :instructional ->
        build_instructional_message(name, sorted_traits)

      _ ->
        build_default_message(name, sorted_traits, include_weights)
    end
  end

  @doc """
  Returns the dominant trait in the collection for a given context.

  The dominant trait is the one with the highest calculated weight.
  Returns a tuple of `{module, weight}` or `nil` if collection is empty.

  ## Examples

      iex> alias PrismaticTraits.Manager
      iex> traits = Manager.new([{String, %{value: "high"}}, {Integer, %{value: 1}}])
      iex> {module, _weight} = Manager.dominant_trait(traits, %{})
      iex> is_atom(module)
      true

  """
  @spec dominant_trait(trait_collection(), context()) :: {trait_module(), float()} | nil
  def dominant_trait(traits, _context) when map_size(traits) == 0, do: nil

  def dominant_trait(traits, context) do
    weights = calculate_weights(traits, context)

    {module, weight} =
      weights
      |> Enum.max_by(fn {_module, weight} -> weight end)

    {module, weight}
  end

  @doc """
  Returns traits compatible with a given trait.
  """
  @spec compatible_with(trait_collection(), trait_module()) :: [trait_module()]
  def compatible_with(traits, target_module) do
    target_compatible = target_module.compatible_traits()

    traits
    |> Map.keys()
    |> Enum.filter(fn module ->
      module in target_compatible or target_module in module.compatible_traits()
    end)
  end

  @doc """
   Returns traits opposing a given trait.Filters traits by type.
  """
  @spec filter_by_type(trait_collection(), atom()) :: trait_collection()
  def filter_by_type(traits, trait_type) do
    traits
    |> Enum.filter(fn {module, _state} -> module.trait_type() == trait_type end)
    |> Map.new()
  end

  @doc """
  Returns trait statistics for the collection.
  """
  @spec stats(trait_collection()) :: map()
  def stats(traits) do
    types =
      traits
      |> Enum.group_by(fn {module, _} -> module.trait_type() end)
      |> Map.new(fn {type, list} -> {type, length(list)} end)

    %{
      total_traits: map_size(traits),
      by_type: types,
      trait_modules: Map.keys(traits)
    }
  end

  # Private helpers

  defp build_minimal_message(name, sorted_traits) do
    trait_names =
      sorted_traits
      |> Enum.map(fn {module, _, _} -> module.name() end)
      |> Enum.join(", ")

    "You are #{name}. Your personality traits: #{trait_names}."
  end

  defp build_default_message(name, sorted_traits, include_weights) do
    trait_descriptions =
      sorted_traits
      |> Enum.map(fn {module, _state, weight} ->
        base = "- #{module.name()}: #{module.description()}"

        if include_weights do
          "#{base} (weight: #{Float.round(weight, 2)})"
        else
          base
        end
      end)
      |> Enum.join("\n")

    instructions =
      sorted_traits
      |> Enum.take(3)
      |> Enum.map(fn {module, state, _} -> module.prompt_instructions(state) end)
      |> Enum.join("\n\n")

    """
    You are #{name} with the following personality traits:

    #{trait_descriptions}

    Behavioral Guidelines:
    #{instructions}
    """
  end

  defp build_detailed_message(name, sorted_traits, context, include_weights) do
    context_str =
      context
      |> Enum.map(fn {k, v} -> "#{k}: #{v}" end)
      |> Enum.join(", ")

    trait_details =
      sorted_traits
      |> Enum.map(fn {module, state, weight} ->
        weight_str = if include_weights, do: " [#{Float.round(weight, 2)}]", else: ""

        """
        ### #{module.name()}#{weight_str}
        Type: #{module.trait_type()}
        Category: #{module.category()}
        Base Strength: #{module.base_strength()}%
        Description: #{module.description()}

        Current State:
        #{format_state(state)}

        Instructions:
        #{module.prompt_instructions(state)}
        """
      end)
      |> Enum.join("\n---\n")

    """
    # #{name} - Personality Profile

    Context: #{context_str}

    ## Active Traits

    #{trait_details}
    """
  end

  defp build_instructional_message(name, sorted_traits) do
    instructions =
      sorted_traits
      |> Enum.map(fn {module, state, _} ->
        "## #{module.name()}\n#{module.prompt_instructions(state)}"
      end)
      |> Enum.join("\n\n")

    """
    You are #{name}. Follow these behavioral instructions:

    #{instructions}
    """
  end

  defp format_state(state) when is_struct(state) do
    state
    |> Map.from_struct()
    |> Enum.map(fn {k, v} ->
      formatted_v = if is_float(v), do: "#{Float.round(v * 100, 1)}%", else: inspect(v)
      "  - #{k}: #{formatted_v}"
    end)
    |> Enum.join("\n")
  end

  defp format_state(state) when is_map(state) do
    state
    |> Enum.map(fn {k, v} ->
      formatted_v = if is_float(v), do: "#{Float.round(v * 100, 1)}%", else: inspect(v)
      "  - #{k}: #{formatted_v}"
    end)
    |> Enum.join("\n")
  end

  defp format_state(_), do: "  (no state)"
end
