defmodule PrismaticWeb.LLM.PromptLibrary do
  @moduledoc """
  Prompt Library API for managing versioned prompts with usage tracking.

  This module provides a high-level API for working with prompts in the LLM system,
  including creation, versioning, search, and usage tracking.

  ## Features

  - Versioned prompt management
  - Search and filtering capabilities
  - Usage tracking and analytics
  - Front-matter parsing and validation
  - ADR reference tracking
  - Status lifecycle management

  ## Prompt Structure

  Prompts consist of:
  - Metadata (title, slug, version, status)
  - Front-matter (role, parameters, guards, ADR references)
  - Body content (the actual prompt template)

  ## Usage Tracking

  Every time a prompt is used in a conversation, it's tracked for:
  - Analytics and optimization
  - Compliance and auditing
  - Performance analysis
  - Popular prompt identification
  """

  import Ecto.Query

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LlmPromptAnalytics
  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmPromptUsage
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @type prompt :: LlmPrompts.t()
  @type search_opts :: %{
          query: String.t() | nil,
          status: String.t() | nil,
          tags: [String.t()],
          limit: pos_integer(),
          offset: non_neg_integer()
        }

  @doc """
  Retrieves a prompt by slug and version.

  ## Parameters
  - `slug`: Prompt slug identifier
  - `version`: Specific version number (defaults to latest)

  ## Examples

      {:ok, prompt} = PromptLibrary.get_by_slug_version("system_prompt", 2)
      {:ok, latest} = PromptLibrary.get_by_slug_version("helper_prompt")
  """
  @spec get_by_slug_version(String.t(), pos_integer() | nil) :: {:ok, prompt()} | {:error, term()}
  def get_by_slug_version(slug, version \\ nil) do
    query =
      if version do
        from(p in LlmPrompts,
          where: p.slug == ^slug and p.version == ^version
        )
      else
        from(p in LlmPrompts,
          where: p.slug == ^slug,
          order_by: [desc: p.version],
          limit: 1
        )
      end

    case Repo.one(query) do
      nil -> {:error, :not_found}
      prompt -> {:ok, prompt}
    end
  rescue
    error ->
      Logger.error("Failed to get prompt #{slug}:#{version}: #{inspect(error)}")
      {:error, :database_error}
  end

  @doc """
  Searches prompts based on various criteria.

  ## Parameters
  - `opts`: Search options including query, status, tags, pagination

  ## Examples

      opts = %{
        query: "system",
        status: "stable",
        limit: 10
      }
      {:ok, {prompts, total}} = PromptLibrary.search(opts)
  """
  @spec search(search_opts()) :: {:ok, {[prompt()], non_neg_integer()}} | {:error, term()}
  def search(opts \\ %{}) do
    query = build_search_query(opts)
    limit = Map.get(opts, :limit, 20)
    offset = Map.get(opts, :offset, 0)

    try do
      # Get total count
      total = Repo.aggregate(query, :count)

      # Get paginated results
      prompts =
        query
        |> limit(^limit)
        |> offset(^offset)
        |> order_by([p], desc: p.updated_at)
        |> Repo.all()

      {:ok, {prompts, total}}
    rescue
      error ->
        Logger.error("Failed to search prompts: #{inspect(error)}")
        {:error, :search_failed}
    end
  end

  @doc """
  Records the usage of a prompt in a turn.

  This function tracks when and how prompts are used for analytics
  and compliance purposes.

  ## Parameters
  - `prompt_id`: ID of the prompt that was used
  - `turn_id`: ID of the turn where the prompt was used

  ## Examples

      :ok = PromptLibrary.record_usage!(prompt.id, turn.id)
  """
  @spec record_usage!(String.t(), String.t()) :: :ok | {:error, term()}
  def record_usage!(prompt_id, turn_id) do
    # Get the turn to extract metadata
    case Repo.get(LlmTurns, turn_id) do
      nil ->
        {:error, :turn_not_found}

      turn ->
        # Create usage tracking record
        usage_attrs = %{
          prompt_id: prompt_id,
          conversation_id: turn.thread_id,  # Assuming thread_id is the conversation
          turn_id: turn_id,
          # Extract metadata from turn
          tokens_used: get_tokens_from_usage(turn.usage),
          response_time_ms: turn.latency_ms,
          success: is_nil(turn.error),
          error_message: turn.error,
          cost: turn.cost,
          # These will be filled by middleware/caller if available
          agent_id: nil,
          agent_name: nil,
          context: nil,
          rendered_prompt: nil
        }

        changeset = LlmPromptUsage.changeset(%LlmPromptUsage{}, usage_attrs)

        case Repo.insert(changeset) do
          {:ok, _usage} ->
            Logger.debug("Recorded prompt usage: #{prompt_id} in turn #{turn_id}")
            :ok

          {:error, error} ->
            Logger.error("Failed to record prompt usage: #{inspect(error)}")
            {:error, :insert_failed}
        end
    end
  rescue
    error ->
      Logger.error("Failed to record prompt usage: #{inspect(error)}")
      {:error, :database_error}
  end

  # Helper to extract total tokens from usage map
  defp get_tokens_from_usage(nil), do: nil

  defp get_tokens_from_usage(usage) when is_map(usage) do
    input = Map.get(usage, "input_tokens", 0)
    output = Map.get(usage, "output_tokens", 0)
    input + output
  end

  defp get_tokens_from_usage(_), do: nil

  @doc """
  Creates a new prompt or a new version of an existing prompt.

  ## Parameters
  - `attrs`: Prompt attributes

  ## Examples

      attrs = %{
        slug: "new_prompt",
        title: "New System Prompt",
        body: "You are a helpful assistant...",
        front_matter: %{
          role: "system",
          params: %{temperature: 0.7}
        }
      }
      {:ok, prompt} = PromptLibrary.create(attrs)
  """
  @spec create(map()) :: {:ok, prompt()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    # Determine next version if slug already exists
    attrs_with_version = maybe_set_next_version(attrs)

    %LlmPrompts{}
    |> LlmPrompts.changeset(attrs_with_version)
    |> Repo.insert()
  rescue
    error ->
      Logger.error("Failed to create prompt: #{inspect(error)}")
      {:error, :database_error}
  end

  @doc """
  Updates an existing prompt (creates a new version).

  ## Parameters
  - `prompt`: Existing prompt
  - `attrs`: Updated attributes

  ## Examples

      {:ok, new_version} = PromptLibrary.update(existing_prompt, %{
        body: "Updated prompt content...",
        status: "stable"
      })
  """
  @spec update(prompt(), map()) :: {:ok, prompt()} | {:error, Ecto.Changeset.t()}
  def update(%LlmPrompts{} = prompt, attrs) do
    # Create new version rather than updating existing
    attrs_with_version =
      attrs
      |> Map.put(:slug, prompt.slug)
      |> Map.put(:version, prompt.version + 1)

    create(attrs_with_version)
  end

  @doc """
  Marks a prompt version as deprecated.

  ## Parameters
  - `prompt`: Prompt to deprecate

  ## Examples

      :ok = PromptLibrary.deprecate(old_prompt)
  """
  @spec deprecate(prompt()) :: {:ok, prompt()} | {:error, Ecto.Changeset.t()}
  def deprecate(%LlmPrompts{} = prompt) do
    prompt
    |> LlmPrompts.changeset(%{status: :deprecated})
    |> Repo.update()
  end

  @doc """
  Gets usage statistics for a prompt.

  ## Parameters
  - `prompt_id`: ID of the prompt

  ## Returns
  Map with usage statistics including:
  - total_uses: Total number of times used
  - recent_uses: Uses in the last 30 days
  - top_agents: Most frequent agent users
  """
  @spec get_usage_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def get_usage_stats(prompt_id) do
    thirty_days_ago = DateTime.add(DateTime.utc_now(), -30, :day)

    # Get total usage count
    total_query =
      from(u in LlmPromptUsage,
        where: u.prompt_id == ^prompt_id,
        select: count(u.id)
      )

    total_uses = Repo.one(total_query) || 0

    # Get recent usage count (last 30 days)
    recent_query =
      from(u in LlmPromptUsage,
        where: u.prompt_id == ^prompt_id and u.inserted_at >= ^thirty_days_ago,
        select: count(u.id)
      )

    recent_uses = Repo.one(recent_query) || 0

    # Get top agents by usage
    top_agents_query =
      from(u in LlmPromptUsage,
        where: u.prompt_id == ^prompt_id and not is_nil(u.agent_name),
        group_by: u.agent_name,
        select: %{agent_name: u.agent_name, uses: count(u.id)},
        order_by: [desc: count(u.id)],
        limit: 5
      )

    top_agents = Repo.all(top_agents_query)

    # Get last used timestamp
    last_used_query =
      from(u in LlmPromptUsage,
        where: u.prompt_id == ^prompt_id,
        select: u.inserted_at,
        order_by: [desc: u.inserted_at],
        limit: 1
      )

    last_used = Repo.one(last_used_query)

    {:ok,
     %{
       total_uses: total_uses,
       recent_uses: recent_uses,
       top_agents: top_agents,
       last_used: last_used
     }}
  rescue
    error ->
      Logger.error("Failed to get usage stats for #{prompt_id}: #{inspect(error)}")
      {:error, :stats_failed}
  end

  @doc """
  Validates prompt front-matter structure.

  ## Parameters
  - `front_matter`: Front-matter map to validate

  ## Examples

      {:ok, validated} = PromptLibrary.validate_front_matter(%{
        role: "system",
        params: %{temperature: 0.7}
      })
  """
  @spec validate_front_matter(map()) :: {:ok, map()} | {:error, String.t()}
  def validate_front_matter(front_matter) when is_map(front_matter) do
    with :ok <- validate_role(front_matter),
         :ok <- validate_params(front_matter),
         :ok <- validate_guards(front_matter),
         :ok <- validate_adr_refs(front_matter) do
      {:ok, front_matter}
    end
  end

  def validate_front_matter(_), do: {:error, "Front matter must be a map"}

  # Private functions

  defp build_search_query(opts) do
    base_query = from(p in LlmPrompts)

    base_query
    |> maybe_filter_by_query(Map.get(opts, :query))
    |> maybe_filter_by_status(Map.get(opts, :status))
  end

  defp maybe_filter_by_query(query, nil), do: query

  defp maybe_filter_by_query(query, search_term) do
    search_pattern = "%#{search_term}%"

    from(p in query,
      where:
        ilike(p.title, ^search_pattern) or
          ilike(p.slug, ^search_pattern) or
          ilike(p.body, ^search_pattern)
    )
  end

  defp maybe_filter_by_status(query, nil), do: query

  defp maybe_filter_by_status(query, status) do
    from(p in query, where: p.status == ^status)
  end

  defp maybe_set_next_version(attrs) do
    case Map.get(attrs, :slug) do
      nil ->
        Map.put_new(attrs, :version, 1)

      slug ->
        next_version = get_next_version_for_slug(slug)
        Map.put(attrs, :version, next_version)
    end
  end

  defp get_next_version_for_slug(slug) do
    query =
      from(p in LlmPrompts,
        where: p.slug == ^slug,
        select: max(p.version)
      )

    case Repo.one(query) do
      nil -> 1
      max_version -> max_version + 1
    end
  end

  # Front-matter validation helpers

  defp validate_role(%{"role" => role}) when is_binary(role), do: :ok
  defp validate_role(%{role: role}) when is_binary(role), do: :ok
  defp validate_role(_), do: {:error, "Role must be a string"}

  defp validate_params(front_matter) do
    case Map.get(front_matter, "params") || Map.get(front_matter, :params) do
      nil -> :ok
      params when is_map(params) -> :ok
      _ -> {:error, "Params must be a map"}
    end
  end

  defp validate_guards(front_matter) do
    case Map.get(front_matter, "guards") || Map.get(front_matter, :guards) do
      nil -> :ok
      guards when is_list(guards) -> :ok
      _ -> {:error, "Guards must be a list"}
    end
  end

  defp validate_adr_refs(front_matter) do
    case Map.get(front_matter, "adr_refs") || Map.get(front_matter, :adr_refs) do
      nil -> :ok
      refs when is_list(refs) -> :ok
      _ -> {:error, "ADR refs must be a list"}
    end
  end

  @doc """
  Calculates and stores daily analytics for a prompt on a given date.

  This function aggregates usage data from llm_prompt_usage for the specified
  date and upserts a record in llm_prompt_analytics.

  ## Parameters
  - `prompt_id`: The prompt to calculate analytics for
  - `date`: The date to calculate analytics for (defaults to yesterday)

  ## Returns
  - `{:ok, analytics}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, analytics} = PromptLibrary.calculate_daily_analytics(prompt_id)
      {:ok, analytics} = PromptLibrary.calculate_daily_analytics(prompt_id, ~D[2025-09-29])
  """
  @spec calculate_daily_analytics(String.t(), Date.t() | nil) ::
          {:ok, LlmPromptAnalytics.t()} | {:error, term()}
  def calculate_daily_analytics(prompt_id, date \\ nil) do
    date = date || Date.add(Date.utc_today(), -1)

    # Calculate start and end of day in UTC
    start_of_day = DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
    end_of_day = DateTime.new!(date, ~T[23:59:59], "Etc/UTC")

    # Query to aggregate all metrics for the day
    analytics_query =
      from(u in LlmPromptUsage,
        where: u.prompt_id == ^prompt_id,
        where: u.inserted_at >= ^start_of_day,
        where: u.inserted_at <= ^end_of_day,
        select: %{
          total_uses: count(u.id),
          successful_uses: filter(count(u.id), u.success == true),
          failed_uses: filter(count(u.id), u.success == false),
          avg_tokens: avg(u.tokens_used),
          avg_response_time_ms: avg(u.response_time_ms),
          total_cost: sum(u.cost),
          avg_rating: avg(u.rating),
          total_ratings: filter(count(u.id), not is_nil(u.rating))
        }
      )

    case Repo.one(analytics_query) do
      nil ->
        {:error, :no_usage_data}

      stats ->
        # Build analytics record
        analytics_attrs = %{
          prompt_id: prompt_id,
          date: date,
          total_uses: stats.total_uses || 0,
          successful_uses: stats.successful_uses || 0,
          failed_uses: stats.failed_uses || 0,
          avg_tokens: stats.avg_tokens,
          avg_response_time_ms:
            if(stats.avg_response_time_ms,
              do: round(Decimal.to_float(stats.avg_response_time_ms)),
              else: nil
            ),
          total_cost: stats.total_cost || Decimal.new("0"),
          avg_rating: stats.avg_rating,
          total_ratings: stats.total_ratings || 0
        }

        # Upsert (insert or update if exists)
        changeset = LlmPromptAnalytics.changeset(%LlmPromptAnalytics{}, analytics_attrs)

        case Repo.insert(changeset,
               on_conflict: {:replace_all_except, [:id, :inserted_at]},
               conflict_target: [:prompt_id, :date]
             ) do
          {:ok, analytics} ->
            Logger.info(
              "Calculated daily analytics for prompt #{prompt_id} on #{date}: #{stats.total_uses} uses"
            )

            {:ok, analytics}

          {:error, error} ->
            Logger.error(
              "Failed to save analytics for prompt #{prompt_id} on #{date}: #{inspect(error)}"
            )

            {:error, :save_failed}
        end
    end
  rescue
    error ->
      Logger.error(
        "Failed to calculate analytics for prompt #{prompt_id} on #{date}: #{inspect(error)}"
      )

      {:error, :calculation_failed}
  end

  @doc """
  Calculates daily analytics for all prompts that had activity on the given date.

  This is typically called by a background job (Oban) to process analytics
  for all prompts once per day.

  ## Parameters
  - `date`: The date to calculate analytics for (defaults to yesterday)

  ## Returns
  - `{:ok, count}` where count is the number of prompts processed
  - `{:error, reason}` on failure

  ## Examples

      {:ok, 25} = PromptLibrary.calculate_all_daily_analytics()
  """
  @spec calculate_all_daily_analytics(Date.t() | nil) :: {:ok, non_neg_integer()} | {:error, term()}
  def calculate_all_daily_analytics(date \\ nil) do
    date = date || Date.add(Date.utc_today(), -1)

    # Calculate start and end of day
    start_of_day = DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
    end_of_day = DateTime.new!(date, ~T[23:59:59], "Etc/UTC")

    # Get all prompts that had activity on this date
    prompt_ids_query =
      from(u in LlmPromptUsage,
        where: u.inserted_at >= ^start_of_day,
        where: u.inserted_at <= ^end_of_day,
        where: not is_nil(u.prompt_id),
        distinct: u.prompt_id,
        select: u.prompt_id
      )

    prompt_ids = Repo.all(prompt_ids_query)

    # Calculate analytics for each prompt
    results =
      Enum.map(prompt_ids, fn prompt_id ->
        calculate_daily_analytics(prompt_id, date)
      end)

    # Count successes
    success_count = Enum.count(results, fn {status, _} -> status == :ok end)
    error_count = Enum.count(results, fn {status, _} -> status == :error end)

    if error_count > 0 do
      Logger.warning(
        "Analytics calculation completed with #{error_count} errors, #{success_count} successes"
      )
    end

    {:ok, success_count}
  rescue
    error ->
      Logger.error("Failed to calculate all daily analytics: #{inspect(error)}")
      {:error, :batch_calculation_failed}
  end
end
