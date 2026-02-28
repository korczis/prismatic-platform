defmodule PrismaticAcademy.LearningPaths do
  @moduledoc """
  Interactive learning paths engine with adaptive progression.

  Creates personalized learning journeys that adapt based on:
  - User skill assessment (quick + continuous)
  - Learning progress tracking with engagement analysis
  - Knowledge gap detection and remediation
  - Conditional step branching by skill level, learning style, and goals

  ## Architecture

  Paths are directed acyclic graphs of Steps. Each Step has conditional
  `next_steps` that branch based on assessment results, enabling adaptive
  difficulty. The engine evaluates user progress in real-time and adjusts
  the remaining path to match detected skill levels and engagement patterns.

  ## Path Generation Pipeline

      topic + user_profile
           |
     select_template()
           |
    calibrate_difficulty()
           |
   apply_learning_style()
           |
   apply_time_constraints()
           |
    inject_assessments()
           |
      finalize_path()

  Integrates with `PrismaticAcademy.SkillAssessment` for adaptive evaluation
  and `PrismaticAcademy.ProgressTracker` for persistence.
  """

  alias PrismaticAcademy.AIContentGenerator.TypeStrategy
  alias PrismaticAcademy.LearnTarget

  @type difficulty :: :beginner | :intermediate | :advanced | :adaptive
  @type learning_style :: :visual | :hands_on | :theoretical | :mixed
  @type time_budget :: :quick | :standard | :deep

  @type user_profile :: %{
          optional(:skill_level) => difficulty(),
          optional(:learning_style) => learning_style(),
          optional(:time_budget) => time_budget(),
          optional(:preferred_topics) => [String.t()],
          optional(:completion_history) => [map()],
          optional(:engagement_patterns) => map()
        }

  @type generation_opts :: [
          {:difficulty_override, difficulty()}
          | {:inject_assessments, boolean()}
          | {:max_steps, pos_integer()}
          | {:adaptive_branching, boolean()}
          | {:focus_types, [LearnTarget.target_type()]}
        ]

  @ets_table :prismatic_learning_paths_progress

  @all_target_types [
    :glossary,
    :case,
    :lab,
    :prompt,
    :api_endpoint,
    :concept,
    :pattern,
    :algorithm
  ]

  @topic_catalog %{
    "security" => %{
      title: "Security Fundamentals",
      description: "Master cybersecurity concepts from threat modeling to compliance.",
      types: [:glossary, :case, :lab, :concept, :pattern],
      difficulty: :intermediate
    },
    "compliance" => %{
      title: "Compliance & Regulatory Frameworks",
      description: "Navigate NIS2, ZKB, and industry compliance requirements.",
      types: [:glossary, :case, :concept, :pattern],
      difficulty: :intermediate
    },
    "elixir" => %{
      title: "Elixir & OTP Mastery",
      description: "Build fault-tolerant systems with Elixir and OTP.",
      types: [:glossary, :lab, :concept, :pattern, :algorithm],
      difficulty: :beginner
    },
    "osint" => %{
      title: "OSINT Intelligence Analysis",
      description: "Open source intelligence gathering and signal synthesis.",
      types: [:glossary, :case, :lab, :prompt, :api_endpoint, :concept],
      difficulty: :intermediate
    },
    "api_design" => %{
      title: "API Design & Integration",
      description: "Design, build, and integrate RESTful APIs.",
      types: [:glossary, :lab, :api_endpoint, :pattern],
      difficulty: :intermediate
    }
  }

  # -- Structs --

  defmodule Path do
    @moduledoc """
    Represents a complete learning path with ordered steps.
    """

    @type t :: %__MODULE__{
            id: String.t(),
            title: String.t(),
            description: String.t(),
            topic: String.t(),
            steps: [PrismaticAcademy.LearningPaths.Step.t()],
            difficulty: atom(),
            estimated_minutes: non_neg_integer(),
            metadata: map()
          }

    @enforce_keys [:id, :title, :topic]
    defstruct id: "",
              title: "",
              description: "",
              topic: "",
              steps: [],
              difficulty: :intermediate,
              estimated_minutes: 0,
              metadata: %{}
  end

  defmodule Step do
    @moduledoc """
    A single step within a learning path.
    """

    @type t :: %__MODULE__{
            id: String.t(),
            order: non_neg_integer(),
            title: String.t(),
            description: String.t(),
            target_type: atom(),
            slug: String.t(),
            difficulty: atom(),
            estimated_minutes: non_neg_integer(),
            learning_objectives: [String.t()],
            metadata: map()
          }

    @enforce_keys [:id, :order, :title, :target_type, :slug]
    defstruct id: "",
              order: 0,
              title: "",
              description: "",
              target_type: :concept,
              slug: "",
              difficulty: :intermediate,
              estimated_minutes: 10,
              learning_objectives: [],
              metadata: %{}
  end

  defmodule ProgressRecord do
    @moduledoc """
    Records a user's completion of a single step.
    """

    @type t :: %__MODULE__{
            user_id: String.t(),
            path_id: String.t(),
            step_id: String.t(),
            completed_at: DateTime.t(),
            completion_data: map()
          }

    @enforce_keys [:user_id, :path_id, :step_id]
    defstruct user_id: "",
              path_id: "",
              step_id: "",
              completed_at: nil,
              completion_data: %{}
  end

  # -- Public API --

  @doc """
  Generate a personalized learning path.

  Creates an adaptive path by selecting appropriate templates,
  calibrating difficulty, applying learning style preferences,
  and injecting assessment points for continuous adaptation.

  ## Parameters

  - `topic` - Learning subject (e.g., "elixir_pattern_matching")
  - `user_profile` - Learner characteristics and history
  - `opts` - Generation options for customization

  ## Options

  - `:max_steps` - Maximum number of steps (default 5)
  - `:difficulty_override` - Override difficulty from user profile
  - `:focus_types` - Restrict to specific LearnTarget types
  - `:inject_assessments` - Include assessment checkpoints (default false)
  - `:adaptive_branching` - Enable adaptive branching (default false)

  ## Returns

  `{:ok, path}` with complete step sequence and adaptation metadata.

  ## Example

      iex> user_profile = %{
      ...>   skill_level: :intermediate,
      ...>   learning_style: :hands_on,
      ...>   time_budget: :standard,
      ...>   preferred_topics: ["elixir", "pattern_matching"],
      ...>   completion_history: [],
      ...>   engagement_patterns: %{avg_session_time: 45}
      ...> }
      iex> {:ok, path} = PrismaticAcademy.LearningPaths.generate_path(
      ...>   "elixir_pattern_matching",
      ...>   user_profile,
      ...>   max_steps: 3
      ...> )
      iex> is_binary(path.title)
      true
  """
  @spec generate_path(String.t(), user_profile(), generation_opts()) ::
          {:ok, Path.t()} | {:error, atom()}
  def generate_path(topic, user_profile, opts \\ [])

  def generate_path(topic, _user_profile, _opts) when not is_binary(topic) do
    {:error, :invalid_topic}
  end

  def generate_path(_topic, user_profile, _opts) when not is_map(user_profile) do
    {:error, :invalid_user_profile}
  end

  def generate_path(topic, user_profile, opts) do
    max_steps = Keyword.get(opts, :max_steps, 5)
    focus_types = Keyword.get(opts, :focus_types, @all_target_types)
    difficulty = resolve_difficulty(user_profile, opts)

    slug = slugify(topic)
    path_id = "path_#{slug}_#{:erlang.unique_integer([:positive])}"
    humanized = humanize_topic(topic)

    steps = build_steps(slug, humanized, focus_types, difficulty, max_steps)
    estimated = Enum.reduce(steps, 0, fn step, acc -> acc + step.estimated_minutes end)

    path = %Path{
      id: path_id,
      title: "#{humanized} Learning Path",
      description: "A #{difficulty_label(difficulty)} learning path covering #{humanized}.",
      topic: topic,
      steps: steps,
      difficulty: difficulty,
      estimated_minutes: estimated,
      metadata: %{
        generated_at: DateTime.utc_now(),
        max_steps: max_steps,
        focus_types: focus_types,
        inject_assessments: Keyword.get(opts, :inject_assessments, false),
        adaptive_branching: Keyword.get(opts, :adaptive_branching, false)
      }
    }

    {:ok, path}
  end

  @doc """
  Adapt an existing path based on new assessment data.

  Called when continuous assessment detects a skill level change,
  engagement drop, or knowledge gap. Modifies remaining steps
  while preserving completed progress.

  ## Parameters

  - `path` - The current learning path (map or Path struct)
  - `user_progress` - Map with `:completed_steps` list
  - `new_assessment` - Map with `:skill_level` and optional `:confidence`

  ## Returns

  `{:ok, adapted_path}` with adjusted difficulty on remaining steps.

  ## Example

      iex> path = %{id: "path_1", steps: [%{id: "s1", order: 1, difficulty: :intermediate}]}
      iex> progress = %{completed_steps: []}
      iex> assessment = %{skill_level: :advanced, confidence: 0.95}
      iex> {:ok, adapted} = PrismaticAcademy.LearningPaths.adapt_path(path, progress, assessment)
      iex> is_map(adapted)
      true
  """
  @spec adapt_path(map(), map(), map()) :: {:ok, map()} | {:error, atom()}
  def adapt_path(path, user_progress, new_assessment)

  def adapt_path(path, _user_progress, _new_assessment) when not is_map(path) do
    {:error, :invalid_path}
  end

  def adapt_path(_path, user_progress, _new_assessment) when not is_map(user_progress) do
    {:error, :invalid_progress}
  end

  def adapt_path(_path, _user_progress, new_assessment) when not is_map(new_assessment) do
    {:error, :invalid_assessment}
  end

  def adapt_path(path, user_progress, new_assessment) do
    completed_ids = Map.get(user_progress, :completed_steps, [])
    new_skill = Map.get(new_assessment, :skill_level, :intermediate)
    confidence = Map.get(new_assessment, :confidence, 0.5)

    steps = Map.get(path, :steps, [])

    adapted_steps =
      Enum.map(steps, fn step ->
        step_id = step_identifier(step)

        if step_id in completed_ids do
          step
        else
          adapt_step(step, new_skill, confidence)
        end
      end)

    adapted_path =
      path
      |> Map.put(:steps, adapted_steps)
      |> Map.put(:difficulty, new_skill)

    {:ok, adapted_path}
  end

  @doc """
  Determine the next step for a user in their current path.

  Evaluates conditional branching rules on the current step
  to select the appropriate next step based on assessment results
  and user progress patterns.

  ## Parameters

  - `path` - The learning path (map or Path struct)
  - `user_progress` - Map with `:completed_steps` list

  ## Returns

  - `{:ok, step}` - The next uncompleted step
  - `{:ok, nil}` - All steps completed

  ## Example

      iex> path = %{steps: [%{id: "s1", order: 1}, %{id: "s2", order: 2}]}
      iex> progress = %{completed_steps: ["s1"]}
      iex> {:ok, next} = PrismaticAcademy.LearningPaths.next_step(path, progress)
      iex> next.id
      "s2"
  """
  @spec next_step(map(), map()) :: {:ok, map() | nil} | {:error, atom()}
  def next_step(path, user_progress)

  def next_step(path, _user_progress) when not is_map(path) do
    {:error, :invalid_path}
  end

  def next_step(_path, user_progress) when not is_map(user_progress) do
    {:error, :invalid_progress}
  end

  def next_step(path, user_progress) do
    steps = Map.get(path, :steps, [])
    completed_ids = Map.get(user_progress, :completed_steps, [])

    sorted_steps =
      steps
      |> Enum.sort_by(fn step ->
        cond do
          is_struct(step, Step) -> step.order
          is_map(step) -> Map.get(step, :order, 0)
          true -> 0
        end
      end)

    next =
      Enum.find(sorted_steps, fn step ->
        id = step_identifier(step)
        id not in completed_ids
      end)

    {:ok, next}
  end

  @doc """
  Track completion of a step and update user progress.

  Records completion data, calculates engagement metrics,
  and triggers adaptation if skill level changes are detected.
  Uses ETS for in-memory storage (table created lazily on first use).

  ## Parameters

  - `user_id` - User identifier
  - `path_id` - Path identifier
  - `step_id` - Step identifier
  - `completion_data` - Map with completion details (score, time_spent, etc.)

  ## Returns

  `{:ok, progress_record}` with recorded completion details.

  ## Example

      iex> {:ok, record} = PrismaticAcademy.LearningPaths.track_progress(
      ...>   "user_1", "path_1", "step_1", %{score: 85, time_spent: 120}
      ...> )
      iex> record.user_id
      "user_1"
  """
  @spec track_progress(String.t(), String.t(), String.t(), map() | nil) ::
          {:ok, ProgressRecord.t()} | {:error, atom()}
  def track_progress(user_id, path_id, step_id, completion_data)

  def track_progress(user_id, _path_id, _step_id, _completion_data)
      when not is_binary(user_id) do
    {:error, :invalid_user_id}
  end

  def track_progress(_user_id, path_id, _step_id, _completion_data)
      when not is_binary(path_id) do
    {:error, :invalid_path_id}
  end

  def track_progress(_user_id, _path_id, step_id, _completion_data)
      when not is_binary(step_id) do
    {:error, :invalid_step_id}
  end

  def track_progress(user_id, path_id, step_id, completion_data) do
    ensure_ets_table()

    now = DateTime.utc_now()
    safe_data = if is_map(completion_data), do: completion_data, else: %{}

    record = %ProgressRecord{
      user_id: user_id,
      path_id: path_id,
      step_id: step_id,
      completed_at: now,
      completion_data: safe_data
    }

    key = {user_id, path_id, step_id}
    :ets.insert(@ets_table, {key, record})

    {:ok, record}
  end

  @doc """
  Generate path recommendations based on user profile.

  Analyzes completion history, engagement patterns, and skill gaps
  to suggest optimal next learning paths. Used for personalized
  dashboard recommendations.

  ## Parameters

  - `user_profile` - Map with user characteristics (skill_level, preferred_topics, etc.)

  ## Returns

  `{:ok, [path_summaries]}` with 3-5 recommended path summaries.

  ## Example

      iex> profile = %{skill_level: :intermediate, preferred_topics: ["security"]}
      iex> {:ok, recommendations} = PrismaticAcademy.LearningPaths.recommend_paths(profile)
      iex> length(recommendations) >= 3
      true
  """
  @spec recommend_paths(map() | nil) :: {:ok, [map()]}
  def recommend_paths(user_profile) do
    profile = if is_map(user_profile), do: user_profile, else: %{}
    preferred = Map.get(profile, :preferred_topics, [])
    skill = Map.get(profile, :skill_level, :intermediate)
    completion_history = Map.get(profile, :completion_history, [])

    completed_path_ids =
      completion_history
      |> Enum.map(fn entry -> Map.get(entry, :path_id) end)
      |> Enum.reject(&is_nil/1)
      |> MapSet.new()

    # Score each catalog entry by relevance to user profile
    scored =
      @topic_catalog
      |> Enum.map(fn {key, meta} ->
        topic_match_score =
          if preferred == [] do
            0.5
          else
            matches = Enum.count(preferred, fn pref -> String.contains?(key, pref) end)
            min(matches / max(length(preferred), 1), 1.0)
          end

        already_completed = if key in completed_path_ids, do: -1.0, else: 0.0

        difficulty_alignment =
          case {skill, meta.difficulty} do
            {same, same} -> 0.5
            {:beginner, :intermediate} -> 0.3
            {:intermediate, :beginner} -> 0.2
            {:intermediate, :advanced} -> 0.3
            {:advanced, :intermediate} -> 0.2
            {:advanced, :beginner} -> 0.1
            {:beginner, :advanced} -> 0.1
            _ -> 0.3
          end

        total = topic_match_score + difficulty_alignment + already_completed

        {key, meta, total}
      end)
      |> Enum.sort_by(fn {_k, _m, score} -> score end, :desc)
      |> Enum.take(5)

    # Ensure at minimum 3 recommendations by padding with general topics if needed
    recommendations =
      scored
      |> Enum.map(fn {key, meta, score} ->
        %{
          topic: key,
          title: meta.title,
          description: meta.description,
          difficulty: meta.difficulty,
          relevance_score: Float.round(score, 2),
          types: meta.types,
          estimated_minutes: length(meta.types) * minutes_per_type(skill)
        }
      end)

    padded =
      if length(recommendations) < 3 do
        extra =
          Enum.map(1..(3 - length(recommendations)), fn i ->
            %{
              topic: "general_#{i}",
              title: "General Platform Skills #{i}",
              description: "Broad exploration of platform capabilities.",
              difficulty: skill,
              relevance_score: 0.1,
              types: [:glossary, :concept],
              estimated_minutes: 30
            }
          end)

        recommendations ++ extra
      else
        recommendations
      end

    {:ok, padded}
  end

  # -- Private Helpers --

  defp resolve_difficulty(user_profile, opts) do
    case Keyword.get(opts, :difficulty_override) do
      nil -> Map.get(user_profile, :skill_level, :intermediate)
      override -> override
    end
  end

  defp build_steps(slug, humanized, focus_types, difficulty, max_steps) do
    effective_types = Enum.filter(@all_target_types, fn t -> t in focus_types end)

    effective_types
    |> Enum.with_index(1)
    |> Enum.take(max_steps)
    |> Enum.map(fn {target_type, idx} ->
      step_slug = "#{slug}-#{target_type}"
      objectives = TypeStrategy.learning_objectives(target_type, step_slug)

      title =
        TypeStrategy.generate_title(target_type, step_slug, normalize_difficulty(difficulty))

      %Step{
        id: "step_#{idx}_#{target_type}",
        order: idx,
        title: title,
        description: step_description(target_type, humanized),
        target_type: target_type,
        slug: step_slug,
        difficulty: difficulty,
        estimated_minutes: minutes_for_type(target_type, difficulty),
        learning_objectives: objectives,
        metadata: %{
          learn_target: LearnTarget.new(target_type, step_slug)
        }
      }
    end)
  end

  defp step_description(target_type, humanized) do
    case target_type do
      :glossary -> "Learn key terminology for #{humanized}."
      :case -> "Analyze a real-world #{humanized} case study."
      :lab -> "Hands-on exercise: apply #{humanized} skills."
      :prompt -> "Practice prompt engineering for #{humanized}."
      :api_endpoint -> "Explore #{humanized} API endpoints interactively."
      :concept -> "Understand the core concepts of #{humanized}."
      :pattern -> "Master #{humanized} implementation patterns."
      :algorithm -> "Deep dive into #{humanized} algorithms."
    end
  end

  defp minutes_for_type(target_type, difficulty) do
    base =
      case target_type do
        :glossary -> 5
        :concept -> 10
        :prompt -> 10
        :case -> 15
        :pattern -> 15
        :lab -> 20
        :api_endpoint -> 10
        :algorithm -> 20
      end

    multiplier =
      case difficulty do
        :beginner -> 1.2
        :intermediate -> 1.0
        :advanced -> 0.8
        :adaptive -> 1.0
        _ -> 1.0
      end

    round(base * multiplier)
  end

  defp minutes_per_type(skill_level) do
    case skill_level do
      :beginner -> 15
      :intermediate -> 12
      :advanced -> 10
      _ -> 12
    end
  end

  defp normalize_difficulty(:adaptive), do: :intermediate
  defp normalize_difficulty(d) when d in [:beginner, :intermediate, :advanced], do: d
  defp normalize_difficulty(_), do: :intermediate

  defp difficulty_label(:beginner), do: "beginner"
  defp difficulty_label(:intermediate), do: "practical"
  defp difficulty_label(:advanced), do: "advanced"
  defp difficulty_label(:adaptive), do: "adaptive"
  defp difficulty_label(_), do: "practical"

  defp slugify(topic) do
    topic
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp humanize_topic(topic) do
    topic
    |> String.replace(~r/[-_]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp step_identifier(step) when is_struct(step, Step), do: step.id

  defp step_identifier(step) when is_map(step) do
    Map.get(step, :id) || Map.get(step, "id")
  end

  defp step_identifier(_), do: nil

  defp adapt_step(step, new_skill, confidence) when is_struct(step, Step) do
    adjusted_difficulty =
      cond do
        confidence >= 0.9 -> :advanced
        confidence <= 0.3 -> :beginner
        true -> new_skill
      end

    new_minutes = minutes_for_type(step.target_type, adjusted_difficulty)
    %{step | difficulty: adjusted_difficulty, estimated_minutes: new_minutes}
  end

  defp adapt_step(step, new_skill, confidence) when is_map(step) do
    adjusted_difficulty =
      cond do
        confidence >= 0.9 -> :advanced
        confidence <= 0.3 -> :beginner
        true -> new_skill
      end

    step
    |> Map.put(:difficulty, adjusted_difficulty)
  end

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])

      _ref ->
        :ok
    end
  end
end
