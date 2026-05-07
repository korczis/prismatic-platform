defmodule SparklineWeb.Api.V1.SparklineApiKeyController do
  @moduledoc """
  Simplified API key provisioning endpoint for Lovable integration.

  Provides a single endpoint for idempotent API key creation with minimal
  frontend complexity. Designed specifically for Lovable's needs.
  """
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.{Auth, Repo}
  alias Sparkline.Auth.{ApiKey, Guardian}

  import Ecto.Query
  require Logger

  action_fallback SparklineWeb.FallbackController

  operation(:provision,
    summary: "Provision API key for Lovable integration",
    description: """
    Idempotent API key provisioning endpoint designed for Lovable frontend integration.
    Returns existing key status if "Lovable Integration" key exists, creates one if not.
    """,
    request_body: {
      "Optional request body",
      "application/json",
      %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineApiKeyProvisionRequest"},
      required: false
    },
    parameters: [
      workspace_id: [
        in: :header,
        name: "x-workspace-id",
        type: :string,
        description: "Workspace ID for key provisioning",
        required: false
      ]
    ],
    responses: %{
      200 =>
        {"Key exists", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineApiKeyExistsResponse"}},
      201 =>
        {"Key created", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineApiKeyCreatedResponse"}},
      401 =>
        {"Unauthorized", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineApiKeyErrorResponse"}},
      422 =>
        {"Validation error", "application/json",
         %OpenApiSpex.Reference{"$ref": "#/components/schemas/SparklineApiKeyErrorResponse"}}
    },
    security: [%{"BearerAuth" => []}],
    tags: ["Lovable Integration"]
  )

  @doc """
  Provision an API key for Lovable integration.

  POST /api/v1/sparkline_api_key

  Behavior:
  - If "Lovable Integration" key exists for workspace: 200 OK with { "data": { "has_key": true } }
  - If not exists: Creates key and returns 201 Created with { "data": { "key": "secret_key" } }
  - Idempotent: Multiple calls with same workspace will not create duplicate keys
  """
  def provision(conn, params) do
    user = Guardian.Plug.current_resource(conn)

    with {:ok, workspace_id} <- get_workspace_id(conn, params),
         :ok <- validate_workspace_access(user, workspace_id),
         {:ok, result} <- provision_api_key(workspace_id, user.id) do
      case result do
        {:exists, _api_key} ->
          # Key already exists - return 200 OK
          conn
          |> put_status(:ok)
          |> render(:provision_exists)

        {:created, api_key, raw_key} ->
          # New key created - return 201 Created
          # Log audit event (never log the actual key)
          audit_log_creation(user.id, workspace_id, api_key.id)

          conn
          |> put_status(:created)
          |> render(:provision_created, %{raw_key: raw_key})
      end
    end
  end

  # Private helper functions

  defp get_workspace_id(conn, params) do
    # Priority order:
    # 1. X-Workspace-ID header
    # 2. workspace_id in params/body
    # 3. User's default workspace from conn.assigns

    workspace_id =
      get_req_header(conn, "x-workspace-id")
      |> List.first() ||
        params["workspace_id"] ||
        Map.get(conn.assigns, :current_workspace_id)

    if workspace_id do
      {:ok, workspace_id}
    else
      {:error, :no_workspace_specified}
    end
  end

  defp validate_workspace_access(user, workspace_id) do
    # Check if user has access to this workspace
    case Sparkline.Workspace.get_workspace(workspace_id) do
      nil ->
        {:error, :workspace_not_found}

      workspace ->
        # Allow any member to provision an API key (not just admins/owners)
        # This is intentional for the Lovable integration use case
        if Sparkline.Workspace.user_has_access?(user, workspace) do
          :ok
        else
          {:error, :forbidden}
        end
    end
  end

  defp provision_api_key(workspace_id, user_id) do
    # Check if "Lovable Integration" key already exists
    existing_key =
      ApiKey
      |> where([k], k.workspace_id == ^workspace_id)
      |> where([k], k.name == "Lovable Integration")
      |> where([k], is_nil(k.revoked_at))
      |> Repo.one()

    case existing_key do
      nil ->
        # Create new API key
        create_lovable_api_key(workspace_id, user_id)

      key ->
        # Key already exists
        {:ok, {:exists, key}}
    end
  end

  defp create_lovable_api_key(workspace_id, user_id) do
    attrs = %{
      "name" => "Lovable Integration",
      "description" => "Automatically provisioned API key for Lovable frontend integration",
      "created_by_id" => user_id,
      "permissions" => ["sparkline.analyze"],
      "metadata" => %{
        "source" => "lovable_provision_endpoint",
        "created_via" => "POST /api/v1/sparkline_api_key",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    case Auth.create_api_key(workspace_id, attrs) do
      {:ok, api_key, raw_key} ->
        Logger.info("API key provisioned for Lovable integration",
          workspace_id: workspace_id,
          api_key_id: api_key.id,
          created_by: user_id
        )

        {:ok, {:created, api_key, raw_key}}

      {:error, changeset} ->
        Logger.error("Failed to provision API key for Lovable",
          workspace_id: workspace_id,
          errors: changeset.errors
        )

        {:error, changeset}
    end
  end

  defp audit_log_creation(user_id, workspace_id, api_key_id) do
    # Log the creation event for security audit trail
    # Never log the actual secret key value
    Logger.info("AUDIT: API key provisioned",
      event: "api_key.provisioned",
      user_id: user_id,
      workspace_id: workspace_id,
      api_key_id: api_key_id,
      key_name: "Lovable Integration",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    )
  end
end
