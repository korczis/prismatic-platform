defmodule Sparkline.Accounts do
  @moduledoc """
  The Accounts domain boundary for Sparkline.

  This module provides the core account management functionality including:
  - User management and authentication interfaces
  - Workspace multi-tenancy support
  - Provider-agnostic authentication behaviors

  ## Domain Boundaries

  The Accounts domain is completely isolated from other domains:
  - NO dependencies on Sparkline.Core (user-agnostic analysis)
  - NO dependencies on Sparkline.Billing (separate concern)
  - NO database implementation (interface-only design)

  ## Architecture Principles

  1. **Pure Domain Logic**: All modules use pure structs and behaviors
  2. **Provider Abstraction**: Authentication is provider-agnostic
  3. **Multi-tenancy First**: Workspaces provide tenant isolation
  4. **Interface-Only**: No concrete implementations, only contracts

  ## Module Structure

      Sparkline.Accounts
      ├── User              # User entity struct
      ├── Workspace         # Workspace entity struct
      ├── Authentication    # Authentication behavior
      ├── UserRepository    # User persistence behavior
      └── WorkspaceRepository # Workspace persistence behavior

  ## Usage Example

      # Define a concrete authentication provider
      defmodule MyApp.GoogleAuth do
        @behaviour Sparkline.Accounts.Authentication

        @impl true
        def authenticate(credentials) do
          # Google OAuth implementation
        end

        @impl true
        def verify_token(token) do
          # JWT verification
        end
      end

      # Use domain structs
      user = %Sparkline.Accounts.User{
        id: "user_123",
        email: "user@example.com",
        name: "John Doe",
        status: :active
      }

      workspace = %Sparkline.Accounts.Workspace{
        id: "ws_456",
        name: "Acme Corp",
        owner_id: user.id
      }
  """

  @doc """
  Creates a new user struct with default values.

  ## Examples

      iex> Sparkline.Accounts.new_user(%{email: "user@example.com", name: "John"})
      %Sparkline.Accounts.User{email: "user@example.com", name: "John", status: :pending}
  """
  def new_user(attrs \\ %{}) do
    struct(Sparkline.Accounts.User, attrs)
  end

  @doc """
  Creates a new workspace struct with default values.

  ## Examples

      iex> Sparkline.Accounts.new_workspace(%{name: "Acme", owner_id: "user_123"})
      %Sparkline.Accounts.Workspace{name: "Acme", owner_id: "user_123"}
  """
  def new_workspace(attrs \\ %{}) do
    struct(Sparkline.Accounts.Workspace, attrs)
  end

  @doc """
  Validates that a user struct has all required fields.

  ## Examples

      iex> user = %Sparkline.Accounts.User{id: "1", email: "test@example.com"}
      iex> Sparkline.Accounts.valid_user?(user)
      true

      iex> Sparkline.Accounts.valid_user?(%Sparkline.Accounts.User{})
      false
  """
  def valid_user?(%Sparkline.Accounts.User{} = user) do
    user.id != nil && user.email != nil
  end

  @doc """
  Validates that a workspace struct has all required fields.

  ## Examples

      iex> workspace = %Sparkline.Accounts.Workspace{id: "1", name: "Test", owner_id: "user_1"}
      iex> Sparkline.Accounts.valid_workspace?(workspace)
      true

      iex> Sparkline.Accounts.valid_workspace?(%Sparkline.Accounts.Workspace{})
      false
  """
  def valid_workspace?(%Sparkline.Accounts.Workspace{} = workspace) do
    workspace.id != nil && workspace.name != nil && workspace.owner_id != nil
  end
end
