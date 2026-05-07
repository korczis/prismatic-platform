defmodule Sparkline.Workspace do
  @moduledoc """
  The Workspace context for multi-tenant management.
  """

  import Ecto.Query, warn: false
  alias Sparkline.Repo
  alias Sparkline.Workspace.{Membership, Workspace}
  alias Sparkline.Auth.User

  @doc """
  Returns the list of workspaces for a user.
  """
  @spec list_user_workspaces(User.t()) :: [{Workspace.t(), String.t()}]
  def list_user_workspaces(%User{id: user_id}) do
    from(w in Workspace,
      join: m in Membership,
      on: m.workspace_id == w.id,
      where: m.user_id == ^user_id and is_nil(m.revoked_at),
      where: is_nil(w.archived_at),
      select: {w, m.role},
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Gets a single workspace.
  """
  @spec get_workspace!(Ecto.UUID.t()) :: Workspace.t()
  def get_workspace!(id), do: Repo.get!(Workspace, id)

  @spec get_workspace(Ecto.UUID.t()) :: Workspace.t() | nil
  def get_workspace(id), do: Repo.get(Workspace, id)

  @doc """
  Gets a workspace for a specific user, ensuring they have access.
  Returns nil if the workspace doesn't exist or the user doesn't have access.
  """
  @spec get_user_workspace(User.t(), Ecto.UUID.t()) :: Workspace.t() | nil
  def get_user_workspace(%User{id: user_id}, workspace_id) do
    from(w in Workspace,
      join: m in Membership,
      on: m.workspace_id == w.id,
      where: w.id == ^workspace_id,
      where: m.user_id == ^user_id,
      where: is_nil(m.revoked_at),
      where: is_nil(w.archived_at),
      limit: 1
    )
    |> Repo.one()
  end

  @doc """
  Gets a workspace by slug.
  """
  @spec get_workspace_by_slug(binary()) :: Workspace.t() | nil
  def get_workspace_by_slug(slug) when is_binary(slug) do
    from(w in Workspace,
      where: w.slug == ^slug,
      where: is_nil(w.archived_at),
      limit: 1
    )
    |> Repo.one()
  end

  @doc """
  Creates a workspace with an owner.
  """
  @spec create_workspace(User.t(), map()) :: {:ok, Workspace.t()} | {:error, Ecto.Changeset.t()}
  def create_workspace(%User{} = owner, attrs \\ %{}) do
    Repo.transaction(fn ->
      with {:ok, workspace} <- create_workspace_only(Map.put(attrs, :owner_id, owner.id)),
           {:ok, _membership} <- create_membership(workspace, owner, "owner") do
        workspace
      else
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  defp create_workspace_only(attrs) do
    %Workspace{}
    |> Workspace.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a workspace.
  """
  @spec update_workspace(Workspace.t(), map()) ::
          {:ok, Workspace.t()} | {:error, Ecto.Changeset.t()}
  def update_workspace(%Workspace{} = workspace, attrs) do
    workspace
    |> Workspace.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a workspace (soft delete).
  """
  @spec delete_workspace(Workspace.t()) :: {:ok, Workspace.t()} | {:error, Ecto.Changeset.t()}
  def delete_workspace(%Workspace{} = workspace) do
    # Use truncated timestamp for stability (matching schema's utc_datetime_usec type)
    now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

    workspace
    |> Ecto.Changeset.change(archived_at: now)
    |> Repo.update()
  end

  @doc """
  Archives a workspace (soft delete alias).
  """
  @spec archive_workspace(Workspace.t()) :: {:ok, Workspace.t()} | {:error, Ecto.Changeset.t()}
  def archive_workspace(%Workspace{} = workspace) do
    delete_workspace(workspace)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking workspace changes.
  """
  @spec change_workspace(Workspace.t(), map()) :: Ecto.Changeset.t()
  def change_workspace(%Workspace{} = workspace, attrs \\ %{}) do
    Workspace.changeset(workspace, attrs)
  end

  ## Memberships

  @doc """
  Gets a user's membership in a workspace.
  """
  @spec get_membership(User.t(), Workspace.t()) :: Membership.t() | nil
  def get_membership(%User{id: user_id}, %Workspace{id: workspace_id}) do
    Repo.get_by(Membership, user_id: user_id, workspace_id: workspace_id)
    |> maybe_active_membership()
  end

  defp maybe_active_membership(nil), do: nil
  defp maybe_active_membership(%Membership{revoked_at: nil} = membership), do: membership
  defp maybe_active_membership(_), do: nil

  @doc """
  Creates a membership.
  """
  @spec create_membership(Workspace.t(), User.t(), String.t(), User.t() | nil) ::
          {:ok, Membership.t()} | {:error, Ecto.Changeset.t()}
  def create_membership(%Workspace{} = workspace, %User{} = user, role, invited_by \\ nil) do
    attrs = %{
      workspace_id: workspace.id,
      user_id: user.id,
      role: role,
      invited_by_id: invited_by && invited_by.id,
      invited_at: DateTime.utc_now() |> DateTime.truncate(:microsecond)
    }

    %Membership{}
    |> Membership.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a membership.
  """
  @spec update_membership(Membership.t(), map()) ::
          {:ok, Membership.t()} | {:error, Ecto.Changeset.t()}
  def update_membership(%Membership{} = membership, attrs) do
    membership
    |> Membership.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Accepts a membership invitation.
  """
  @spec accept_membership(Membership.t()) :: {:ok, Membership.t()} | {:error, Ecto.Changeset.t()}
  def accept_membership(%Membership{} = membership) do
    membership
    |> Ecto.Changeset.change(accepted_at: DateTime.utc_now() |> DateTime.truncate(:microsecond))
    |> Repo.update()
  end

  @doc """
  Revokes a membership.
  """
  @spec revoke_membership(Membership.t(), User.t()) ::
          {:ok, Membership.t()} | {:error, Ecto.Changeset.t()}
  def revoke_membership(%Membership{} = membership, %User{} = _revoked_by) do
    membership
    |> Ecto.Changeset.change(%{
      revoked_at: DateTime.utc_now() |> DateTime.truncate(:microsecond)
    })
    |> Repo.update()
  end

  @doc """
  Lists workspace members.
  """
  @spec list_members(Workspace.t()) :: [Membership.t()]
  def list_members(%Workspace{id: workspace_id}) do
    from(m in Membership,
      join: u in User,
      on: m.user_id == u.id,
      where: m.workspace_id == ^workspace_id and is_nil(m.revoked_at),
      preload: [:user],
      order_by: [asc: m.role, asc: m.inserted_at],
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Checks if a user has permission in a workspace.
  """
  @spec has_permission?(User.t(), Workspace.t(), atom() | String.t()) :: boolean()
  def has_permission?(%User{} = user, %Workspace{} = workspace, permission) do
    case get_membership(user, workspace) do
      nil -> false
      membership -> Membership.has_permission?(membership, permission)
    end
  end

  @doc """
  Checks if a user has any of the given permissions in a workspace.
  """
  @spec has_any_permission?(User.t(), Workspace.t(), [atom() | String.t()]) :: boolean()
  def has_any_permission?(%User{} = user, %Workspace{} = workspace, permissions) do
    case get_membership(user, workspace) do
      nil -> false
      membership -> Membership.has_any_permission?(membership, permissions)
    end
  end

  @doc """
  Checks if a user has all of the given permissions in a workspace.
  """
  @spec has_all_permissions?(User.t(), Workspace.t(), [atom() | String.t()]) :: boolean()
  def has_all_permissions?(%User{} = user, %Workspace{} = workspace, permissions) do
    case get_membership(user, workspace) do
      nil -> false
      membership -> Membership.has_all_permissions?(membership, permissions)
    end
  end

  @doc """
  Checks if a user has any access to a workspace (is a member).
  """
  @spec user_has_access?(User.t(), Workspace.t()) :: boolean()
  def user_has_access?(%User{} = user, %Workspace{} = workspace) do
    get_membership(user, workspace) != nil
  end

  @doc """
  Checks workspace usage against limits.
  """
  @spec check_usage_limits(Workspace.t()) :: map()
  def check_usage_limits(%Workspace{} = workspace) do
    # This would typically check against usage_events table
    # For now, returning dummy data
    %{
      api_calls: %{used: 0, limit: workspace.max_api_calls_per_month},
      analyses: %{used: 0, limit: workspace.max_analyses_per_month},
      # Default storage limit since field doesn't exist
      storage_mb: %{used: 0, limit: 1000}
    }
  end

  @doc """
  Creates an API key for a workspace.

  Thin wrapper around Sparkline.Auth.create_api_key/2 to provide a stable
  workspace-focused API for tests and workspace management.
  """
  @spec create_api_key(Workspace.t(), map()) ::
          {:ok, struct(), binary()} | {:error, Ecto.Changeset.t()}
  def create_api_key(%Workspace{id: workspace_id}, attrs \\ %{}) do
    Sparkline.Auth.create_api_key(workspace_id, attrs)
  end
end
