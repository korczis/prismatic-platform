defmodule Sparkline.TestHelper do
  @moduledoc """
  Helper functions for tests requiring user/workspace setup.
  """

  alias Sparkline.Auth
  alias Sparkline.Workspace

  @doc """
  Creates a test user with email and password.
  """
  def create_test_user(attrs \\ %{}) do
    default_attrs = %{
      email: "test_#{System.unique_integer([:positive])}@example.com",
      password: "Password123!",
      name: "Test User"
    }

    attrs = Map.merge(default_attrs, attrs)
    Auth.register_user(attrs)
  end

  @doc """
  Creates a test workspace for a user and adds them as a member.
  """
  def create_test_workspace(user, attrs \\ %{}) do
    default_attrs = %{
      name: "Test Workspace #{System.unique_integer([:positive])}",
      description: "Test workspace for automated tests"
    }

    attrs = Map.merge(default_attrs, attrs)

    # Use the Workspace module's create_workspace function which handles membership
    Workspace.create_workspace(user, attrs)
  end

  @doc """
  Creates a test API key for a workspace.
  """
  def create_test_api_key(workspace_id, attrs \\ %{}) do
    default_attrs = %{
      name: "Test API Key",
      permissions: ["sparkline.analyze"],
      created_by_id: nil
    }

    attrs = Map.merge(default_attrs, attrs)
    Auth.create_api_key(workspace_id, attrs)
  end
end
