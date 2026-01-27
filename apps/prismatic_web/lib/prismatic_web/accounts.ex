defmodule PrismaticWeb.Accounts do
  @moduledoc """
  User accounts and authentication context for PrismaticWeb.

  Provides secure user authentication with Bcrypt password hashing,
  email verification, password reset, session management, and role-based access control.

  ## Security Features

  - Bcrypt password hashing with timing attack protection
  - Session token management with expiration
  - Account lockout after failed attempts
  - Email confirmation workflow
  - Password reset with time-limited tokens

  ## Usage

      # Register a new user
      {:ok, user} = Accounts.register_user(%{
        email: "user@example.com",
        password: "SecurePass123!",
        username: "johndoe"
      })

      # Authenticate
      {:ok, user} = Accounts.authenticate_user("user@example.com", "SecurePass123!")

      # Session management
      token = Accounts.generate_user_session_token(user)
      user = Accounts.get_user_by_session_token(token)
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Accounts.UserToken
  alias PrismaticWeb.Repo

  require Logger

  # Type definitions
  @type user_attrs :: map()
  @type changeset :: Ecto.Changeset.t()
  @type email :: String.t()
  @type password :: String.t()
  @type token :: binary()
  @type url_fun :: (String.t() -> String.t())

  # Account lockout configuration
  @max_failed_attempts 5
  @lockout_duration_minutes 30

  ## Database getters

  @doc """
  Gets a user by email address.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil
  """
  @spec get_user_by_email(email()) :: User.t() | nil
  def get_user_by_email(email) when is_binary(email) do
    normalized_email = String.downcase(String.trim(email))
    Repo.get_by(User, email: normalized_email)
  end

  @doc """
  Gets a user by ID.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)
  """
  @spec get_user!(term()) :: User.t()
  def get_user!(id) do
    Repo.get!(User, id)
  end

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      %User{}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      nil
  """
  @spec get_user_by_email_and_password(email(), password()) :: User.t() | nil
  def get_user_by_email_and_password(email, password) when is_binary(email) and is_binary(password) do
    user = get_user_by_email(email)

    if user && User.valid_password?(user, password) do
      # Reset failed login attempts on success
      {:ok, _} = reset_failed_logins(user)
      user
    else
      # Track failed login attempt
      if user, do: track_failed_login(user)
      nil
    end
  end

  @doc """
  Gets a user by session token.

  ## Examples

      iex> get_user_by_session_token(valid_token)
      %User{}

      iex> get_user_by_session_token(invalid_token)
      nil
  """
  @spec get_user_by_session_token(token()) :: User.t() | nil
  def get_user_by_session_token(token) when is_binary(token) do
    {:ok, query} = UserToken.verify_session_token_query(token)
    Repo.one(query)
  end

  def get_user_by_session_token(_), do: nil

  ## User registration

  @doc """
  Registers a new user.

  ## Examples

      iex> register_user(%{email: "user@example.com", password: "SecurePass123!"})
      {:ok, %User{}}

      iex> register_user(%{email: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec register_user(user_attrs()) :: {:ok, User.t()} | {:error, changeset()}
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
  @spec change_user_registration(User.t(), user_attrs()) :: changeset()
  def change_user_registration(%User{} = user, attrs \\ %{}) do
    User.registration_changeset(user, attrs, hash_password: false, validate_email: false)
  end

  ## Authentication

  @doc """
  Authenticates a user with email and password.

  Returns {:ok, user} on success or {:error, reason} on failure.
  Implements timing attack protection and account lockout.

  ## Examples

      iex> authenticate_user("user@example.com", "correct_password")
      {:ok, %User{}}

      iex> authenticate_user("user@example.com", "wrong_password")
      {:error, :invalid_credentials}

      iex> authenticate_user("locked@example.com", "password")
      {:error, :account_locked}
  """
  @spec authenticate_user(email(), password()) :: {:ok, User.t()} | {:error, atom()}
  def authenticate_user(email, password) when is_binary(email) and is_binary(password) do
    user = get_user_by_email(email)

    cond do
      is_nil(user) ->
        # Timing attack protection
        Bcrypt.no_user_verify()
        {:error, :invalid_credentials}

      User.locked?(user) ->
        {:error, :account_locked}

      User.valid_password?(user, password) ->
        {:ok, _} = reset_failed_logins(user)
        {:ok, user}

      true ->
        track_failed_login(user)
        {:error, :invalid_credentials}
    end
  end

  ## Session management

  @doc """
  Generates a session token for the user.

  ## Examples

      iex> generate_user_session_token(user)
      "random_token_bytes..."
  """
  @spec generate_user_session_token(User.t()) :: token()
  def generate_user_session_token(%User{} = user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Deletes a session token.

  ## Examples

      iex> delete_user_session_token(token)
      :ok
  """
  @spec delete_user_session_token(token()) :: :ok
  def delete_user_session_token(token) when is_binary(token) do
    Repo.delete_all(UserToken.token_and_context_query(token, "session"))
    :ok
  end

  def delete_user_session_token(_), do: :ok

  ## Email confirmation

  @doc """
  Generates a user confirmation token.

  ## Examples

      iex> generate_user_confirmation_token(user)
      "encoded_token..."
  """
  @spec generate_user_confirmation_token(User.t()) :: String.t() | nil
  def generate_user_confirmation_token(%User{} = user) do
    if user.confirmed_at do
      nil
    else
      {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")
      Repo.insert!(user_token)
      encoded_token
    end
  end

  @doc """
  Confirms a user by the given token.

  ## Examples

      iex> confirm_user(valid_token)
      {:ok, %User{}}

      iex> confirm_user(invalid_token)
      :error
  """
  @spec confirm_user(String.t()) :: {:ok, User.t()} | :error
  def confirm_user(token) do
    with {:ok, query} <- UserToken.verify_email_token_query(token, "confirm"),
         %User{} = user <- Repo.one(query),
         {:ok, %{user: user}} <- Repo.transaction(confirm_user_multi(user)) do
      {:ok, user}
    else
      _ -> :error
    end
  end

  defp confirm_user_multi(user) do
    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, User.confirm_changeset(user))
    |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, ["confirm"]))
  end

  @doc """
  Delivers user confirmation instructions.

  ## Examples

      iex> deliver_user_confirmation_instructions(user, &url("/confirm/\#{&1}"))
      {:ok, %{to: ..., body: ...}}

      iex> deliver_user_confirmation_instructions(confirmed_user, &url("/confirm/\#{&1}"))
      {:error, :already_confirmed}
  """
  @spec deliver_user_confirmation_instructions(User.t(), url_fun()) ::
          {:ok, term()} | {:error, :already_confirmed}
  def deliver_user_confirmation_instructions(%User{} = user, confirmation_url_fun)
      when is_function(confirmation_url_fun, 1) do
    if user.confirmed_at do
      {:error, :already_confirmed}
    else
      token = generate_user_confirmation_token(user)
      # In production, this would send an email
      Logger.info("[Accounts] Confirmation token generated for #{user.email}: #{token}")
      {:ok, %{to: user.email, token: token, url: confirmation_url_fun.(token)}}
    end
  end

  ## Password reset

  @doc """
  Generates a password reset token.

  ## Examples

      iex> generate_user_reset_password_token(user)
      {:ok, "encoded_token..."}
  """
  @spec generate_user_reset_password_token(User.t()) :: {:ok, String.t()} | {:error, term()}
  def generate_user_reset_password_token(%User{} = user) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")
    Repo.insert!(user_token)
    {:ok, encoded_token}
  end

  @doc """
  Gets the user by reset password token.

  ## Examples

      iex> get_user_by_reset_password_token(valid_token)
      %User{}

      iex> get_user_by_reset_password_token(invalid_token)
      nil
  """
  @spec get_user_by_reset_password_token(String.t()) :: User.t() | nil
  def get_user_by_reset_password_token(token) do
    with {:ok, query} <- UserToken.verify_email_token_query(token, "reset_password"),
         %User{} = user <- Repo.one(query) do
      user
    else
      _ -> nil
    end
  end

  @doc """
  Resets a user's password.

  ## Examples

      iex> reset_user_password(token, %{password: "NewPass123!", password_confirmation: "NewPass123!"})
      {:ok, %User{}}

      iex> reset_user_password(invalid_token, %{password: "new"})
      {:error, :invalid_token}
  """
  @spec reset_user_password(String.t(), user_attrs()) :: {:ok, User.t()} | {:error, term()}
  def reset_user_password(token, attrs) do
    case get_user_by_reset_password_token(token) do
      nil ->
        {:error, :invalid_token}

      user ->
        Ecto.Multi.new()
        |> Ecto.Multi.update(:user, User.password_changeset(user, attrs))
        |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, :all))
        |> Repo.transaction()
        |> case do
          {:ok, %{user: user}} -> {:ok, user}
          {:error, :user, changeset, _} -> {:error, changeset}
        end
    end
  end

  ## User management

  @doc """
  Updates a user.

  ## Examples

      iex> update_user(user, %{username: "newname"})
      {:ok, %User{}}

      iex> update_user(user, %{email: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_user(User.t(), user_attrs()) :: {:ok, User.t()} | {:error, changeset()}
  def update_user(%User{} = user, attrs) do
    user
    |> User.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Creates a new user (admin function).

  ## Examples

      iex> create_user(%{email: "admin@example.com", password: "SecurePass123!"})
      {:ok, %User{}}
  """
  @spec create_user(user_attrs()) :: {:ok, User.t()} | {:error, changeset()}
  def create_user(attrs) do
    register_user(attrs)
  end

  ## Role management

  @doc """
  Gets a role by name.

  ## Examples

      iex> get_role_by_name("admin")
      %{name: "admin", permissions: [...]}

      iex> get_role_by_name("unknown")
      nil
  """
  @spec get_role_by_name(String.t()) :: map() | nil
  def get_role_by_name(name) when is_binary(name) do
    roles = %{
      "user" => %{name: "user", permissions: [:read]},
      "admin" => %{name: "admin", permissions: [:read, :write, :delete, :admin]},
      "moderator" => %{name: "moderator", permissions: [:read, :write]}
    }

    Map.get(roles, name)
  end

  @doc """
  Creates a new role.
  Note: In the current implementation, roles are predefined.
  """
  @spec create_role(map()) :: {:ok, map()} | {:error, term()}
  def create_role(_attrs) do
    {:error, :roles_are_predefined}
  end

  @doc """
  Assigns a role to a user.

  ## Examples

      iex> assign_role(user, "admin")
      :ok
  """
  @spec assign_role(User.t(), String.t()) :: :ok | {:error, term()}
  def assign_role(%User{} = user, role) when is_binary(role) do
    if get_role_by_name(role) do
      case update_user(user, %{role: role}) do
        {:ok, _} -> :ok
        {:error, changeset} -> {:error, changeset}
      end
    else
      {:error, :invalid_role}
    end
  end

  @doc """
  Lists users with their roles.

  ## Examples

      iex> list_users_with_roles()
      [%User{role: "admin"}, %User{role: "user"}]
  """
  @spec list_users_with_roles() :: [User.t()]
  def list_users_with_roles do
    User
    |> order_by([u], asc: u.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets user roles.

  ## Examples

      iex> get_user_roles(user)
      ["user"]
  """
  @spec get_user_roles(User.t()) :: [String.t()]
  def get_user_roles(%User{role: role}) when is_binary(role), do: [role]
  def get_user_roles(_), do: []

  ## Token management

  @doc """
  Deletes expired tokens.

  ## Examples

      iex> delete_expired_tokens()
      {:ok, 5}
  """
  @spec delete_expired_tokens(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def delete_expired_tokens(_opts \\ []) do
    # Delete tokens older than 60 days (session tokens)
    cutoff = DateTime.add(DateTime.utc_now(), -60 * 24 * 60 * 60, :second)

    query =
      from(t in UserToken,
        where: t.inserted_at < ^cutoff
      )

    {count, _} = Repo.delete_all(query)
    {:ok, count}
  end

  ## API tokens

  @doc """
  Creates an API token.

  ## Examples

      iex> create_api_token(user)
      {:ok, %{token: "...", user_id: "..."}}
  """
  @spec create_api_token(User.t()) :: {:ok, map()} | {:error, term()}
  def create_api_token(%User{} = user) do
    {token, user_token} = UserToken.build_email_token(user, "api")
    Repo.insert!(user_token)
    {:ok, %{token: token, user_id: user.id, context: "api"}}
  end

  @doc """
  Creates an API token from attributes map.

  Used by EnterpriseGuardian for enterprise API token creation with hash storage.
  Note: Full API token table not yet implemented - returns stub response.

  ## Attributes

    * `:user_id` - Required. The user ID who owns the token.
    * `:token_hash` - Required. Hash of the token for revocation.
    * `:name` - Token name (default: "API Token").
    * `:type` - Token type (default: :service).
    * `:scopes` - List of scopes (default: []).
    * `:expires_at` - Token expiration datetime.

  ## Examples

      iex> create_api_token(%{user_id: "123", token_hash: "abc", name: "My Token"})
      {:error, :not_implemented}
  """
  @spec create_api_token(map()) :: {:ok, map()} | {:error, term()}
  def create_api_token(%{user_id: _user_id, token_hash: _token_hash} = _attrs) do
    # NOTE: Full API token table with revocation support not yet implemented.
    # This stub allows EnterpriseGuardian to compile while the feature is pending.
    # TODO: Implement api_tokens table and full CRUD operations.
    {:error, :not_implemented}
  end

  ## Public key

  @doc """
  Gets user public key.
  Note: Public key infrastructure not yet implemented.
  """
  @spec get_user_public_key(User.t()) :: {:ok, String.t()} | nil
  def get_user_public_key(_user) do
    # PKI not yet implemented
    nil
  end

  ## Account lockout helpers

  defp track_failed_login(%User{} = user) do
    new_attempts = (user.failed_login_attempts || 0) + 1

    changeset =
      if new_attempts >= @max_failed_attempts do
        locked_until =
          DateTime.utc_now()
          |> DateTime.add(@lockout_duration_minutes * 60, :second)
          |> DateTime.truncate(:second)

        Logger.warning("[Accounts] Account locked for #{user.email} until #{locked_until}")
        User.lockout_changeset(user, locked_until)
      else
        User.failed_login_changeset(user)
      end

    Repo.update(changeset)
  end

  defp reset_failed_logins(%User{} = user) do
    user
    |> User.reset_failed_logins_changeset()
    |> Repo.update()
  end
end
