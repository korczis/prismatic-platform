defmodule PrismaticWeb.PromptApiController do
  @moduledoc """
  REST API controller for Prompt CRUD operations.

  Provides JSON API endpoints for:
  - Listing prompts with filtering/pagination
  - Getting prompt details
  - Creating/updating/deleting prompts
  - Testing/previewing prompts
  - Version management
  - Analytics and usage tracking

  ## Authentication

  All endpoints require valid API token in Authorization header:
  `Authorization: Bearer <token>`

  ## Examples

      # List all prompts
      GET /api/v1/prompts

      # Get specific prompt
      GET /api/v1/prompts/:id

      # Create prompt
      POST /api/v1/prompts
      {
        "prompt": {
          "title": "My Prompt",
          "content": "Hello {{name}}",
          "params": {"name": {"type": "string", "required": true}}
        }
      }

      # Test prompt
      POST /api/v1/prompts/:id/test
      {"params": {"name": "World"}}

  """

  use PrismaticWeb, :controller

  import Ecto.Query, warn: false

  alias Prismatic.Prompts.DSL
  alias Prismatic.Repo.Pagination
  alias PrismaticWeb.PromptAnalytics
  alias PrismaticWeb.PromptLibrary
  alias PrismaticWeb.Schemas.LlmPrompts

  action_fallback PrismaticWeb.FallbackController

  # ============================================================================
  # List & Search
  # ============================================================================

  @doc """
  Lists all prompts with optional filtering and pagination.

  ## Query Parameters

  - `page` - Page number (default: 1)
  - `per_page` - Items per page (default: 20, max: 100)
  - `search` - Text search across title/description
  - `tags` - Filter by tags (comma-separated)
  - `status` - Filter by status (draft|published|archived)
  - `sort` - Sort field (created_at|updated_at|title)
  - `order` - Sort order (asc|desc)

  ## Response

      {
        "data": [
          {
            "id": "uuid",
            "title": "My Prompt",
            "description": "...",
            "status": "published",
            "tags": ["greeting"],
            "created_at": "2025-10-04T12:00:00Z",
            "updated_at": "2025-10-04T12:00:00Z"
          }
        ],
        "meta": {
          "total": 100,
          "page": 1,
          "per_page": 20,
          "total_pages": 5
        }
      }

  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    page = String.to_integer(params["page"] || "1")
    per_page = min(String.to_integer(params["per_page"] || "20"), 100)

    query =
      LlmPrompts
      |> apply_filters(params)
      |> apply_search(params["search"])
      |> apply_sorting(params["sort"], params["order"])

    # Use Prismatic.Repo.Pagination for standardized pagination
    page_info = Pagination.paginate(query, page: page, page_size: per_page)

    conn
    |> put_status(:ok)
    |> json(%{
      data: Enum.map(page_info.entries, &prompt_json/1),
      meta: %{
        total: page_info.total_entries,
        page: page_info.page,
        per_page: page_info.page_size,
        total_pages: page_info.total_pages
      }
    })
  end

  @doc """
  Gets a single prompt by ID.

  ## Response

      {
        "data": {
          "id": "uuid",
          "title": "My Prompt",
          "description": "...",
          "content": "Hello {{name}}",
          "params": {
            "name": {
              "type": "string",
              "required": true,
              "description": "User name"
            }
          },
          "fragments": [],
          "overlays": [],
          "constraints": [],
          "status": "published",
          "tags": ["greeting"],
          "metadata": {},
          "created_at": "2025-10-04T12:00:00Z",
          "updated_at": "2025-10-04T12:00:00Z",
          "version": "1.0.0"
        }
      }

  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case PromptLibrary.get_prompt(id) do
      {:ok, prompt} ->
        conn
        |> put_status(:ok)
        |> json(%{data: prompt_detail_json(prompt)})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})
    end
  end

  # ============================================================================
  # Create & Update
  # ============================================================================

  @doc """
  Creates a new prompt.

  ## Request Body

      {
        "prompt": {
          "title": "My Prompt",
          "description": "A sample prompt",
          "content": "Hello {{name}}",
          "params": {
            "name": {"type": "string", "required": true}
          },
          "tags": ["greeting"],
          "status": "draft"
        }
      }

  ## Response

      {
        "data": {
          "id": "uuid",
          ...
        }
      }

  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"prompt" => prompt_params}) do
    with {:ok, prompt} <- PromptLibrary.create_prompt(prompt_params),
         :ok <- PromptAnalytics.track_creation(prompt.id, get_current_user(conn)) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/prompts/#{prompt.id}")
      |> json(%{data: prompt_detail_json(prompt)})
    else
      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: format_changeset_errors(changeset)})
    end
  end

  @doc """
  Updates an existing prompt.

  ## Request Body

      {
        "prompt": {
          "title": "Updated Title",
          "content": "Updated {{content}}",
          ...
        }
      }

  ## Response

      {
        "data": {
          "id": "uuid",
          ...
        }
      }

  """
  @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update(conn, %{"id" => id, "prompt" => prompt_params}) do
    with {:ok, existing} <- PromptLibrary.get_prompt(id),
         {:ok, updated} <- PromptLibrary.update_prompt(existing, prompt_params),
         :ok <- PromptAnalytics.track_update(updated.id, get_current_user(conn)) do
      conn
      |> put_status(:ok)
      |> json(%{data: prompt_detail_json(updated)})
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: format_changeset_errors(changeset)})
    end
  end

  @doc """
  Deletes a prompt.

  ## Response

      {
        "data": {
          "id": "uuid",
          "deleted": true
        }
      }

  """
  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, _deleted} <- PromptLibrary.delete_prompt(prompt),
         :ok <- PromptAnalytics.track_deletion(id, get_current_user(conn)) do
      conn
      |> put_status(:ok)
      |> json(%{data: %{id: id, deleted: true}})
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})
    end
  end

  # ============================================================================
  # Testing & Preview
  # ============================================================================

  @doc """
  Tests a prompt with given parameters (dry-run).

  ## Request Body

      {
        "params": {
          "name": "World",
          "greeting": "Hello"
        }
      }

  ## Response

      {
        "data": {
          "rendered": "Hello World! How are you today?",
          "params_used": {
            "name": "World",
            "greeting": "Hello"
          },
          "warnings": [],
          "execution_time_ms": 5
        }
      }

  """
  @spec test(term(), term(), term()) :: term()
  def test(conn, %{"id" => id, "params" => params}) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, rendered} <- DSL.render(prompt, params) do
      execution_time = System.monotonic_time(:millisecond) - start_time

      # Track test execution
      PromptAnalytics.track_test(id, params, rendered, get_current_user(conn))

      conn
      |> put_status(:ok)
      |> json(%{
        data: %{
          rendered: rendered,
          params_used: params,
          warnings: [],
          execution_time_ms: execution_time
        }
      })
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})

      {:error, validation_errors} when is_list(validation_errors) ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{errors: validation_errors})
    end
  end

  @doc """
  Executes a prompt with real LLM call.

  ## Request Body

      {
        "params": {
          "name": "World"
        },
        "provider": "openai",
        "model": "gpt-4",
        "options": {
          "temperature": 0.7,
          "max_tokens": 1000
        }
      }

  ## Response

      {
        "data": {
          "execution_id": "uuid",
          "result": "AI generated response...",
          "usage": {
            "prompt_tokens": 50,
            "completion_tokens": 100,
            "total_tokens": 150
          },
          "execution_time_ms": 1500
        }
      }

  """
  @spec execute(term(), term()) :: term()
  def execute(conn, %{"id" => id} = params) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, rendered} <- DSL.render(prompt, params["params"] || %{}),
         {:ok, result} <- execute_with_llm(rendered, params) do
      execution_time = System.monotonic_time(:millisecond) - start_time

      execution_id = Ecto.UUID.generate()

      # Track execution
      PromptAnalytics.track_execution(
        id,
        execution_id,
        params["params"],
        result,
        execution_time,
        get_current_user(conn)
      )

      conn
      |> put_status(:ok)
      |> json(%{
        data: %{
          execution_id: execution_id,
          result: result.content,
          usage: result.usage,
          execution_time_ms: execution_time
        }
      })
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  # ============================================================================
  # Version Management
  # ============================================================================

  @doc """
  Lists all versions of a prompt.

  ## Response

      {
        "data": [
          {
            "version": "1.0.0",
            "checksum": "abc123...",
            "author": "user@example.com",
            "message": "Initial version",
            "created_at": "2025-10-04T12:00:00Z"
          },
          ...
        ]
      }

  """
  @spec versions(term(), term()) :: term()
  def versions(conn, %{"id" => id}) do
    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, versions} <- PromptLibrary.list_versions(prompt.id) do
      conn
      |> put_status(:ok)
      |> json(%{
        data: Enum.map(versions, &version_json/1)
      })
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})
    end
  end

  @doc """
  Gets a specific version of a prompt.

  ## Response

      {
        "data": {
          "version": "1.0.0",
          "content": "Hello {{name}}",
          "checksum": "abc123...",
          ...
        }
      }

  """
  @spec show_version(term(), term(), term()) :: term()
  def show_version(conn, %{"id" => id, "version" => version}) do
    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, version_data} <- PromptLibrary.get_version(prompt.id, version) do
      conn
      |> put_status(:ok)
      |> json(%{data: version_detail_json(version_data)})
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Version not found"})
    end
  end

  @doc """
  Creates a new version of a prompt.

  ## Request Body

      {
        "version": {
          "version": "1.1.0",
          "message": "Added new parameter",
          "author": "user@example.com"
        }
      }

  ## Response

      {
        "data": {
          "version": "1.1.0",
          ...
        }
      }

  """
  @spec create_version(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_version(conn, %{"id" => id, "version" => version_params}) do
    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         # Add current user to version params for create_version/2
         enriched_params = Map.put(version_params, "user_id", get_current_user(conn)[:id]),
         {:ok, version} <-
           PromptLibrary.create_version(
             prompt.id,
             enriched_params
           ) do
      conn
      |> put_status(:created)
      |> json(%{data: version_json(version)})
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  # ============================================================================
  # Analytics
  # ============================================================================

  @doc """
  Gets analytics for a prompt.

  ## Query Parameters

  - `start_date` - Start date for analytics (ISO 8601)
  - `end_date` - End date for analytics (ISO 8601)
  - `granularity` - Time granularity (hour|day|week|month)

  ## Response

      {
        "data": {
          "total_executions": 1000,
          "total_tests": 500,
          "avg_execution_time_ms": 1500,
          "success_rate": 0.95,
          "usage_over_time": [
            {"date": "2025-10-01", "count": 100},
            ...
          ],
          "top_users": [
            {"user": "user@example.com", "count": 50},
            ...
          ]
        }
      }

  """
  @spec analytics(term(), term()) :: term()
  def analytics(conn, %{"id" => id} = params) do
    with {:ok, prompt} <- PromptLibrary.get_prompt(id),
         {:ok, analytics} <-
           PromptAnalytics.get_analytics(
             prompt.id,
             parse_date_range(params)
           ) do
      conn
      |> put_status(:ok)
      |> json(%{data: analytics})
    else
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Prompt not found"})
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp apply_filters(query, params) do
    query
    |> maybe_filter_by_status(params["status"])
    |> maybe_filter_by_tags(params["tags"])
  end

  defp maybe_filter_by_status(query, nil), do: query

  defp maybe_filter_by_status(query, status) do
    from(p in query, where: p.status == ^status)
  end

  defp maybe_filter_by_tags(query, nil), do: query

  defp maybe_filter_by_tags(query, tags_str) do
    tags = tags_str |> String.split(",") |> Enum.map(&String.trim/1)
    from(p in query, where: fragment("? && ?", p.tags, ^tags))
  end

  defp apply_search(query, nil), do: query

  defp apply_search(query, search) do
    search_pattern = "%#{search}%"

    from(p in query,
      where:
        ilike(p.title, ^search_pattern) or
          ilike(p.description, ^search_pattern)
    )
  end

  defp apply_sorting(query, nil, _order), do: query

  defp apply_sorting(query, sort, order) do
    direction = if order == "desc", do: :desc, else: :asc
    sort_field = String.to_existing_atom(sort)
    from(p in query, order_by: [{^direction, field(p, ^sort_field)}])
  end

  defp prompt_json(prompt) do
    %{
      id: prompt.id,
      title: prompt.title,
      description: prompt.description,
      status: prompt.status,
      tags: prompt.tags,
      created_at: prompt.inserted_at,
      updated_at: prompt.updated_at
    }
  end

  defp prompt_detail_json(prompt) do
    Map.merge(prompt_json(prompt), %{
      content: prompt.content,
      params: prompt.params,
      fragments: prompt.fragments,
      overlays: prompt.overlays,
      constraints: prompt.constraints,
      metadata: prompt.metadata,
      version: prompt.version
    })
  end

  defp version_json(version) do
    %{
      version: version.version,
      checksum: version.checksum,
      author: version.author,
      message: version.message,
      created_at: version.created_at
    }
  end

  defp version_detail_json(version) do
    Map.merge(version_json(version), %{
      content: version.content,
      metadata: version.metadata
    })
  end

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  defp get_current_user(conn) do
    conn.assigns[:current_user] || %{id: "anonymous", email: "anonymous@local"}
  end

  defp parse_date_range(params) do
    %{
      start_date: params["start_date"] || Date.add(Date.utc_today(), -30),
      end_date: params["end_date"] || Date.utc_today(),
      granularity: params["granularity"] || "day"
    }
  end

  defp execute_with_llm(rendered_prompt, params) do
    _provider = params["provider"] || "openai"
    _model = params["model"] || "gpt-4"
    _options = params["options"] || %{}

    # This would integrate with the LLM module
    # For now, return mock response
    {:ok,
     %{
       content: "Mock LLM response for: #{rendered_prompt}",
       usage: %{
         prompt_tokens: 50,
         completion_tokens: 100,
         total_tokens: 150
       }
     }}
  end
end
