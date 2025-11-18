defmodule PrismaticWeb.SocietiesApiController do
  @moduledoc """
  API controller for Societies management.

  Provides REST endpoints for managing agent societies, members, tasks,
  and runtime coordination through a comprehensive API interface.

  All endpoints follow OpenAPI 3.0 specification and include proper
  error handling, validation, and telemetry emission.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Prismatic.Societies
  alias PrismaticWeb.Schemas.SocietiesSchemas

  # Security: Whitelist for society member roles (prevents atom exhaustion)
  @valid_member_roles ~w(leader coordinator specialist observer admin moderator)a

  action_fallback PrismaticWeb.FallbackController

  ## Society Management

  @doc """
  Lists all societies.
  """
  operation(:index,
    summary: "List societies",
    description: "Returns a list of all agent societies with optional filtering",
    parameters: [
      type: [in: :query, description: "Filter by society type", schema: %OpenApiSpex.Schema{type: :string}],
      status: [in: :query, description: "Filter by society status", schema: %OpenApiSpex.Schema{type: :string}],
      limit: [
        in: :query,
        description: "Maximum number of results",
        schema: %OpenApiSpex.Schema{type: :integer, default: 50}
      ]
    ],
    responses: [
      ok: {"Societies list", "application/json", SocietiesSchemas.SocietiesResponse}
    ]
  )

  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    # Apply filters if provided
    societies =
      case params do
        %{"type" => type} when type != "" ->
          Enum.filter(Societies.list_societies(), &(to_string(&1.type) == type))

        %{"status" => status} when status != "" ->
          Enum.filter(Societies.list_societies(), &(to_string(&1.status) == status))

        _ ->
          Societies.list_societies()
      end

    # Apply limit
    limit = String.to_integer(params["limit"] || "50")
    societies = Enum.take(societies, limit)

    # Get statistics
    stats = Societies.get_stats()

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :api, :index],
      %{count: length(societies)},
      %{filters: Map.take(params, ["type", "status", "limit"])}
    )

    render(conn, :index, %{societies: societies, stats: stats})
  end

  @doc """
  Creates a new society.
  """
  operation(:create,
    summary: "Create society",
    description: "Creates a new agent society",
    request_body: {"Society creation parameters", "application/json", SocietiesSchemas.CreateSocietyRequest},
    responses: [
      created: {"Society created", "application/json", SocietiesSchemas.SocietyResponse},
      unprocessable_entity: {"Validation errors", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, %{"society" => society_params}) do
    case Societies.create_society(society_params) do
      {:ok, society} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :api, :created],
          %{count: 1},
          %{society_id: society.id, type: society.type}
        )

        conn
        |> put_status(:created)
        |> render(:show, %{society: society})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{changeset: changeset})
    end
  end

  @doc """
  Shows a specific society.
  """
  operation(:show,
    summary: "Get society",
    description: "Returns details for a specific society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Society details", "application/json", SocietiesSchemas.SocietyResponse},
      not_found: {"Society not found", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    society = Societies.get_society!(id)
    stats = Societies.get_society_stats(id)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :api, :show],
      %{count: 1},
      %{society_id: id}
    )

    render(conn, :show, %{society: society, stats: stats})
  end

  @doc """
  Updates a society.
  """
  operation(:update,
    summary: "Update society",
    description: "Updates an existing society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    request_body: {"Society update parameters", "application/json", SocietiesSchemas.UpdateSocietyRequest},
    responses: [
      ok: {"Society updated", "application/json", SocietiesSchemas.SocietyResponse},
      not_found: {"Society not found", "application/json", SocietiesSchemas.ErrorResponse},
      unprocessable_entity: {"Validation errors", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec update(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def update(conn, %{"id" => id, "society" => society_params}) do
    society = Societies.get_society!(id)

    case Societies.update_society(society, society_params) do
      {:ok, updated_society} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :api, :updated],
          %{count: 1},
          %{society_id: id}
        )

        render(conn, :show, %{society: updated_society})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{changeset: changeset})
    end
  end

  @doc """
  Deletes a society.
  """
  operation(:delete,
    summary: "Delete society",
    description: "Deletes a society and all associated data",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      no_content: "Society deleted",
      not_found: {"Society not found", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec delete(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def delete(conn, %{"id" => id}) do
    society = Societies.get_society!(id)

    case Societies.delete_society(society) do
      {:ok, _deleted_society} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :api, :deleted],
          %{count: 1},
          %{society_id: id}
        )

        send_resp(conn, :no_content, "")

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{changeset: changeset})
    end
  end

  ## Member Management

  @doc """
  Lists society members.
  """
  operation(:list_members,
    summary: "List society members",
    description: "Returns all members of a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Society members", "application/json", SocietiesSchemas.MembersResponse}
    ]
  )

  @spec list_members(term(), term()) :: list()
  def list_members(conn, %{"id" => id}) do
    society = Societies.get_society!(id)
    members = Societies.list_members(society)

    render(conn, :members, %{members: members})
  end

  @doc """
  Adds a member to a society.
  """
  operation(:add_member,
    summary: "Add society member",
    description: "Adds an agent as a member of a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    request_body: {"Member details", "application/json", SocietiesSchemas.AddMemberRequest},
    responses: [
      created: {"Member added", "application/json", SocietiesSchemas.MemberResponse},
      unprocessable_entity: {"Validation errors", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec add_member(term(), term(), term(), term()) :: term()
  def add_member(conn, %{"id" => id, "agent_id" => agent_id, "role" => role}) do
    society = Societies.get_society!(id)
    # Security: Validate role against whitelist
    role_atom = Support.AtomValidator.validate_atom(role, @valid_member_roles, :specialist)

    case Societies.add_member(society, agent_id, role_atom) do
      {:ok, member} ->
        conn
        |> put_status(:created)
        |> render(:member, %{member: member})

      {:error, changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{changeset: changeset})
    end
  end

  @doc """
  Removes a member from a society.
  """
  operation(:remove_member,
    summary: "Remove society member",
    description: "Removes an agent from a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}],
      agent_id: [in: :path, description: "Agent ID", schema: %OpenApiSpex.Schema{type: :string}]
    ],
    responses: [
      no_content: "Member removed",
      not_found: {"Member not found", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec remove_member(term(), term(), term()) :: term()
  def remove_member(conn, %{"id" => id, "agent_id" => agent_id}) do
    society = Societies.get_society!(id)

    case Societies.remove_member(society, agent_id) do
      {:ok, _member} ->
        send_resp(conn, :no_content, "")

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> render(:error, %{error: "Member not found"})
    end
  end

  ## Task and Investigation Management

  @doc """
  Lists society tasks.
  """
  operation(:list_tasks,
    summary: "List society tasks",
    description: "Returns all tasks for a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}],
      status: [in: :query, description: "Filter by task status", schema: %OpenApiSpex.Schema{type: :string}],
      limit: [
        in: :query,
        description: "Maximum number of results",
        schema: %OpenApiSpex.Schema{type: :integer, default: 20}
      ]
    ],
    responses: [
      ok: {"Society tasks", "application/json", SocietiesSchemas.TasksResponse}
    ]
  )

  @spec list_tasks(term(), term()) :: list()
  def list_tasks(conn, %{"id" => id} = params) do
    society = Societies.get_society!(id)

    opts = []
    opts = if params["status"], do: [{:status, params["status"]} | opts], else: opts
    opts = if params["limit"], do: [{:limit, String.to_integer(params["limit"])} | opts], else: opts

    tasks = Societies.list_tasks(society, opts)

    render(conn, :tasks, %{tasks: tasks})
  end

  @doc """
  Starts an investigation.
  """
  operation(:start_investigation,
    summary: "Start investigation",
    description: "Starts a new investigation for a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    request_body: {"Investigation parameters", "application/json", SocietiesSchemas.StartInvestigationRequest},
    responses: [
      created: {"Investigation started", "application/json", SocietiesSchemas.InvestigationResponse},
      unprocessable_entity: {"Validation errors", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec start_investigation(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation(conn, %{"id" => id} = params) do
    case Societies.start_investigation(id, params) do
      {:ok, investigation_id} ->
        investigation = Societies.get_society!(investigation_id)

        conn
        |> put_status(:created)
        |> render(:investigation, %{investigation: investigation})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{error: reason})
    end
  end

  @doc """
  Gets investigation details.
  """
  operation(:get_investigation,
    summary: "Get investigation",
    description: "Returns details for a specific investigation",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}],
      investigation_id: [
        in: :path,
        description: "Investigation ID",
        schema: %OpenApiSpex.Schema{type: :string, format: :uuid}
      ]
    ],
    responses: [
      ok: {"Investigation details", "application/json", SocietiesSchemas.InvestigationResponse},
      not_found: {"Investigation not found", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec get_investigation(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_investigation(conn, %{"id" => _society_id, "investigation_id" => investigation_id}) do
    # Get investigation task
    case Prismatic.Repo.get(SocietyTask, investigation_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> render(:error, %{error: "Investigation not found"})

      task ->
        render(conn, :investigation, %{investigation: task})
    end
  end

  ## Runtime Management

  @doc """
  Starts society runtime.
  """
  operation(:start_runtime,
    summary: "Start society runtime",
    description: "Starts the runtime coordinator for a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Runtime started", "application/json", SocietiesSchemas.RuntimeResponse},
      unprocessable_entity: {"Runtime start failed", "application/json", SocietiesSchemas.ErrorResponse}
    ]
  )

  @spec start_runtime(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_runtime(conn, %{"id" => id}) do
    case Societies.start_runtime(id) do
      {:ok, pid} ->
        render(conn, :runtime, %{
          society_id: id,
          status: :running,
          pid: inspect(pid),
          started_at: DateTime.utc_now()
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, %{error: reason})
    end
  end

  @doc """
  Stops society runtime.
  """
  operation(:stop_runtime,
    summary: "Stop society runtime",
    description: "Stops the runtime coordinator for a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Runtime stopped", "application/json", SocietiesSchemas.RuntimeResponse}
    ]
  )

  @spec stop_runtime(term(), term()) :: :ok
  def stop_runtime(conn, %{"id" => id}) do
    Societies.stop_runtime(id)

    render(conn, :runtime, %{
      society_id: id,
      status: :stopped,
      stopped_at: DateTime.utc_now()
    })
  end

  @doc """
  Gets society runtime status.
  """
  operation(:runtime_status,
    summary: "Get runtime status",
    description: "Returns the current runtime status for a society",
    parameters: [
      id: [in: :path, description: "Society ID", schema: %OpenApiSpex.Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Runtime status", "application/json", SocietiesSchemas.RuntimeResponse}
    ]
  )

  @spec runtime_status(term(), term()) :: term()
  def runtime_status(conn, %{"id" => id}) do
    running =
      case Prismatic.Societies.Runtime.SocietyRegistry.lookup_society(id) do
        {:ok, pid} ->
          %{status: :running, pid: inspect(pid)}

        {:error, :not_found} ->
          %{status: :stopped}
      end

    render(conn, :runtime, Map.put(running, :society_id, id))
  end

  ## JSON Views

  @spec render(term(), term(), term()) :: term()
  def render("index.json", %{societies: societies, stats: stats}) do
    %{
      data: Enum.map(societies, &society_json/1),
      stats: stats,
      count: length(societies)
    }
  end

  @spec render(term(), term(), term()) :: term()
  def render("show.json", %{society: society, stats: stats}) do
    %{
      data: society_json(society),
      stats: stats
    }
  end

  @spec render(term(), term()) :: term()
  def render("show.json", %{society: society}) do
    %{data: society_json(society)}
  end

  @spec render(term(), term()) :: term()
  def render("members.json", %{members: members}) do
    %{
      data: Enum.map(members, &member_json/1),
      count: length(members)
    }
  end

  @spec render(term(), term()) :: term()
  def render("member.json", %{member: member}) do
    %{data: member_json(member)}
  end

  @spec render(term(), term()) :: term()
  def render("tasks.json", %{tasks: tasks}) do
    %{
      data: Enum.map(tasks, &task_json/1),
      count: length(tasks)
    }
  end

  @spec render(term(), term()) :: term()
  def render("investigation.json", %{investigation: investigation}) do
    %{data: task_json(investigation)}
  end

  @spec render(term(), term(), term()) :: term()
  def render("runtime.json", %{society_id: society_id, status: status} = params) do
    base = %{
      society_id: society_id,
      status: status
    }

    Map.merge(base, Map.drop(params, [:society_id, :status]))
  end

  @spec render(term(), term()) :: term()
  def render("error.json", %{changeset: changeset}) do
    %{
      error: "Validation failed",
      details:
        Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
          Enum.reduce(opts, msg, fn {key, value}, acc ->
            String.replace(acc, "%{#{key}}", to_string(value))
          end)
        end)
    }
  end

  @spec render(term(), term()) :: term()
  def render("error.json", %{error: error}) do
    %{error: error}
  end

  ## Private Helpers

  defp society_json(society) do
    %{
      id: society.id,
      name: society.name,
      type: society.type,
      status: society.status,
      description: society.description,
      goals: society.goals,
      capabilities: society.capabilities,
      configuration: society.configuration,
      metadata: society.metadata,
      total_tasks: society.total_tasks,
      completed_tasks: society.completed_tasks,
      failed_tasks: society.failed_tasks,
      avg_completion_time_ms: society.avg_completion_time_ms,
      last_active_at: society.last_active_at,
      inserted_at: society.inserted_at,
      updated_at: society.updated_at
    }
  end

  defp member_json(member) do
    %{
      id: member.id,
      society_id: member.society_id,
      agent_id: member.agent_id,
      role: member.role,
      status: member.status,
      capabilities: member.capabilities,
      configuration: member.configuration,
      tasks_completed: member.tasks_completed,
      tasks_failed: member.tasks_failed,
      contribution_score: member.contribution_score,
      joined_at: member.joined_at,
      last_active_at: member.last_active_at,
      inserted_at: member.inserted_at,
      updated_at: member.updated_at
    }
  end

  defp task_json(task) do
    %{
      id: task.id,
      society_id: task.society_id,
      title: task.title,
      description: task.description,
      status: task.status,
      priority: task.priority,
      requirements: task.requirements,
      plan: task.plan,
      result: task.result,
      assigned_members: task.assigned_members,
      dependencies: task.dependencies,
      progress_percentage: task.progress_percentage,
      estimated_duration_ms: task.estimated_duration_ms,
      actual_duration_ms: task.actual_duration_ms,
      started_at: task.started_at,
      completed_at: task.completed_at,
      inserted_at: task.inserted_at,
      updated_at: task.updated_at
    }
  end
end
