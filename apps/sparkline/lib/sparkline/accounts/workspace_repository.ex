defmodule Sparkline.Accounts.WorkspaceRepository do
  @moduledoc """
  Behavior for workspace persistence operations.

  This behavior defines the contract for workspace storage and retrieval,
  supporting multi-tenancy operations. Implementations can use any storage backend.

  ## Implementation Example

      defmodule MyApp.PostgresWorkspaceRepository do
        @behaviour Sparkline.Accounts.WorkspaceRepository

        @impl true
        def get(workspace_id) do
          case Repo.get(WorkspaceSchema, workspace_id) do
            nil -> {:error, :not_found}
            workspace -> {:ok, to_domain_struct(workspace)}
          end
        end

        @impl true
        def get_by_owner(owner_id) do
          workspaces = Repo.all(
            from w in WorkspaceSchema,
            where: w.owner_id == ^owner_id,
            limit: 1000
          )
          {:ok, Enum.map(workspaces, &to_domain_struct/1)}
        end

        @impl true
        def get_by_member(user_id) do
          # Query workspaces where user is a member
        end

        @impl true
        def create(attrs) do
          # Create workspace in database
        end

        @impl true
        def update(workspace_id, attrs) do
          # Update workspace in database
        end

        @impl true
        def delete(workspace_id) do
          # Soft delete workspace
        end

        @impl true
        def add_member(workspace_id, user_id) do
          # Add user to workspace members
        end

        @impl true
        def remove_member(workspace_id, user_id) do
          # Remove user from workspace members
        end
      end
  """

  @type workspace :: Sparkline.Accounts.Workspace.t()
  @type workspace_id :: String.t()
  @type user_id :: String.t()
  @type attrs :: map()
  @type error_reason :: atom() | String.t()

  @doc """
  Gets a workspace by ID.

  ## Returns

  - `{:ok, workspace}` - Workspace found
  - `{:error, :not_found}` - Workspace does not exist
  - `{:error, reason}` - Other error
  """
  @callback get(workspace_id()) :: {:ok, workspace()} | {:error, error_reason()}

  @doc """
  Gets all workspaces owned by a user.

  ## Returns

  - `{:ok, [workspace]}` - List of owned workspaces
  - `{:error, reason}` - Query failed
  """
  @callback get_by_owner(user_id()) :: {:ok, list(workspace())} | {:error, error_reason()}

  @doc """
  Gets all workspaces where user is a member.

  ## Returns

  - `{:ok, [workspace]}` - List of workspaces
  - `{:error, reason}` - Query failed
  """
  @callback get_by_member(user_id()) :: {:ok, list(workspace())} | {:error, error_reason()}

  @doc """
  Creates a new workspace.

  ## Parameters

  - `attrs` - Workspace attributes including name, owner_id, etc.

  ## Returns

  - `{:ok, workspace}` - Workspace created successfully
  - `{:error, changeset}` - Validation failed
  - `{:error, reason}` - Other error
  """
  @callback create(attrs()) :: {:ok, workspace()} | {:error, error_reason()}

  @doc """
  Updates an existing workspace.

  ## Parameters

  - `workspace_id` - ID of workspace to update
  - `attrs` - Attributes to update

  ## Returns

  - `{:ok, workspace}` - Workspace updated successfully
  - `{:error, :not_found}` - Workspace does not exist
  - `{:error, changeset}` - Validation failed
  - `{:error, reason}` - Other error
  """
  @callback update(workspace_id(), attrs()) :: {:ok, workspace()} | {:error, error_reason()}

  @doc """
  Deletes a workspace (soft delete).

  ## Returns

  - `{:ok, workspace}` - Workspace deleted (status set to :deleted)
  - `{:error, :not_found}` - Workspace does not exist
  - `{:error, reason}` - Other error
  """
  @callback delete(workspace_id()) :: {:ok, workspace()} | {:error, error_reason()}

  @doc """
  Adds a member to a workspace.

  ## Parameters

  - `workspace_id` - ID of workspace
  - `user_id` - ID of user to add

  ## Returns

  - `{:ok, workspace}` - Member added successfully
  - `{:error, :not_found}` - Workspace does not exist
  - `{:error, :already_member}` - User is already a member
  - `{:error, reason}` - Other error
  """
  @callback add_member(workspace_id(), user_id()) ::
              {:ok, workspace()} | {:error, error_reason()}

  @doc """
  Removes a member from a workspace.

  ## Parameters

  - `workspace_id` - ID of workspace
  - `user_id` - ID of user to remove

  ## Returns

  - `{:ok, workspace}` - Member removed successfully
  - `{:error, :not_found}` - Workspace does not exist
  - `{:error, :not_member}` - User is not a member
  - `{:error, :cannot_remove_owner}` - Cannot remove the workspace owner
  - `{:error, reason}` - Other error
  """
  @callback remove_member(workspace_id(), user_id()) ::
              {:ok, workspace()} | {:error, error_reason()}
end
