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
  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmTurns
  # alias PrismaticWeb.Schemas.LlmRuns  # Unused alias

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
    # Create a run record to track this usage
    _run_attrs = %{
      prompt_id: prompt_id,
      turn_id: turn_id,
      recorded_at: DateTime.utc_now()
    }

    # TODO: Implement proper run creation with agent context
    # For now, we'll track usage in the turn's tool_calls field
    case Repo.get(LlmTurns, turn_id) do
      nil ->
        {:error, :turn_not_found}

      turn ->
        tool_calls = turn.tool_calls || %{}

        updated_tool_calls =
          Map.update(tool_calls, "prompt_usage", [prompt_id], fn existing ->
            Enum.uniq([prompt_id | existing])
          end)

        changeset = Ecto.Changeset.change(turn, tool_calls: updated_tool_calls)

        case Repo.update(changeset) do
          {:ok, _turn} ->
            Logger.debug("Recorded prompt usage: #{prompt_id} in turn #{turn_id}")
            :ok

          {:error, error} ->
            Logger.error("Failed to record prompt usage: #{inspect(error)}")
            {:error, :update_failed}
        end
    end
  rescue
    error ->
      Logger.error("Failed to record prompt usage: #{inspect(error)}")
      {:error, :database_error}
  end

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
  def get_usage_stats(_prompt_id) do
    _thirty_days_ago = DateTime.add(DateTime.utc_now(), -30, :day)

    # TODO: Implement proper usage statistics once run tracking is complete
    # For now, return mock statistics
    {:ok,
     %{
       total_uses: Enum.random(10..100),
       recent_uses: Enum.random(1..20),
       top_agents: [
         %{agent_name: "Assistant", uses: Enum.random(5..25)},
         %{agent_name: "Analyst", uses: Enum.random(2..15)}
       ],
       last_used: DateTime.add(DateTime.utc_now(), -Enum.random(1..7), :day)
     }}
  rescue
    error ->
      Logger.error("Failed to get usage stats: #{inspect(error)}")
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
end
