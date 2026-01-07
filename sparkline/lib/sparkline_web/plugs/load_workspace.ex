defmodule SparklineWeb.Plugs.LoadWorkspace do
  @moduledoc """
  Loads the current workspace for JWT authenticated users.

  This plug bridges the gap between JWT authentication (which provides a User)
  and controllers that expect a Workspace context (like BillingController).

  ## Workspace Selection Priority:
  1. Explicit workspace_id in request params
  2. User's first active workspace (default)

  ## Usage:
  Add to router pipeline after JWT authentication:

      pipeline :jwt_auth_with_workspace do
        plug SparklineWeb.Plugs.JwtAuth
        plug SparklineWeb.Plugs.LoadWorkspace
      end
  """
  import Plug.Conn
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  require Logger

  def init(opts), do: opts

  @doc """
  Loads the workspace for the authenticated user.

  If no workspace is found, the request continues without workspace context,
  allowing the controller to handle the error appropriately.
  """
  def call(conn, opts) do
    case Guardian.Plug.current_resource(conn) do
      nil ->
        # No authenticated user, skip workspace loading
        conn

      user ->
        workspace = get_workspace_for_user(user, conn.params, opts)

        if workspace do
          conn
          |> assign(:current_workspace, workspace)
          |> assign(:current_workspace_id, workspace.id)
          |> put_resp_header("x-workspace-id", workspace.id)
        else
          Logger.warning("No workspace found for user #{user.id}")
          conn
        end
    end
  end

  defp get_workspace_for_user(user, params, _opts) do
    cond do
      # Check if workspace_id explicitly provided in params
      workspace_id = params["workspace_id"] ->
        case Workspace.get_user_workspace(user, workspace_id) do
          nil ->
            Logger.warning(
              "User #{user.id} tried to access workspace #{workspace_id} without permission"
            )

            nil

          workspace ->
            Logger.debug("Loaded workspace #{workspace.id} for user #{user.id} from params")
            workspace
        end

      # Default: Use first active workspace
      true ->
        case Workspace.list_user_workspaces(user) do
          [] ->
            Logger.warning("User #{user.id} has no workspaces")
            nil

          workspaces ->
            # Get first workspace (returns {workspace, role} tuple)
            {workspace, role} = List.first(workspaces)

            Logger.debug(
              "Loaded default workspace #{workspace.id} with role #{role} for user #{user.id}"
            )

            workspace
        end
    end
  end
end
