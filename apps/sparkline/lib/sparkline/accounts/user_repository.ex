defmodule Sparkline.Accounts.UserRepository do
  @moduledoc """
  Behavior for user persistence operations.

  This behavior defines the contract for user storage and retrieval.
  Implementations can use any storage backend (Postgres, MongoDB, in-memory, etc.).

  ## Implementation Example

      defmodule MyApp.PostgresUserRepository do
        @behaviour Sparkline.Accounts.UserRepository

        @impl true
        def get(user_id) do
          case Repo.get(UserSchema, user_id) do
            nil -> {:error, :not_found}
            user -> {:ok, to_domain_struct(user)}
          end
        end

        @impl true
        def get_by_email(email) do
          case Repo.get_by(UserSchema, email: email) do
            nil -> {:error, :not_found}
            user -> {:ok, to_domain_struct(user)}
          end
        end

        @impl true
        def create(attrs) do
          # Create user in database
        end

        @impl true
        def update(user_id, attrs) do
          # Update user in database
        end

        @impl true
        def delete(user_id) do
          # Soft delete user
        end

        @impl true
        def list(opts) do
          # List users with pagination
        end
      end
  """

  @type user :: Sparkline.Accounts.User.t()
  @type user_id :: String.t()
  @type email :: String.t()
  @type attrs :: map()
  @type error_reason :: atom() | String.t()
  @type list_opts :: keyword()

  @doc """
  Gets a user by ID.

  ## Returns

  - `{:ok, user}` - User found
  - `{:error, :not_found}` - User does not exist
  - `{:error, reason}` - Other error
  """
  @callback get(user_id()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Gets a user by email address.

  ## Returns

  - `{:ok, user}` - User found
  - `{:error, :not_found}` - User does not exist
  - `{:error, reason}` - Other error
  """
  @callback get_by_email(email()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Creates a new user.

  ## Parameters

  - `attrs` - User attributes including email, name, etc.

  ## Returns

  - `{:ok, user}` - User created successfully
  - `{:error, changeset}` - Validation failed
  - `{:error, reason}` - Other error
  """
  @callback create(attrs()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Updates an existing user.

  ## Parameters

  - `user_id` - ID of user to update
  - `attrs` - Attributes to update

  ## Returns

  - `{:ok, user}` - User updated successfully
  - `{:error, :not_found}` - User does not exist
  - `{:error, changeset}` - Validation failed
  - `{:error, reason}` - Other error
  """
  @callback update(user_id(), attrs()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Deletes a user (soft delete).

  ## Returns

  - `{:ok, user}` - User deleted (status set to :deleted)
  - `{:error, :not_found}` - User does not exist
  - `{:error, reason}` - Other error
  """
  @callback delete(user_id()) :: {:ok, user()} | {:error, error_reason()}

  @doc """
  Lists users with optional filters and pagination.

  ## Options

  - `:status` - Filter by user status
  - `:limit` - Maximum number of users to return
  - `:offset` - Number of users to skip
  - `:order_by` - Field to sort by

  ## Returns

  - `{:ok, [user]}` - List of users
  - `{:error, reason}` - Query failed
  """
  @callback list(list_opts()) :: {:ok, list(user())} | {:error, error_reason()}
end
