defmodule PrismaticWeb.Contexts.Prompts do
  @moduledoc """
  Business logic context for Prompt management in the Prompt Hub system.

  This context provides the interface between the database schemas and the LiveView
  components, handling all CRUD operations, variable processing, and prompt management.

  ## Features

  - CRUD operations for prompts (create, read, update, delete, list)
  - Variable extraction and storage during prompt creation/update
  - Draft/publish workflow with version management
  - Search and filtering capabilities (by tags, variables, engine)
  - Slug generation and uniqueness validation
  - Integration with variable parser, validator, and renderer modules

  ## Usage

      # Create a new prompt
      {:ok, prompt} = Prompts.create_prompt(%{
        title: "Welcome Message",
        body: "Hello {{NAME}}, welcome to {{PLATFORM}}!",
        tags: ["greeting", "onboarding"]
      }, "user123")

      # Publish a draft prompt
      {:ok, prompt} = Prompts.publish_prompt(prompt, "user123", "Initial version")

      # Search prompts
      results = Prompts.search_prompts(%{tags: ["greeting"], engine: "eex"})

  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Prompts.Renderer
  alias PrismaticWeb.Prompts.VariableValidator
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptRun
  alias PrismaticWeb.Schemas.PromptVersion

  @type prompt_filters :: %{
          optional(:search) => String.t(),
          optional(:tags) => [String.t()],
          optional(:engine) => String.t(),
          optional(:draft) => boolean(),
          optional(:created_by) => String.t()
        }

  @type pagination_opts :: %{
          optional(:page) => integer(),
          optional(:page_size) => integer(),
          optional(:sort_by) => atom(),
          optional(:sort_order) => :asc | :desc
        }

  # INTEGRATION_SEAM: External systems can extend search capabilities
  @doc """
  Creates a new prompt with automatic variable extraction.

  Extracts variables from the prompt body using VariableParser and stores
  them in the variables field for later validation and rendering.

  ## Examples

      iex> Prompts.create_prompt(%{
      ...>   title: "Greeting",
      ...>   body: "Hello {{NAME:string}}, age {{AGE:int=25}}"
      ...> }, "user123")
      {:ok, %Prompt{variables: %{"NAME" => %{"type" => "string", ...}, ...}}}

      iex> Prompts.create_prompt(%{title: ""}, "user123")
      {:error, %Ecto.Changeset{}}

  """
  @spec create_prompt(map(), String.t() | nil) :: {:ok, Prompt.t()} | {:error, Ecto.Changeset.t()}
  def create_prompt(attrs, created_by \\ nil) do
    attrs_with_user = Map.put(attrs, :created_by, created_by)

    # Generate slug if not provided
    attrs_with_slug =
      case Map.get(attrs_with_user, :slug) do
        nil -> Map.put(attrs_with_user, :slug, generate_slug(Map.get(attrs_with_user, :title)))
        slug -> Map.put(attrs_with_user, :slug, slug)
      end

    %Prompt{}
    |> Prompt.changeset(attrs_with_slug)
    |> Repo.insert()
  end

  @doc """
  Gets a prompt by ID with optional preloading.

  ## Examples

      iex> Prompts.get_prompt("prompt-id")
      %Prompt{}

      iex> Prompts.get_prompt("prompt-id", [:versions, :runs])
      %Prompt{versions: [...], runs: [...]}

      iex> Prompts.get_prompt("nonexistent")
      nil

  """
  @spec get_prompt(String.t(), [atom()]) :: Prompt.t() | nil
  def get_prompt(id, preload \\ []) do
    Prompt
    |> preload(^preload)
    |> Repo.get(id)
  end

  @doc """
  Gets a prompt by slug with optional preloading.

  ## Examples

      iex> Prompts.get_prompt_by_slug("welcome-message")
      %Prompt{}

      iex> Prompts.get_prompt_by_slug("nonexistent")
      nil

  """
  @spec get_prompt_by_slug(String.t(), [atom()]) :: Prompt.t() | nil
  def get_prompt_by_slug(slug, preload \\ []) do
    Prompt
    |> where([p], p.slug == ^slug)
    |> preload(^preload)
    |> Repo.one()
  end

  @doc """
  Updates an existing prompt with variable re-extraction.

  Re-extracts variables from the updated body and updates the variables field.
  Increments version number if body or title changed and prompt is not a draft.

  ## Examples

      iex> Prompts.update_prompt(prompt, %{title: "New Title"}, "user123")
      {:ok, %Prompt{}}

      iex> Prompts.update_prompt(prompt, %{title: ""}, "user123")
      {:error, %Ecto.Changeset{}}

  """
  @spec update_prompt(Prompt.t(), map(), String.t() | nil) :: {:ok, Prompt.t()} | {:error, Ecto.Changeset.t()}
  def update_prompt(%Prompt{} = prompt, attrs, updated_by \\ nil) do
    attrs_with_user = Map.put(attrs, :updated_by, updated_by)

    prompt
    |> Prompt.update_changeset(attrs_with_user)
    |> Repo.update()
  end

  @doc """
  Publishes a draft prompt and creates a version snapshot.

  Changes the prompt from draft to published status and creates an immutable
  version record for audit trail and rollback capabilities.

  ## Examples

      iex> Prompts.publish_prompt(draft_prompt, "user123", "Initial version")
      {:ok, %Prompt{draft: false, version: 1}}

      iex> Prompts.publish_prompt(already_published, "user123")
      {:error, "Prompt is already published"}

  """
  @spec publish_prompt(Prompt.t(), String.t() | nil, String.t() | nil) ::
          {:ok, Prompt.t()} | {:error, String.t() | Ecto.Changeset.t()}
  def publish_prompt(prompt, published_by \\ nil, change_summary \\ nil)

  @spec publish_prompt(term(), term(), term()) :: term()
  def publish_prompt(%Prompt{draft: false}, _published_by, _change_summary) do
    {:error, "Prompt is already published"}
  end

  @spec publish_prompt(term(), term(), term()) :: term()
  def publish_prompt(%Prompt{} = prompt, published_by, change_summary) do
    Repo.transaction(fn ->
      # Update prompt to published status
      case prompt
           |> Prompt.publish_changeset(%{updated_by: published_by})
           |> Repo.update() do
        {:ok, updated_prompt} ->
          # Create version snapshot
          version_number = "#{updated_prompt.version}.0.0"

          case create_version_snapshot(updated_prompt, version_number, published_by, change_summary) do
            {:ok, _version} -> updated_prompt
            {:error, changeset} -> Repo.rollback(changeset)
          end

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end

  @doc """
  Deletes a prompt and all associated data.

  Removes the prompt, its versions, and runs. This operation cannot be undone.

  ## Examples

      iex> Prompts.delete_prompt(prompt)
      {:ok, %Prompt{}}

      iex> Prompts.delete_prompt(nonexistent_prompt)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_prompt(Prompt.t()) :: {:ok, Prompt.t()} | {:error, Ecto.Changeset.t()}
  def delete_prompt(%Prompt{} = prompt) do
    Repo.delete(prompt)
  end

  @doc """
  Lists prompts with filtering, sorting, and pagination.

  ## Examples

      iex> Prompts.list_prompts()
      [%Prompt{}, ...]

      iex> Prompts.list_prompts(%{tags: ["greeting"]}, %{page: 2, page_size: 10})
      [%Prompt{}, ...]

      iex> Prompts.list_prompts(%{search: "welcome"}, %{sort_by: :title})
      [%Prompt{}, ...]

  """
  @spec list_prompts(prompt_filters(), pagination_opts()) :: [Prompt.t()]
  def list_prompts(filters \\ %{}, opts \\ %{}) do
    Prompt
    |> apply_filters(filters)
    |> apply_sorting(opts)
    |> apply_pagination(opts)
    |> Repo.all()
  end

  @doc """
  Searches prompts with advanced filtering capabilities.

  Supports full-text search across title, description, and body fields,
  as well as filtering by tags, engine, draft status, and creator.

  ## Examples

      iex> Prompts.search_prompts(%{search: "welcome message"})
      [%Prompt{}, ...]

      iex> Prompts.search_prompts(%{tags: ["greeting", "onboarding"], engine: "eex"})
      [%Prompt{}, ...]

  """
  @spec search_prompts(prompt_filters(), pagination_opts()) :: [Prompt.t()]
  def search_prompts(filters \\ %{}, opts \\ %{}) do
    list_prompts(filters, opts)
  end

  @doc """
  Counts prompts matching the given filters.

  ## Examples

      iex> Prompts.count_prompts()
      42

      iex> Prompts.count_prompts(%{draft: false})
      35

  """
  @spec count_prompts(prompt_filters()) :: integer()
  def count_prompts(filters \\ %{}) do
    Prompt
    |> apply_filters(filters)
    |> select([p], count(p.id))
    |> Repo.one()
  end

  @doc """
  Renders a prompt with the given variables using the Renderer module.

  Validates variables and renders the prompt body with type coercion and safety checks.

  ## Examples

      iex> Prompts.render_prompt(prompt, %{"NAME" => "John", "AGE" => "25"})
      {:ok, "Hello John, you are 25 years old"}

      iex> Prompts.render_prompt(prompt, %{})
      {:error, %{"NAME" => "is required"}}

  """
  @spec render_prompt(Prompt.t(), map(), keyword()) :: {:ok, String.t()} | {:error, String.t() | map()}
  def render_prompt(%Prompt{} = prompt, variables \\ %{}, opts \\ []) do
    Renderer.render(prompt.body, variables, opts)
  end

  @doc """
  Renders a prompt in preview mode with error placeholders.

  Used for editor previews where we want to show rendered content even
  when some variables are missing or invalid.

  ## Examples

      iex> Prompts.preview_prompt(prompt, %{"NAME" => "John"})
      {:ok, "Hello John, age [MISSING: AGE]"}

  """
  @spec preview_prompt(Prompt.t(), map(), keyword()) :: {:ok, String.t()}
  def preview_prompt(%Prompt{} = prompt, variables \\ %{}, opts \\ []) do
    Renderer.preview(prompt.body, variables, opts)
  end

  @doc """
  Executes a prompt and creates a run record for tracking.

  Starts prompt execution with comprehensive tracking including status updates,
  usage metrics, and error handling.

  ## Examples

      iex> Prompts.execute_prompt(prompt, %{"NAME" => "John"}, "agent", "agent-123")
      {:ok, %PromptRun{status: :pending}}

  """
  @spec execute_prompt(Prompt.t(), map(), String.t(), String.t() | nil, map()) ::
          {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  @spec execute_prompt(term(), term(), term(), term()) :: term()
  def execute_prompt(%Prompt{} = prompt, variables, executor_type, executor_ref \\ nil, metadata \\ %{}) do
    # INTEGRATION_SEAM: This will be implemented by the PromptRuns context
    # For now, create a basic run record
    run_attrs = %{
      prompt_id: prompt.id,
      executor_type: executor_type,
      executor_ref: executor_ref,
      vars: variables,
      metadata: metadata,
      status: :pending
    }

    %PromptRun{}
    |> PromptRun.changeset(run_attrs)
    |> Repo.insert()
  end

  @doc """
  Gets analytics data for a prompt including usage statistics.

  Returns comprehensive analytics including run counts, success rates,
  average latency, and cost metrics.

  ## Examples

      iex> Prompts.get_prompt_analytics(prompt_id, %{days: 30})
      %{
        total_runs: 150,
        success_rate: 0.96,
        avg_latency_ms: 1250,
        total_cost_usd: 2.45,
        runs_by_day: [...]
      }

  """
  @spec get_prompt_analytics(String.t(), map()) :: map()
  def get_prompt_analytics(prompt_id, opts \\ %{}) do
    days = Map.get(opts, :days, 30)
    since = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)

    # INTEGRATION_SEAM: This will be enhanced with proper analytics queries
    base_query = from(r in PromptRun, where: r.prompt_id == ^prompt_id and r.inserted_at >= ^since)

    total_runs = Repo.aggregate(base_query, :count, :id)
    successful_runs = Repo.aggregate(from(r in base_query, where: r.status == :completed), :count, :id)

    success_rate = if total_runs > 0, do: successful_runs / total_runs, else: 0.0

    # Calculate average latency from completed runs (stored in usage map)
    avg_latency_ms =
      if total_runs > 0 do
        case Repo.one(
               from(r in base_query,
                 where: r.status == :completed and fragment("?->>'latency_ms' IS NOT NULL", r.usage),
                 select: avg(fragment("(?->>'latency_ms')::float", r.usage))
               )
             ) do
          nil -> 0
          avg -> Float.round(avg, 1)
        end
      else
        0
      end

    # Calculate total cost from usage data
    total_cost_usd =
      if total_runs > 0 do
        case Repo.one(
               from(r in base_query,
                 where: r.status == :completed and fragment("?->>'cost_usd' IS NOT NULL", r.usage),
                 select: sum(fragment("(?->>'cost_usd')::numeric", r.usage))
               )
             ) do
          nil -> 0.0
          %Decimal{} = total -> Decimal.to_float(total)
          total when is_number(total) -> Float.round(total, 4)
        end
      else
        0.0
      end

    # Calculate daily breakdown - shows runs per day over the period
    runs_by_day =
      if total_runs > 0 do
        Repo.all(
          from(r in base_query,
            group_by: fragment("DATE(?)", r.inserted_at),
            select: %{
              date: fragment("DATE(?)", r.inserted_at),
              runs: count(r.id)
            },
            order_by: [asc: fragment("DATE(?)", r.inserted_at)],
            limit: 1000
          )
        )
      else
        []
      end

    %{
      total_runs: total_runs,
      successful_runs: successful_runs,
      success_rate: success_rate,
      avg_latency_ms: avg_latency_ms,
      total_cost_usd: total_cost_usd,
      runs_by_day: runs_by_day,
      period_days: days
    }
  end

  @doc """
  Validates prompt variables without rendering.

  Useful for form validation before attempting to render or execute.

  ## Examples

      iex> Prompts.validate_prompt_variables(prompt, %{"NAME" => "John"})
      {:ok, %{"NAME" => "John"}}

      iex> Prompts.validate_prompt_variables(prompt, %{})
      {:error, %{"NAME" => "is required"}}

  """
  @spec validate_prompt_variables(Prompt.t(), map()) :: {:ok, map()} | {:error, map()}
  def validate_prompt_variables(%Prompt{variables: variables}, provided_vars) do
    VariableValidator.validate_variables(variables, provided_vars)
  end

  @doc """
  Gets prompts by tag with optional filtering.

  ## Examples

      iex> Prompts.get_prompts_by_tag("greeting")
      [%Prompt{}, ...]

      iex> Prompts.get_prompts_by_tag("greeting", %{draft: false})
      [%Prompt{}, ...]

  """
  @spec get_prompts_by_tag(String.t(), prompt_filters()) :: [Prompt.t()]
  def get_prompts_by_tag(tag, filters \\ %{}) when is_binary(tag) do
    filters_with_tag = Map.put(filters, :tags, [tag])
    list_prompts(filters_with_tag)
  end

  @doc """
  Gets all unique tags used across prompts.

  ## Examples

      iex> Prompts.get_all_tags()
      ["greeting", "onboarding", "support", ...]

      iex> Prompts.get_all_tags(%{draft: false})
      ["greeting", "support", ...]

  """
  @spec get_all_tags(prompt_filters()) :: [String.t()]
  def get_all_tags(filters \\ %{}) do
    Prompt
    |> apply_filters(filters)
    |> select([p], fragment("unnest(?)", p.tags))
    |> distinct(true)
    |> limit(1000)
    |> Repo.all()
    |> Enum.sort()
  end

  # Private helper functions

  defp generate_slug(title) when is_binary(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  defp generate_slug(_), do: "untitled-#{System.unique_integer([:positive])}"

  defp create_version_snapshot(prompt, version_number, published_by, change_summary) do
    prompt
    |> PromptVersion.from_prompt(version_number, published_by, change_summary)
    |> Repo.insert()
  end

  defp apply_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc ->
      apply_filter(acc, key, value)
    end)
  end

  defp apply_filter(query, :search, search_term) when is_binary(search_term) and search_term != "" do
    search_pattern = "%#{search_term}%"

    from(p in query,
      where:
        ilike(p.title, ^search_pattern) or
          ilike(p.description, ^search_pattern) or
          ilike(p.body, ^search_pattern)
    )
  end

  defp apply_filter(query, :tags, tags) when is_list(tags) and tags != [] do
    from(p in query, where: fragment("? && ?", p.tags, ^tags))
  end

  defp apply_filter(query, :engine, engine) when is_binary(engine) do
    from(p in query, where: p.engine == ^engine)
  end

  defp apply_filter(query, :draft, draft) when is_boolean(draft) do
    from(p in query, where: p.draft == ^draft)
  end

  defp apply_filter(query, :created_by, created_by) when is_binary(created_by) do
    from(p in query, where: p.created_by == ^created_by)
  end

  defp apply_filter(query, _key, _value), do: query

  defp apply_sorting(query, opts) do
    sort_by = Map.get(opts, :sort_by, :updated_at)
    sort_order = Map.get(opts, :sort_order, :desc)

    case sort_order do
      :asc -> from(p in query, order_by: [asc: field(p, ^sort_by)])
      :desc -> from(p in query, order_by: [desc: field(p, ^sort_by)])
    end
  end

  defp apply_pagination(query, opts) do
    page = Map.get(opts, :page, 1)
    page_size = Map.get(opts, :page_size, 20)

    offset = (page - 1) * page_size

    from(p in query, limit: ^page_size, offset: ^offset)
  end
end
