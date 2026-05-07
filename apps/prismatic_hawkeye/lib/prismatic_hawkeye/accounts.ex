defmodule PrismaticHawkeye.Accounts do
  @moduledoc """
  The Accounts context for Hawkeye isolated authentication.

  Provides functions for user registration, authentication, and basic user management.
  Uses PrismaticHawkeye.Repo exclusively to maintain hard isolation from Prismatic.

  ## Key Features

  * User registration with email/password
  * Secure authentication with timing attack protection
  * Email confirmation workflow (optional)
  * Password management
  * Session token generation (simple UUID-based)

  ## Security

  * bcrypt password hashing
  * Timing attack protection via `Bcrypt.no_user_verify/0`
  * Email normalization for case-insensitive lookups
  * Password strength validation

  ## Isolation

  * Uses ONLY PrismaticHawkeye.Repo
  * No coupling to PrismaticWeb.* modules
  * Independent user database (hawkeye_users table)
  """

  import Ecto.Query, warn: false
  alias PrismaticHawkeye.Accounts.User
  alias PrismaticHawkeye.Repo

  ## Database getters

  @doc """
  Gets a user by email.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil

  """
  @spec get_user_by_email(binary()) :: User.t() | nil
  def get_user_by_email(email) when is_binary(email) do
    normalized_email = String.downcase(email)
    Repo.get_by(User, email: normalized_email)
  end

  @doc """
  Gets a user by email and password.

  Implements timing attack protection by always calling password verification
  even when user doesn't exist.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      {:ok, %User{}}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      {:error, :invalid_credentials}

      iex> get_user_by_email_and_password("unknown@example.com", "password")
      {:error, :invalid_credentials}

  """
  @spec get_user_by_email_and_password(binary(), binary()) :: {:ok, User.t()} | {:error, :invalid_credentials}
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    normalized_email = String.downcase(email)
    user = Repo.get_by(User, email: normalized_email)

    if user && User.valid_password?(user, password) do
      {:ok, user}
    else
      # Timing attack protection - always verify even if user doesn't exist
      User.valid_password?(nil, password)
      {:error, :invalid_credentials}
    end
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)

  """
  @spec get_user!(binary() | integer()) :: User.t()
  def get_user!(id), do: Repo.get!(User, id)

  ## User registration

  @doc """
  Registers a user.

  ## Examples

      iex> register_user(%{field: value})
      {:ok, %User{}}

      iex> register_user(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec register_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking user changes.

  ## Examples

      iex> change_user_registration(user)
      %Ecto.Changeset{data: %User{}}

  """
  @spec change_user_registration(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_registration(%User{} = user, attrs \\ %{}) do
    User.registration_changeset(user, attrs, hash_password: false, validate_email: false)
  end

  ## Settings

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.

  ## Examples

      iex> change_user_email(user)
      %Ecto.Changeset{data: %User{}}

  """
  @spec change_user_email(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_email(user, attrs \\ %{}) do
    User.changeset(user, attrs)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user password.

  ## Examples

      iex> change_user_password(user)
      %Ecto.Changeset{data: %User{}}

  """
  @spec change_user_password(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_password(user, attrs \\ %{}) do
    User.password_changeset(user, attrs, hash_password: false)
  end

  @doc """
  Updates the user password.

  ## Examples

      iex> update_user_password(user, "valid password", %{password: ...})
      {:ok, %User{}}

      iex> update_user_password(user, "invalid password", %{password: ...})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_user_password(User.t(), binary(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_user_password(user, password, attrs) do
    changeset =
      user
      |> User.password_changeset(attrs)
      |> User.validate_current_password(password)

    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, changeset)
    |> Ecto.Multi.run(:delete_tokens, fn _repo, _changes ->
      # In a full implementation, we'd delete session tokens here
      # For MVP, we just return success
      {:ok, nil}
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{user: user}} -> {:ok, user}
      {:error, :user, changeset, _} -> {:error, changeset}
    end
  end

  ## Session management (Simplified for MVP)

  @doc """
  Generates a simple session token for the user.

  For MVP, this is just a UUID. In production, you'd want proper session tokens
  with expiration and storage in the database.

  ## Examples

      iex> generate_user_session_token(user)
      "550e8400-e29b-41d4-a716-446655440000"

  """
  @spec generate_user_session_token(User.t()) :: binary()
  def generate_user_session_token(%User{} = _user) do
    # Simplified session token for MVP - just use UUID
    # In full implementation, store tokens in database with expiration
    Ecto.UUID.generate()
  end

  @doc """
  Gets the user by session token.

  For MVP, this is simplified. In production, you'd validate tokens
  against database records with proper expiration.

  ## Examples

      iex> get_user_by_session_token(valid_token)
      %User{}

      iex> get_user_by_session_token(invalid_token)
      nil

  """
  @spec get_user_by_session_token(binary()) :: User.t() | nil
  def get_user_by_session_token(_token) do
    # Simplified for MVP - in production this would:
    # 1. Look up token in database
    # 2. Check expiration
    # 3. Return associated user
    # For now, return nil (no persistent sessions)
    nil
  end

  @doc """
  Deletes the session token.

  For MVP, this is a no-op since we don't persist session tokens.

  ## Examples

      iex> delete_user_session_token(token)
      :ok

  """
  @spec delete_user_session_token(binary()) :: :ok
  def delete_user_session_token(_token) do
    # Simplified for MVP - in production this would delete from database
    :ok
  end

  ## Email confirmation (Optional for MVP)

  @doc """
  Confirms a user by setting `confirmed_at`.

  ## Examples

      iex> confirm_user(user)
      {:ok, %User{}}

  """
  @spec confirm_user(User.t()) :: {:ok, User.t()}
  def confirm_user(%User{} = user) do
    user
    |> User.confirm_changeset()
    |> Repo.update()
  end
end
