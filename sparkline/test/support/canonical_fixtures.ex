defmodule Sparkline.CanonicalFixtures do
  @moduledoc """
  Canonical test fixture helpers that ensure proper foreign key relationships.

  ## WAVE 5 FIX #6

  This module ensures the proper creation order for test data:
  1. User -> Workspace -> ApiKey

  All entities are properly persisted to the database with valid foreign keys.
  """

  import Sparkline.Factory
  alias Sparkline.Repo

  @doc """
  Creates a complete user setup with workspace and API key.

  Ensures proper foreign key relationships:
  - Workspace belongs to User (owner_id)
  - ApiKey belongs to Workspace (workspace_id)

  ## Options

    * `:user_attrs` - Additional attributes for user
    * `:workspace_attrs` - Additional attributes for workspace
    * `:api_key_attrs` - Additional attributes for API key

  ## Examples

      {user, workspace, api_key} = create_user_with_workspace_and_api_key()

      {user, workspace, api_key} = create_user_with_workspace_and_api_key(
        workspace_attrs: %{monthly_quota: 5000}
      )
  """
  def create_user_with_workspace_and_api_key(opts \\ []) do
    user_attrs = Keyword.get(opts, :user_attrs, %{})
    workspace_attrs = Keyword.get(opts, :workspace_attrs, %{})
    api_key_attrs = Keyword.get(opts, :api_key_attrs, %{})

    # Step 1: Create and persist user
    user = insert(:user, user_attrs)

    # Step 2: Create and persist workspace with user as owner
    workspace = insert(:workspace, Map.put(workspace_attrs, :owner_id, user.id))

    # Step 3: Create and persist API key for workspace
    api_key = insert(:api_key, Map.put(api_key_attrs, :workspace_id, workspace.id))

    {user, workspace, api_key}
  end

  @doc """
  Creates just a workspace with its owner.

  Ensures proper foreign key relationships:
  - Workspace belongs to User (owner_id)

  ## Options

    * `:user_attrs` - Additional attributes for user
    * `:workspace_attrs` - Additional attributes for workspace

  ## Examples

      {user, workspace} = create_workspace_with_owner()

      {user, workspace} = create_workspace_with_owner(
        workspace_attrs: %{name: "Test Workspace"}
      )
  """
  def create_workspace_with_owner(opts \\ []) do
    user_attrs = Keyword.get(opts, :user_attrs, %{})
    workspace_attrs = Keyword.get(opts, :workspace_attrs, %{})

    # Step 1: Create and persist user
    user = insert(:user, user_attrs)

    # Step 2: Create and persist workspace with user as owner
    workspace = insert(:workspace, Map.put(workspace_attrs, :owner_id, user.id))

    {user, workspace}
  end

  @doc """
  Creates an API key with its workspace and owner.

  Ensures proper foreign key relationships:
  - Workspace belongs to User (owner_id)
  - ApiKey belongs to Workspace (workspace_id)

  ## Options

    * `:workspace` - Existing workspace to use (optional)
    * `:api_key_attrs` - Additional attributes for API key

  ## Examples

      api_key = create_api_key_with_workspace()

      # Use existing workspace
      api_key = create_api_key_with_workspace(workspace: existing_workspace)

      # Custom attributes
      api_key = create_api_key_with_workspace(
        api_key_attrs: %{rate_limit_per_minute: 100}
      )
  """
  def create_api_key_with_workspace(opts \\ []) do
    workspace = Keyword.get(opts, :workspace)
    api_key_attrs = Keyword.get(opts, :api_key_attrs, %{})

    # If no workspace provided, create one with owner
    workspace =
      if workspace do
        workspace
      else
        {_user, workspace} = create_workspace_with_owner()
        workspace
      end

    # Create and persist API key for workspace
    insert(:api_key, Map.put(api_key_attrs, :workspace_id, workspace.id))
  end

  @doc """
  Creates multiple API keys for the same workspace.

  Useful for testing rate limiting, concurrent access, etc.

  ## Examples

      {workspace, api_keys} = create_workspace_with_multiple_api_keys(3)

      {workspace, api_keys} = create_workspace_with_multiple_api_keys(
        5,
        workspace_attrs: %{monthly_quota: 10_000}
      )
  """
  def create_workspace_with_multiple_api_keys(count, opts \\ []) do
    workspace_attrs = Keyword.get(opts, :workspace_attrs, %{})

    # Create workspace with owner
    {_user, workspace} = create_workspace_with_owner(workspace_attrs: workspace_attrs)

    # Create multiple API keys for the workspace
    api_keys =
      Enum.map(1..count, fn i ->
        insert(:api_key, %{
          workspace_id: workspace.id,
          name: "API Key #{i}"
        })
      end)

    {workspace, api_keys}
  end
end
