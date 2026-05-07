defmodule SparklineWeb.Api.V1.ApiKeyController do
  @moduledoc """
  API key management endpoints.
  """
  use SparklineWeb, :controller

  alias Sparkline.Auth.Guardian
  alias Sparkline.{Auth, Workspace}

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

  Accepts flexible payload formats:
  - {"api_key": {...}} - nested format
  - {...} - flat format (for Lovable compatibility)
  """
  def create(conn, params = %{"workspace_id" => workspace_id}) do
    user = Guardian.Plug.current_resource(conn)

    # Support both nested and flat payload formats
    api_key_params = extract_api_key_params(params)

    with {:ok, workspace} <- get_workspace(workspace_id),
         :ok <- authorize(user, workspace, "api_keys.manage"),
         {:ok, api_key, raw_key} <-
           create_api_key_with_defaults(workspace_id, api_key_params, user.id) do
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

  defp extract_api_key_params(params) do
    # Support both nested and flat formats
    case params do
      %{"api_key" => api_key_params} when is_map(api_key_params) ->
        # Nested format: {"api_key": {...}}
        api_key_params

      params ->
        # Flat format: extract known API key fields
        params
        |> Map.take(["name", "description", "permissions", "expires_at", "metadata"])
        |> add_default_name_if_missing()
    end
  end

  defp add_default_name_if_missing(params) do
    # If no name provided, generate a default one
    if params["name"] == nil or params["name"] == "" do
      Map.put(params, "name", "API Key #{DateTime.utc_now() |> DateTime.to_iso8601()}")
    else
      params
    end
  end

  defp create_api_key_with_defaults(workspace_id, params, user_id) do
    # Ensure all keys are strings and add created_by_id if not present
    params =
      params
      |> Enum.map(fn {k, v} -> {to_string(k), v} end)
      |> Map.new()
      |> Map.put_new("created_by_id", user_id)

    Auth.create_api_key(workspace_id, params)
  end
end
