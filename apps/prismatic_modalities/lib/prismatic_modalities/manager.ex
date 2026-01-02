defmodule PrismaticModalities.Manager do
  @moduledoc """
  Manager for modality collections and trait-to-behavior translation.

  Provides functionality for:
  - Creating and managing modality collections
  - Translating trait profiles to behavioral expressions
  - Generating situation-appropriate behaviors
  - Tracking behavioral consistency over time
  """

  @type modality_collection :: %{module() => map()}
  @type trait_profile :: map()
  @type context :: map()

  @doc """
  Creates a new modality collection from a list of modality modules.
  """
  @spec new([module()] | [{module(), map()}]) :: modality_collection()
  @doc """
  Executes new.

    iex> PrismaticModalities.Manager.new(arg_1)
    result

    iex> PrismaticModalities.Manager.new(arg_2)
    result

    iex> PrismaticModalities.Manager.new(arg_3)
    result
  """
  def new(modalities \\ []) do
    modalities
    |> Enum.map(fn
      {module, state} -> {module, state}
      module -> {module, module.new_state()}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Creates a modality collection from a trait profile.

  Selects and initializes modalities based on trait strengths.
  """
  @spec from_traits(trait_profile(), context()) :: modality_collection()
  @doc """
  Creates from traits given trait profile.

    iex> PrismaticModalities.Manager.from_traits(arg_1, arg_1)
    created_value

    iex> PrismaticModalities.Manager.from_traits(arg_2, arg_2)
    created_value

    iex> PrismaticModalities.Manager.from_traits(arg_3, arg_3)
    created_value
  """
  def from_traits(trait_profile, context \\ %{}) do
    PrismaticModalities.all()
    |> Enum.map(fn modality_module ->
      expression_level = modality_module.translate_traits(trait_profile, context)
      state = Map.put(modality_module.new_state(), :expression_level, expression_level)
      {modality_module, state}
    end)
    |> Enum.filter(fn {_module, state} ->
      # Include modalities with significant expression (> 0.3)
      state.expression_level > 0.3
    end)
    |> Enum.into(%{})
  end

  @doc """
  Adds a modality to the collection.
  """
  @spec add_modality(modality_collection(), module()) :: modality_collection()
  @doc """
  Adds modality given collection and given modality module.

    iex> PrismaticModalities.Manager.add_modality(arg_1, arg_1)
    result

    iex> PrismaticModalities.Manager.add_modality(arg_2, arg_2)
    result

    iex> PrismaticModalities.Manager.add_modality(arg_3, arg_3)
    result
  """
  def add_modality(collection, modality_module) do
    state = modality_module.new_state()
    Map.put(collection, modality_module, state)
  end

  @doc """
  Removes a modality from the collection.
  """
  @spec remove_modality(modality_collection(), module()) :: modality_collection()
  @doc """
  Removes modality given collection and given modality module.

    iex> PrismaticModalities.Manager.remove_modality(arg_1, arg_1)
    result

    iex> PrismaticModalities.Manager.remove_modality(arg_2, arg_2)
    result

    iex> PrismaticModalities.Manager.remove_modality(arg_3, arg_3)
    result
  """
  def remove_modality(collection, modality_module) do
    Map.delete(collection, modality_module)
  end

  @doc """
  Updates modality expressions based on a trait profile.
  """
  @spec update_from_traits(modality_collection(), trait_profile(), context()) :: modality_collection()
  @doc """
  Updates from traits given collection and given trait profile.

    iex> PrismaticModalities.Manager.update_from_traits(arg_1, arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticModalities.Manager.update_from_traits(arg_2, arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticModalities.Manager.update_from_traits(arg_3, arg_3, arg_3)
    {:ok, updated}
  """
  def update_from_traits(collection, trait_profile, context \\ %{}) do
    collection
    |> Enum.map(fn {modality_module, state} ->
      expression_level = modality_module.translate_traits(trait_profile, context)
      updated_state = Map.put(state, :expression_level, expression_level)
      {modality_module, updated_state}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Generates behavioral expressions for a given situation.
  """
  @spec express(modality_collection(), context()) :: [map()]
  @doc """
  Executes express.

    iex> PrismaticModalities.Manager.express(arg_1, arg_1)
    result

    iex> PrismaticModalities.Manager.express(arg_2, arg_2)
    result

    iex> PrismaticModalities.Manager.express(arg_3, arg_3)
    result
  """
  def express(collection, context) do
    collection
    |> Enum.map(fn {modality_module, state} ->
      modality_module.express(state, context)
    end)
    |> Enum.sort_by(& &1.level, :desc)
  end

  @doc """
  Gets the dominant modality in the collection.
  """
  @spec dominant_modality(modality_collection()) :: {module(), float()} | nil
  @doc """
  Executes dominant modality.

    iex> PrismaticModalities.Manager.dominant_modality(arg_1)
    result

    iex> PrismaticModalities.Manager.dominant_modality(arg_2)
    result

    iex> PrismaticModalities.Manager.dominant_modality(arg_3)
    result
  """
  def dominant_modality(collection) when collection == %{}, do: nil

  def dominant_modality(collection) do
    collection
    |> Enum.max_by(fn {_module, state} -> Map.get(state, :expression_level, 0) end)
    |> then(fn {module, state} -> {module, Map.get(state, :expression_level, 0)} end)
  end

  @doc """
  Gets modalities by category.
  """
  @spec by_category(modality_collection(), atom()) :: modality_collection()
  @doc """
  Executes by category.

    iex> PrismaticModalities.Manager.by_category(arg_1, arg_1)
    result

    iex> PrismaticModalities.Manager.by_category(arg_2, arg_2)
    result

    iex> PrismaticModalities.Manager.by_category(arg_3, arg_3)
    result
  """
  def by_category(collection, category) do
    collection
    |> Enum.filter(fn {module, _state} -> module.category() == category end)
    |> Enum.into(%{})
  end

  @doc """
  Calculates behavioral profile from modality collection.
  """
  @spec behavioral_profile(modality_collection()) :: map()
  @doc """
  Executes behavioral profile.

    iex> PrismaticModalities.Manager.behavioral_profile(arg_1)
    result

    iex> PrismaticModalities.Manager.behavioral_profile(arg_2)
    result

    iex> PrismaticModalities.Manager.behavioral_profile(arg_3)
    result
  """
  def behavioral_profile(collection) do
    categories = [
      :verbal_communication,
      :nonverbal_communication,
      :cognitive_expression,
      :emotional_expression,
      :social_interaction,
      :task_achievement,
      :learning_knowledge,
      :stress_coping,
      :adaptation_change,
      :creative_expressive
    ]

    categories
    |> Enum.map(fn category ->
      category_modalities = by_category(collection, category)
      avg_expression = if category_modalities != %{} do
        values = Enum.map(category_modalities, fn {_m, s} -> Map.get(s, :expression_level, 0) end)
        Enum.sum(values) / length(values)
      else
        0.0
      end
      {category, Float.round(avg_expression, 3)}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Generates a behavioral description for LLM system messages.
  """
  @spec to_behavioral_prompt(modality_collection(), keyword()) :: String.t()
  @doc """
  Converts to behavioral prompt given collection.

    iex> PrismaticModalities.Manager.to_behavioral_prompt(arg_1, arg_1)
    converted_value

    iex> PrismaticModalities.Manager.to_behavioral_prompt(arg_2, arg_2)
    converted_value

    iex> PrismaticModalities.Manager.to_behavioral_prompt(arg_3, arg_3)
    converted_value
  """
  def to_behavioral_prompt(collection, opts \\ []) do
    name = Keyword.get(opts, :name, "Agent")
    format = Keyword.get(opts, :format, :detailed)

    top_modalities = collection
    |> Enum.sort_by(fn {_m, s} -> Map.get(s, :expression_level, 0) end, :desc)
    |> Enum.take(5)

    case format do
      :minimal ->
        modality_names = top_modalities
        |> Enum.map(fn {m, _s} -> m.name() end)
        |> Enum.join(", ")

        "#{name} demonstrates these behavioral tendencies: #{modality_names}."

      :detailed ->
        modality_descriptions = top_modalities
        |> Enum.map(fn {m, s} ->
          level = Map.get(s, :expression_level, 0)
          intensity = cond do
            level > 0.8 -> "strongly"
            level > 0.6 -> "moderately"
            true -> "mildly"
          end
          "#{intensity} #{String.downcase(m.name())}"
        end)
        |> Enum.join("; ")

        profile = behavioral_profile(collection)
        dominant_cat = profile
        |> Enum.max_by(fn {_k, v} -> v end)
        |> elem(0)
        |> to_string()
        |> String.replace("_", " ")

        """
        #{name}'s Behavioral Profile:
        - Primary mode: #{dominant_cat}
        - Key behaviors: #{modality_descriptions}
        - Express behaviors naturally in responses based on this profile.
        """
    end
  end

  @doc """
  Returns statistics about the modality collection.
  """
  @spec stats(modality_collection()) :: map()
  @doc """
  Executes stats.

    iex> PrismaticModalities.Manager.stats(arg_1)
    result

    iex> PrismaticModalities.Manager.stats(arg_2)
    result

    iex> PrismaticModalities.Manager.stats(arg_3)
    result
  """
  def stats(collection) do
    by_cat = collection
    |> Enum.group_by(fn {m, _s} -> m.category() end)
    |> Enum.map(fn {cat, items} -> {cat, length(items)} end)
    |> Enum.into(%{})

    avg_expression = if collection != %{} do
      values = Enum.map(collection, fn {_m, s} -> Map.get(s, :expression_level, 0) end)
      (Enum.sum(values) / length(values)) |> Float.round(3)
    else
      0.0
    end

    %{
      total_modalities: map_size(collection),
      by_category: by_cat,
      average_expression: avg_expression,
      dominant: dominant_modality(collection)
    }
  end
end
