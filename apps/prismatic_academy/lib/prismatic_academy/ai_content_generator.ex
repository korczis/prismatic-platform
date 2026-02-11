defmodule PrismaticAcademy.AIContentGenerator do
  @moduledoc """
  AI-powered content generator for dynamic learning content.

  Generates contextual, level-appropriate learning materials based on
  target type, user proficiency, and requested format. Uses template-based
  generation with smart content assembly for sub-500ms response times.

  ## Generation Strategy

  Content is assembled through a 3-phase pipeline:

  1. **Template Selection** - Choose format-specific template (tutorial, reference, etc.)
  2. **Content Assembly** - Fill template sections using type-specific generators
  3. **Level Calibration** - Adjust complexity, vocabulary, and depth for user level

  ## Supported Formats

  - `:tutorial` - Step-by-step learning guide with exercises
  - `:reference` - Comprehensive technical reference
  - `:interactive` - Hands-on exercises with validation criteria
  - `:quick_start` - Minimal fast-path to productive use

  ## Caching

  Generated content is cached in ETS with configurable TTL (default 30 minutes).
  Cache keys combine target type, slug, user level, and format.
  """

  alias PrismaticAcademy.LearnTarget
  alias PrismaticAcademy.AIContentGenerator.{ContentCache, TemplateEngine, TypeStrategy}

  @type user_level :: :beginner | :intermediate | :advanced
  @type content_format :: :tutorial | :reference | :interactive | :quick_start

  @type generated_content :: %{
          title: String.t(),
          content: String.t(),
          metadata: %{
            target_type: LearnTarget.target_type(),
            slug: String.t(),
            user_level: user_level(),
            format: content_format(),
            generated_at: DateTime.t(),
            generation_time_ms: non_neg_integer(),
            word_count: non_neg_integer(),
            section_count: non_neg_integer(),
            cache_hit: boolean()
          }
        }

  @type example_set :: %{
          examples: [%{title: String.t(), code: String.t(), explanation: String.t()}],
          complexity_level: user_level(),
          target_type: LearnTarget.target_type(),
          total_examples: non_neg_integer()
        }

  @type learning_path :: %{
          path_id: String.t(),
          title: String.t(),
          description: String.t(),
          steps: [
            %{
              target: LearnTarget.t(),
              order: non_neg_integer(),
              estimated_minutes: non_neg_integer()
            }
          ],
          total_estimated_minutes: non_neg_integer(),
          difficulty_progression: [user_level()]
        }

  @doc """
  Generate learning content for a target with specified parameters.

  Produces formatted learning content tailored to the target type,
  user proficiency level, and requested output format. Results are
  cached for repeat access.

  ## Parameters

  - `target` - `%LearnTarget{}` struct identifying what to generate content for
  - `user_level` - `:beginner | :intermediate | :advanced`
  - `format` - `:tutorial | :reference | :interactive | :quick_start`
  - `context` - Additional context map (e.g., user history, preferences)

  ## Returns

  `{:ok, %{title: String.t(), content: String.t(), metadata: map()}}` on success,
  `{:error, reason}` on failure.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "risk-scoring")
      iex> {:ok, result} = PrismaticAcademy.AIContentGenerator.generate_content(target, :beginner, :tutorial)
      iex> is_binary(result.title)
      true
      iex> String.contains?(result.content, "risk-scoring")
      true
  """
  @spec generate_content(LearnTarget.t(), user_level(), content_format(), map()) ::
          {:ok, generated_content()} | {:error, atom()}
  def generate_content(%LearnTarget{} = target, user_level, format, context \\ %{})
      when user_level in [:beginner, :intermediate, :advanced] and
             format in [:tutorial, :reference, :interactive, :quick_start] do
    cache_key = build_cache_key(target, user_level, format)

    case ContentCache.get(cache_key) do
      {:ok, cached} ->
        {:ok, %{cached | metadata: Map.put(cached.metadata, :cache_hit, true)}}

      :miss ->
        start_time = System.monotonic_time(:millisecond)
        result = do_generate_content(target, user_level, format, context)
        elapsed = System.monotonic_time(:millisecond) - start_time

        case result do
          {:ok, content} ->
            content_with_meta = enrich_metadata(content, elapsed, false)
            ContentCache.put(cache_key, content_with_meta)

            emit_telemetry(:content_generated, %{
              generation_time_ms: elapsed,
              target_type: target.type,
              format: format,
              user_level: user_level,
              cache_hit: false
            })

            {:ok, content_with_meta}

          error ->
            error
        end
    end
  end

  @doc """
  Generate interactive code examples for a target at a given complexity level.

  Produces a set of progressively complex examples with explanations,
  tailored to the target type and requested complexity.

  ## Parameters

  - `target` - `%LearnTarget{}` struct
  - `complexity_level` - `:beginner | :intermediate | :advanced`

  ## Returns

  `{:ok, %{examples: [...], complexity_level: atom(), ...}}` on success.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:api_endpoint, "perimeter-discover")
      iex> {:ok, result} = PrismaticAcademy.AIContentGenerator.generate_examples(target, :beginner)
      iex> length(result.examples) > 0
      true
  """
  @spec generate_examples(LearnTarget.t(), user_level()) ::
          {:ok, example_set()} | {:error, atom()}
  def generate_examples(%LearnTarget{} = target, complexity_level)
      when complexity_level in [:beginner, :intermediate, :advanced] do
    examples = TypeStrategy.generate_examples(target.type, target.slug, complexity_level)

    result = %{
      examples: examples,
      complexity_level: complexity_level,
      target_type: target.type,
      total_examples: length(examples)
    }

    {:ok, result}
  end

  @doc """
  Generate a progressive learning path from a list of targets.

  Analyzes the targets and user profile to produce an ordered sequence
  of learning steps with estimated durations and difficulty progression.

  ## Parameters

  - `targets` - List of `%LearnTarget{}` structs to include in the path
  - `user_profile` - Map with user preferences and history

  ## Returns

  `{:ok, %{path_id: ..., steps: [...], ...}}` on success.

  ## Examples

      iex> targets = [
      ...>   PrismaticAcademy.LearnTarget.new(:glossary, "risk-scoring"),
      ...>   PrismaticAcademy.LearnTarget.new(:pattern, "evidence-synthesis")
      ...> ]
      iex> {:ok, path} = PrismaticAcademy.AIContentGenerator.generate_learning_path(targets, %{})
      iex> length(path.steps) == 2
      true
  """
  @spec generate_learning_path([LearnTarget.t()], map()) ::
          {:ok, learning_path()} | {:error, atom()}
  def generate_learning_path(targets, user_profile)
      when is_list(targets) and is_map(user_profile) do
    if targets == [] do
      {:error, :empty_targets}
    else
      user_level = Map.get(user_profile, :level, :intermediate)
      sorted_targets = sort_targets_by_complexity(targets, user_level)

      steps =
        sorted_targets
        |> Enum.with_index(1)
        |> Enum.map(fn {target, order} ->
          %{
            target: target,
            order: order,
            estimated_minutes: estimate_duration(target.type, user_level),
            learning_objectives: TypeStrategy.learning_objectives(target.type, target.slug)
          }
        end)

      total_minutes = steps |> Enum.map(& &1.estimated_minutes) |> Enum.sum()

      difficulty_progression =
        steps
        |> Enum.map(fn step -> step_difficulty(step.target.type, step.order, length(steps)) end)

      path = %{
        path_id: "path_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}",
        title: build_path_title(targets),
        description: build_path_description(targets, user_level),
        steps: steps,
        total_estimated_minutes: total_minutes,
        difficulty_progression: difficulty_progression
      }

      {:ok, path}
    end
  end

  @doc """
  Invalidate cached content for a specific target.

  Removes all cached content variations (across all levels and formats)
  for the given target.

  ## Examples

      iex> target = PrismaticAcademy.LearnTarget.new(:glossary, "test")
      iex> PrismaticAcademy.AIContentGenerator.invalidate_cache(target)
      :ok
  """
  @spec invalidate_cache(LearnTarget.t()) :: :ok
  def invalidate_cache(%LearnTarget{} = target) do
    for level <- [:beginner, :intermediate, :advanced],
        format <- [:tutorial, :reference, :interactive, :quick_start] do
      cache_key = build_cache_key(target, level, format)
      ContentCache.delete(cache_key)
    end

    :ok
  end

  # -- Private Implementation --

  defp do_generate_content(target, user_level, format, context) do
    title = TypeStrategy.generate_title(target.type, target.slug, user_level)
    sections = TypeStrategy.generate_sections(target.type, target.slug, user_level, context)
    content = TemplateEngine.render(format, title, sections, user_level)

    {:ok,
     %{
       title: title,
       content: content,
       metadata: %{
         target_type: target.type,
         slug: target.slug,
         user_level: user_level,
         format: format,
         generated_at: DateTime.utc_now(),
         generation_time_ms: 0,
         word_count: count_words(content),
         section_count: map_size(sections),
         cache_hit: false
       }
     }}
  end

  defp enrich_metadata(content, elapsed_ms, cache_hit) do
    updated_metadata =
      content.metadata
      |> Map.put(:generation_time_ms, elapsed_ms)
      |> Map.put(:cache_hit, cache_hit)

    %{content | metadata: updated_metadata}
  end

  defp build_cache_key(target, user_level, format) do
    "ai_content:#{target.type}:#{target.slug}:#{user_level}:#{format}"
  end

  defp count_words(text) when is_binary(text) do
    text |> String.split(~r/\s+/, trim: true) |> length()
  end

  defp sort_targets_by_complexity(targets, _user_level) do
    type_order = %{
      glossary: 1,
      concept: 2,
      pattern: 3,
      algorithm: 4,
      api_endpoint: 5,
      prompt: 6,
      lab: 7,
      case: 8
    }

    Enum.sort_by(targets, fn t -> Map.get(type_order, t.type, 99) end)
  end

  defp estimate_duration(type, user_level) do
    base_minutes = %{
      glossary: 5,
      concept: 10,
      pattern: 15,
      algorithm: 20,
      api_endpoint: 10,
      prompt: 15,
      lab: 25,
      case: 45
    }

    level_multiplier = %{
      beginner: 1.5,
      intermediate: 1.0,
      advanced: 0.75
    }

    base = Map.get(base_minutes, type, 10)
    multiplier = Map.get(level_multiplier, user_level, 1.0)

    round(base * multiplier)
  end

  defp step_difficulty(type, order, total_steps) do
    base_difficulty =
      if type in [:case, :algorithm, :lab] do
        :advanced
      else
        if type in [:glossary, :concept] do
          :beginner
        else
          :intermediate
        end
      end

    progress_ratio = order / total_steps

    cond do
      progress_ratio <= 0.33 -> min_difficulty(base_difficulty)
      progress_ratio <= 0.66 -> base_difficulty
      true -> max_difficulty(base_difficulty)
    end
  end

  defp min_difficulty(:beginner), do: :beginner
  defp min_difficulty(:intermediate), do: :beginner
  defp min_difficulty(:advanced), do: :intermediate

  defp max_difficulty(:beginner), do: :intermediate
  defp max_difficulty(:intermediate), do: :advanced
  defp max_difficulty(:advanced), do: :advanced

  defp build_path_title(targets) do
    types = targets |> Enum.map(& &1.type) |> Enum.uniq()

    case types do
      [single_type] ->
        "Learning Path: #{humanize_type(single_type)}"

      multiple ->
        primary = List.first(multiple)
        "Learning Path: #{humanize_type(primary)} and Related Topics"
    end
  end

  defp build_path_description(targets, user_level) do
    count = length(targets)
    level_label = user_level |> Atom.to_string() |> String.capitalize()

    "A #{level_label}-level learning path covering #{count} topic#{if count == 1, do: "", else: "s"} " <>
      "with progressive difficulty and hands-on exercises."
  end

  defp humanize_type(type) do
    type
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp emit_telemetry(event_name, measurements) do
    :telemetry.execute(
      [:prismatic_academy, :ai_content, event_name],
      measurements,
      %{}
    )
  end
end
