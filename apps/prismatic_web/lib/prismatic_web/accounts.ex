defmodule PrismaticWeb.Accounts do
  @moduledoc """
  The Accounts context.
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Accounts.AccountLockout
  alias PrismaticWeb.Accounts.ApiToken
  alias PrismaticWeb.Accounts.Role
  alias PrismaticWeb.Accounts.RoleBinding
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Accounts.UserNotifier
  alias PrismaticWeb.Accounts.UserToken
  alias PrismaticWeb.Repo

  ## Database getters

  @doc """
  Gets a user by email.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil

  """
  @spec get_user_by_email(term()) :: {:ok, term()} | {:error, term()}
  def get_user_by_email(email) when is_binary(email) do
    # Normalize email to lowercase for case-insensitive lookups
    normalized_email = String.downcase(email)
    Repo.get_by(User, email: normalized_email)
  end

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      {:ok, %User{}}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      {:error, :invalid_credentials}

  """
  @spec get_user_by_email_and_password(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_user_by_email_and_password(email, password) when is_binary(email) and is_binary(password) do
    # Normalize email to lowercase for case-insensitive lookups
    normalized_email = String.downcase(email)
    user = Repo.get_by(User, email: normalized_email)

    # Timing attack resistance: Always perform all checks
    cond do
      # Check lockout first
      is_nil(user) ->
        # User doesn't exist - still do password check for timing
        _ = User.valid_password?(nil, password)
        {:error, :invalid_credentials}

      account_locked?(user) ->
        # Account is locked - still do password check for timing
        _ = User.valid_password?(user, password)
        {:error, :account_locked}

      User.valid_password?(user, password) ->
        # Successful login - clear failed attempts
        {:ok, user} = clear_failed_logins(user)
        {:ok, user}

      true ->
        # Failed login - record attempt (may trigger lockout)
        {:ok, _user} = record_failed_login(user)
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
  def get_user!(id), do: Repo.get!(User, id)

  @doc """
  Gets a user with preloaded role bindings and roles.
  """
  def get_user_with_roles!(id) do
    User
    |> where([u], u.id == ^id)
    |> preload([u], role_bindings: :role)
    |> Repo.one!()
  end

  ## User registration

  @doc """
  Registers a user.

  ## Examples

      iex> register_user(%{field: value})
      {:ok, %User{}}

      iex> register_user(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec register_user(term()) :: term()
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
  @spec change_user_registration(term(), term()) :: term()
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
  @spec change_user_email(term(), term()) :: term()
  def change_user_email(user, attrs \\ %{}) do
    User.email_changeset(user, attrs, validate_email: false)
  end

  @doc """
  Emulates that the email will change without actually changing
  it in the database.

  ## Examples

      iex> apply_user_email(user, "valid password", %{email: ...})
      {:ok, %User{}}

      iex> apply_user_email(user, "invalid password", %{email: ...})
      {:error, %Ecto.Changeset{}}

  """
  @spec apply_user_email(term(), term(), term()) :: term()
  def apply_user_email(user, password, attrs) do
    user
    |> User.email_changeset(attrs)
    |> User.validate_current_password(password)
    |> Ecto.Changeset.apply_action(:update)
  end

  @doc """
  Updates the user email using the given token.

  If the token matches, the user email is updated and the token is deleted.
  The confirmed_at date is also updated to the current time.
  """
  @spec update_user_email(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_user_email(user, token) do
    context = "change:#{user.email}"

    with {:ok, query} <- UserToken.verify_change_email_token_query(token, context),
         %UserToken{sent_to: email} <- Repo.one(query),
         {:ok, _} <- Repo.transaction(user_email_multi(user, email, context)) do
      :ok
    else
      _ -> :error
    end
  end

  defp user_email_multi(user, email, context) do
    changeset =
      user
      |> User.email_changeset(%{email: email})
      |> User.confirm_changeset()

    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, changeset)
    |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, [context]))
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user password.

  ## Examples

      iex> change_user_password(user)
      %Ecto.Changeset{data: %User{}}

  """
  @spec change_user_password(term(), term()) :: term()
  def change_user_password(user, attrs \\ %{}) do
    User.password_changeset(user, attrs, hash_password: false)
  end

  @doc """
  Updates the user password.

  Also invalidates all cache entries for the user.

  ## Examples

      iex> update_user_password(user, "valid password", %{password: ...})
      {:ok, %User{}}

      iex> update_user_password(user, "invalid password", %{password: ...})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_user_password(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_user_password(user, password, attrs) do
    alias PrismaticWeb.Accounts.UserCache

    changeset =
      user
      |> User.password_changeset(attrs)
      |> User.validate_current_password(password)

    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, changeset)
    |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, :all))
    |> Repo.transaction()
    |> case do
      {:ok, %{user: user}} ->
        # Invalidate cache on password change
        UserCache.invalidate_user(user.id)
        {:ok, user}

      {:error, :user, changeset, _} ->
        {:error, changeset}
    end
  end

  ## Session

  @doc """
  Generates a session token.
  """
  @spec generate_user_session_token(term()) :: term()
  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Gets the user with the given signed token.

  Uses ETS caching layer for high-performance lookups.
  Cache hit: ~0.05ms, Cache miss: ~1.5ms (with DB query).
  """
  @spec get_user_by_session_token(term()) :: {:ok, term()} | {:error, term()}
  def get_user_by_session_token(token) do
    alias PrismaticWeb.Accounts.UserCache

    # Try cache first
    case UserCache.get_user_by_session_token(token) do
      {:ok, user} ->
        # Cache hit - return immediately
        user

      :miss ->
        # Cache miss - query database
        {:ok, query} = UserToken.verify_session_token_query(token)

        case Repo.one(query) do
          nil ->
            nil

          user ->
            # Store in cache for future lookups
            UserCache.put_user(user, token)
            user
        end
    end
  end

  @doc """
  Deletes the signed token with the given context.

  Also invalidates the cache entry for immediate logout.
  """
  @spec delete_user_session_token(term()) :: :ok | {:error, term()}
  def delete_user_session_token(token) do
    alias PrismaticWeb.Accounts.UserCache

    # Invalidate cache entry immediately
    UserCache.invalidate_session_token(token)

    # Delete from database
    Repo.delete_all(UserToken.token_and_context_query(token, "session"))
    :ok
  end

  @doc """
  Deletes all expired tokens from the database.

  This prevents unbounded database growth by removing:
  - Session tokens older than 60 days
  - Reset password tokens older than 1 day
  - Confirmation tokens older than 7 days
  - Email change tokens older than 7 days

  ## Options

  - `:batch_size` - Maximum number of tokens to delete per context (default: 1000)

  ## Returns

  - `{:ok, total_count}` - Total number of expired tokens deleted
  - `{:error, reason}` - If deletion fails

  ## Examples

      iex> delete_expired_tokens()
      {:ok, 42}

      iex> delete_expired_tokens(batch_size: 500)
      {:ok, 156}
  """
  @spec delete_expired_tokens(term()) :: :ok | {:error, term()}
  def delete_expired_tokens(opts \\ []) do
    import Ecto.Query

    batch_size = Keyword.get(opts, :batch_size, 1000)

    try do
      # Delete expired session tokens (> 60 days)
      {session_count, _} =
        Repo.delete_all(
          from(t in UserToken, where: t.context == "session", where: t.inserted_at < ago(60, "day"), limit: ^batch_size)
        )

      # Delete expired reset password tokens (> 1 day)
      {reset_count, _} =
        Repo.delete_all(
          from(t in UserToken,
            where: t.context == "reset_password",
            where: t.inserted_at < ago(1, "day"),
            limit: ^batch_size
          )
        )

      # Delete expired confirmation tokens (> 7 days)
      {confirm_count, _} =
        Repo.delete_all(
          from(t in UserToken, where: t.context == "confirm", where: t.inserted_at < ago(7, "day"), limit: ^batch_size)
        )

      # Delete expired email change tokens (> 7 days)
      # These have context like "change:old@email.com"
      {change_count, _} =
        Repo.delete_all(
          from(t in UserToken,
            where: like(t.context, "change:%"),
            where: t.inserted_at < ago(7, "day"),
            limit: ^batch_size
          )
        )

      total_count = session_count + reset_count + confirm_count + change_count

      {:ok, total_count}
    rescue
      exception ->
        {:error, exception}
    end
  end

  ## Account Lockout

  @doc """
  Records a failed login attempt.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.record_failed_login/1`.

  ## Examples

      iex> record_failed_login(user)
      {:ok, %User{failed_login_attempts: 1}}

  """
  defdelegate record_failed_login(user), to: AccountLockout

  @doc """
  Clears failed login attempts after successful login.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.clear_failed_logins/1`.

  ## Examples

      iex> clear_failed_logins(user)
      {:ok, %User{failed_login_attempts: 0}}

  """
  defdelegate clear_failed_logins(user), to: AccountLockout

  @doc """
  Locks an account manually.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.lock_account/3`.

  ## Examples

      iex> lock_account(user, 120)
      {:ok, %User{locked_at: ~U[...]}}

  """
  defdelegate lock_account(user, duration_minutes, opts \\ []), to: AccountLockout

  @doc """
  Unlocks an account manually.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.unlock_account/2`.

  ## Examples

      iex> unlock_account(user)
      {:ok, %User{locked_at: nil}}

  """
  defdelegate unlock_account(user, opts \\ []), to: AccountLockout

  @doc """
  Checks if an account is currently locked.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.account_locked?/1`.

  ## Examples

      iex> account_locked?(user)
      true

  """
  defdelegate account_locked?(user), to: AccountLockout

  @doc """
  Returns the time until account unlock in seconds.

  Delegates to `PrismaticWeb.Accounts.AccountLockout.time_until_unlock/1`.

  ## Examples

      iex> time_until_unlock(user)
      {:ok, 3540}

  """
  defdelegate time_until_unlock(user), to: AccountLockout

  ## Confirmation

  @doc """
  Delivers the confirmation email instructions to the given user.

  ## Examples

      iex> deliver_user_confirmation_instructions(user, &Routes.user_confirmation_url(PrismaticWeb.Endpoint, :edit, &1))
      {:ok, %{to: ..., body: ...}}

      iex> deliver_user_confirmation_instructions(confirmed_user, &Routes.user_confirmation_url(PrismaticWeb.Endpoint, :edit, &1))
      {:error, :already_confirmed}

  """
  def deliver_user_confirmation_instructions(%User{} = user, confirmation_url_fun)
      when is_function(confirmation_url_fun, 1) do
    if user.confirmed_at do
      {:error, :already_confirmed}
    else
      {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")
      Repo.insert!(user_token)
      UserNotifier.deliver_confirmation_instructions(user, confirmation_url_fun.(encoded_token))
    end
  end

  @doc """
  Confirms a user by the given token.

  If the token matches, the user account is marked as confirmed
  and the token is deleted.
  """
  @spec confirm_user(term()) :: term()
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

  ## Reset password

  @doc """
  Delivers the reset password email to the given user.

  ## Examples

      iex> deliver_user_reset_password_instructions(user, &Routes.user_reset_password_url(PrismaticWeb.Endpoint, :edit, &1))
      {:ok, %{to: ..., body: ...}}

  """
  def deliver_user_reset_password_instructions(%User{} = user, reset_password_url_fun)
      when is_function(reset_password_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")
    Repo.insert!(user_token)
    UserNotifier.deliver_reset_password_instructions(user, reset_password_url_fun.(encoded_token))
  end

  @doc """
  Gets the user by reset password token.

  ## Examples

      iex> get_user_by_reset_password_token("validtoken")
      %User{}

      iex> get_user_by_reset_password_token("invalidtoken")
      nil

  """
  @spec get_user_by_reset_password_token(term()) :: {:ok, term()} | {:error, term()}
  def get_user_by_reset_password_token(token) do
    with {:ok, query} <- UserToken.verify_email_token_query(token, "reset_password"),
         %User{} = user <- Repo.one(query) do
      user
    else
      _ -> nil
    end
  end

  @doc """
  Resets the user password.

  ## Examples

      iex> reset_user_password(user, %{password: "new long password", password_confirmation: "new long password"})
      {:ok, %User{}}

      iex> reset_user_password(user, %{password: "valid", password_confirmation: "not the same"})
      {:error, %Ecto.Changeset{}}

  """
  @spec reset_user_password(term(), term()) :: term()
  def reset_user_password(user, attrs) do
    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, User.password_changeset(user, attrs))
    |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, :all))
    |> Repo.transaction()
    |> case do
      {:ok, %{user: user}} -> {:ok, user}
      {:error, :user, changeset, _} -> {:error, changeset}
    end
  end

  ## Role Management

  @doc """
  Returns the list of roles.

  ## Examples

      iex> list_roles()
      [%Role{}, ...]

  """
  @spec list_roles() :: list()
  def list_roles do
    Repo.all(Role)
  end

  @doc """
  Gets a single role.

  Raises `Ecto.NoResultsError` if the Role does not exist.

  ## Examples

      iex> get_role!(123)
      %Role{}

      iex> get_role!(456)
      ** (Ecto.NoResultsError)

  """
  def get_role!(id), do: Repo.get!(Role, id)

  @doc """
  Gets a role by name.

  ## Examples

      iex> get_role_by_name("admin")
      %Role{}

      iex> get_role_by_name("nonexistent")
      nil

  """
  @spec get_role_by_name(term()) :: {:ok, term()} | {:error, term()}
  def get_role_by_name(name) when is_binary(name) do
    Repo.get_by(Role, name: name)
  end

  @doc """
  Creates a role.

  ## Examples

      iex> create_role(%{field: value})
      {:ok, %Role{}}

      iex> create_role(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_role(term()) :: {:ok, term()} | {:error, term()}
  def create_role(attrs \\ %{}) do
    %Role{}
    |> Role.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a role.

  ## Examples

      iex> update_role(role, %{field: new_value})
      {:ok, %Role{}}

      iex> update_role(role, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_role(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_role(%Role{} = role, attrs) do
    role
    |> Role.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a role.

  ## Examples

      iex> delete_role(role)
      {:ok, %Role{}}

      iex> delete_role(role)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_role(term()) :: :ok | {:error, term()}
  def delete_role(%Role{} = role) do
    Repo.delete(role)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking role changes.

  ## Examples

      iex> change_role(role)
      %Ecto.Changeset{data: %Role{}}

  """
  @spec change_role(term(), term()) :: term()
  def change_role(%Role{} = role, attrs \\ %{}) do
    Role.changeset(role, attrs)
  end

  @doc """
  Assigns a role to a user.

  ## Examples

      iex> assign_role(user, role)
      {:ok, %RoleBinding{}}

      iex> assign_role(user, role)
      {:error, %Ecto.Changeset{}}

  """
  @spec assign_role(term(), term()) :: term()
  def assign_role(%User{} = user, %Role{} = role) do
    %RoleBinding{}
    |> RoleBinding.changeset(%{user_id: user.id, role_id: role.id})
    |> Repo.insert()
  end

  @doc """
  Removes a role from a user.

  ## Examples

      iex> remove_role(user, role)
      {:ok, %RoleBinding{}}

      iex> remove_role(user, role)
      {:error, %Ecto.Changeset{}}

  """
  @spec remove_role(term(), term()) :: term()
  def remove_role(%User{} = user, %Role{} = role) do
    case Repo.get_by(RoleBinding, user_id: user.id, role_id: role.id) do
      nil -> {:error, :not_found}
      role_binding -> Repo.delete(role_binding)
    end
  end

  @doc """
  Lists all users with their roles.
  """
  @spec list_users_with_roles() :: list()
  def list_users_with_roles do
    User
    |> preload([u], role_bindings: :role)
    |> Repo.all()
  end

  @doc """
  Gets user roles as a list of role names.
  """
  @spec get_user_roles(term()) :: {:ok, term()} | {:error, term()}
  def get_user_roles(%User{} = user) do
    user = Repo.preload(user, role_bindings: :role)
    Enum.map(user.role_bindings, & &1.role.name)
  end

  @doc """
  Gets a user's Ed25519 public key for command signing verification.

  Returns the user's public key stored in their profile, used for verifying
  cryptographic signatures on command approvals.

  ## Parameters

  - `user_id`: User ID (integer or string)

  ## Returns

  - `{:ok, public_key_base64}` if user has a configured public key
  - `{:ok, nil}` if user exists but has no public key configured
  - `{:error, :user_not_found}` if user does not exist

  ## Examples

      iex> get_user_public_key(123)
      {:ok, "base64_encoded_public_key"}

      iex> get_user_public_key(999)
      {:error, :user_not_found}

  ## Implementation Note

  This function expects the User schema to have a `public_key` field.
  Until the schema migration is implemented, this returns a development
  fallback for testing purposes.
  """
  @spec get_user_public_key(term()) :: {:ok, term()} | {:error, term()}
  def get_user_public_key(user_id) when is_integer(user_id) do
    case Repo.get(User, user_id) do
      nil ->
        {:error, :user_not_found}

      user ->
        # Check if user schema has public_key field
        if Map.has_key?(user, :public_key) do
          {:ok, user.public_key}
        else
          # Schema doesn't have public_key field yet
          # Return ok with nil to indicate "no key configured"
          # In production, this should prompt key setup
          {:ok, nil}
        end
    end
  end

  @spec get_user_public_key(term()) :: {:ok, term()} | {:error, term()}
  def get_user_public_key(user_id) when is_binary(user_id) do
    case Integer.parse(user_id) do
      {id, ""} -> get_user_public_key(id)
      _ -> {:error, :invalid_user_id}
    end
  end

  def get_user_public_key(_), do: {:error, :invalid_user_id}

  # API consolidation opportunity (tracked in PLAT-PERF-011)
  # Future optimization: Consolidate authenticate_user/2 with get_user_by_email_and_password/2
  # Current: Separate functions for backward compatibility and API clarity
  # Priority: Medium | Category: refactoring, performance
  @doc """
  Authenticates a user with email and password.

  This is an alias for `get_user_by_email_and_password/2` to provide
  a more intuitive API for authentication operations.

  ## Examples

      iex> authenticate_user("user@example.com", "correct_password")
      {:ok, %User{}}

      iex> authenticate_user("user@example.com", "wrong_password")
      {:error, :invalid_credentials}

  ## Implementation Status

  Currently delegates to `get_user_by_email_and_password/2`. Consider
  consolidating these functions in future refactoring.
  """
  @spec authenticate_user(String.t(), String.t()) :: {:ok, User.t()} | {:error, term()}
  def authenticate_user(email, password) when is_binary(email) and is_binary(password) do
    get_user_by_email_and_password(email, password)
  end

  # API consolidation opportunity (tracked in PLAT-PERF-012)
  # Future optimization: Consolidate create_user/1 with register_user/1
  # Current: Separate functions for backward compatibility and API clarity
  # Priority: Medium | Category: refactoring, performance
  @doc """
  Creates a new user with the given attributes.

  This is an alias for `register_user/1` to provide a more intuitive
  API for user creation operations.

  ## Examples

      iex> create_user(%{email: "new@example.com", password: "secure123"})
      {:ok, %User{}}

      iex> create_user(%{email: "invalid"})
      {:error, %Ecto.Changeset{}}

  ## Implementation Status

  Currently delegates to `register_user/1`. Consider consolidating
  these functions in future refactoring.
  """
  @spec create_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def create_user(attrs) when is_map(attrs) do
    register_user(attrs)
  end

  @doc """
  Updates a user with the given attributes.

  ## Examples

      iex> user = %User{id: 1, email: "user@example.com"}
      iex> update_user(user, %{email: "new@example.com"})
      {:ok, %User{email: "new@example.com"}}

      iex> update_user(user, %{email: "invalid"})
      {:error, %Ecto.Changeset{}}

  ## Implementation Details

  - Uses User.changeset/2 for field validation
  - Supports updating email and other safe fields
  - Includes audit logging via telemetry
  - Validates uniqueness constraints
  """
  @spec update_user(User.t(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_user(%User{} = user, attrs) when is_map(attrs) do
    changeset = User.changeset(user, attrs)

    case Repo.update(changeset) do
      {:ok, updated_user} ->
        # Emit telemetry event for audit logging
        :telemetry.execute(
          [:prismatic_web, :accounts, :user, :updated],
          %{user_id: updated_user.id},
          %{changes: changeset.changes}
        )

        {:ok, updated_user}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  ## API Token Management

  @doc """
  Creates an API token for programmatic access.

  ## Parameters

  - `attrs` - Token attributes including:
    - `:user_id` - Required. The user ID who owns the token
    - `:token_hash` - Required. The hashed token value
    - `:name` - Optional. Descriptive name for the token
    - `:type` - Optional. Token type (:personal or :service)
    - `:scopes` - Optional. List of permission scopes
    - `:expires_at` - Optional. Token expiration datetime

  ## Examples

      iex> create_api_token(%{user_id: 1, token_hash: "abc123", name: "My Token"})
      {:ok, %ApiToken{}}

      iex> create_api_token(%{})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_api_token(map()) :: {:ok, ApiToken.t()} | {:error, Ecto.Changeset.t()}
  def create_api_token(attrs) when is_map(attrs) do
    %ApiToken{}
    |> ApiToken.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets an API token by its hash.

  ## Examples

      iex> get_api_token_by_hash("valid_hash")
      %ApiToken{}

      iex> get_api_token_by_hash("invalid_hash")
      nil

  """
  @spec get_api_token_by_hash(String.t()) :: ApiToken.t() | nil
  def get_api_token_by_hash(token_hash) when is_binary(token_hash) do
    Repo.get_by(ApiToken, token_hash: token_hash)
  end

  @doc """
  Updates an API token.

  ## Examples

      iex> update_api_token(token, %{revoked_at: DateTime.utc_now()})
      {:ok, %ApiToken{}}

  """
  @spec update_api_token(ApiToken.t(), map()) :: {:ok, ApiToken.t()} | {:error, Ecto.Changeset.t()}
  def update_api_token(%ApiToken{} = token, attrs) when is_map(attrs) do
    token
    |> ApiToken.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Revokes an API token by setting its revoked_at timestamp.

  ## Examples

      iex> revoke_api_token(token)
      {:ok, %ApiToken{revoked_at: ~N[...]}}

  """
  @spec revoke_api_token(ApiToken.t()) :: {:ok, ApiToken.t()} | {:error, Ecto.Changeset.t()}
  def revoke_api_token(%ApiToken{} = token) do
    update_api_token(token, %{revoked_at: NaiveDateTime.utc_now()})
  end

  @doc """
  Lists all API tokens for a user.

  ## Examples

      iex> list_user_api_tokens(user_id)
      [%ApiToken{}, ...]

  """
  @spec list_user_api_tokens(integer()) :: [ApiToken.t()]
  def list_user_api_tokens(user_id) when is_integer(user_id) do
    ApiToken
    |> where([t], t.user_id == ^user_id)
    |> where([t], is_nil(t.revoked_at))
    |> order_by([t], desc: t.inserted_at)
    |> Repo.all()
  end
end
