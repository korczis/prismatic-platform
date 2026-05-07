defmodule SparklineWeb.Api.V1.WorkspaceController do
  @moduledoc """
  Workspace management API endpoints.
  """
  use SparklineWeb, :controller

  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  action_fallback SparklineWeb.FallbackController

  @doc """
  List user's workspaces.
  GET /api/v1/workspaces
  """
  def index(conn, _params) do
    user = Guardian.Plug.current_resource(conn)
    workspaces = Workspace.list_user_workspaces(user)

    conn
    |> put_status(:ok)
    |> render(:index, %{workspaces: workspaces})
  end

  @doc """
  Get workspace details.
  GET /api/v1/workspaces/:id
  """
  def show(conn, %{"id" => id}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(id),
         :ok <- authorize(user, workspace, "workspace.view") do
      members = Workspace.list_members(workspace)
      usage = Workspace.check_usage_limits(workspace)

      conn
      |> put_status(:ok)
      |> render(:show, %{workspace: workspace, members: members, usage: usage})
    end
  end

  @doc """
  Create a new workspace.
  POST /api/v1/workspaces
  """
  def create(conn, %{"workspace" => workspace_params}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- Workspace.create_workspace(user, workspace_params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/workspaces/#{workspace.id}")
      |> render(:create, %{workspace: workspace})
    end
  end

  @doc """
  Update workspace.
  PUT /api/v1/workspaces/:id
  """
  def update(conn, %{"id" => id, "workspace" => workspace_params}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(id),
         :ok <- authorize(user, workspace, "workspace.manage"),
         {:ok, updated_workspace} <- Workspace.update_workspace(workspace, workspace_params) do
      conn
      |> put_status(:ok)
      |> render(:update, %{workspace: updated_workspace})
    end
  end

  @doc """
  Delete (deactivate) workspace.
  DELETE /api/v1/workspaces/:id
  """
  def delete(conn, %{"id" => id}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(id),
         :ok <- authorize(user, workspace, "workspace.manage"),
         {:ok, _} <- Workspace.delete_workspace(workspace) do
      send_resp(conn, :no_content, "")
    end
  end

  # Private functions

  defp get_workspace(id) do
    case Workspace.get_workspace(id) do
      nil -> {:error, :not_found}
      workspace -> {:ok, workspace}
    end
  end

  defp authorize(user, workspace, permission) do
    if Workspace.has_permission?(user, workspace, permission) do
      :ok
    else
      {:error, :forbidden}
    end
  end
end
