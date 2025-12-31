defmodule SparklineWeb.Api.V1.ApiKeyController do
  @moduledoc """
  API key management endpoints.
  """
  use SparklineWeb, :controller

  alias Sparkline.{Auth, Workspace}
  alias Sparkline.Auth.Guardian

  action_fallback SparklineWeb.FallbackController

  @doc """
  List API keys for a workspace.
  GET /api/v1/workspaces/:workspace_id/api_keys
  """
  def index(conn, %{"workspace_id" => workspace_id}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(workspace_id),
         :ok <- authorize(user, workspace, "api_keys.manage") do
      api_keys = Auth.list_api_keys(workspace_id)

      conn
      |> put_status(:ok)
      |> render(:index, %{api_keys: api_keys})
    end
  end

  @doc """
  Create a new API key.
  POST /api/v1/workspaces/:workspace_id/api_keys
  """
  def create(conn, %{"workspace_id" => workspace_id, "api_key" => api_key_params}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(workspace_id),
         :ok <- authorize(user, workspace, "api_keys.manage"),
         {:ok, api_key, raw_key} <- Auth.create_api_key(workspace_id, api_key_params) do
      conn
      |> put_status(:created)
      |> render(:create, %{api_key: api_key, raw_key: raw_key})
    end
  end

  @doc """
  Show API key details.
  GET /api/v1/workspaces/:workspace_id/api_keys/:id
  """
  def show(conn, %{"workspace_id" => workspace_id, "id" => id}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(workspace_id),
         :ok <- authorize(user, workspace, "api_keys.manage"),
         {:ok, api_key} <- get_api_key(id, workspace_id) do
      conn
      |> put_status(:ok)
      |> render(:show, %{api_key: api_key})
    end
  end

  @doc """
  Revoke an API key.
  DELETE /api/v1/workspaces/:workspace_id/api_keys/:id
  """
  def delete(conn, %{"workspace_id" => workspace_id, "id" => id}) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace} <- get_workspace(workspace_id),
         :ok <- authorize(user, workspace, "api_keys.manage"),
         {:ok, api_key} <- get_api_key(id, workspace_id),
         {:ok, _} <- Auth.revoke_api_key(api_key.id, user.id, "Revoked via API") do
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

  defp get_api_key(id, workspace_id) do
    api_key = Sparkline.Repo.get(Sparkline.Auth.ApiKey, id)

    cond do
      api_key == nil ->
        {:error, :not_found}

      api_key.workspace_id != workspace_id ->
        {:error, :not_found}

      true ->
        {:ok, api_key}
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
