defmodule Sparkline.Auth do
  @moduledoc """
  Authentication and authorization context for API access.
  """

  import Ecto.Query
  alias Sparkline.Repo
  alias Sparkline.Auth.{ApiKey, ApiKeyLog, Guardian, RateLimiter, User, UserToken}

  @doc """
  Validates an API key string and returns the key data.
  """
  @spec validate_api_key(binary()) ::
          {:ok, ApiKey.t()} | {:error, :invalid_api_key | :revoked_api_key | :expired_api_key}
  def validate_api_key(api_key_string) when is_binary(api_key_string) do
    # Hash the API key for comparison
    key_hash = hash_api_key(api_key_string)

    # Look up the key
    case Repo.get_by(ApiKey, key_hash: key_hash) do
      nil ->
        {:error, :invalid_api_key}

      %ApiKey{revoked_at: revoked} when not is_nil(revoked) ->
        {:error, :revoked_api_key}

      %ApiKey{expires_at: expires} = key when not is_nil(expires) ->
        if DateTime.compare(expires, DateTime.utc_now()) == :lt do
          {:error, :expired_api_key}
        else
          update_last_used(key)
          {:ok, key}
        end

      %ApiKey{} = key ->
        update_last_used(key)
        {:ok, key}
    end
  end

  @spec validate_api_key(any()) :: {:error, :invalid_api_key}
  def validate_api_key(_), do: {:error, :invalid_api_key}

  @doc """
  Creates a new API key for a workspace.
  """
  @spec create_api_key(Ecto.UUID.t(), map()) ::
          {:ok, ApiKey.t(), binary()} | {:error, Ecto.Changeset.t()}
  def create_api_key(workspace_id, attrs \\ %{}) do
    # Generate a secure random key
    raw_key = generate_api_key()
    key_prefix = String.slice(raw_key, 0, 8)
    key_hash = hash_api_key(raw_key)

    # Ensure all keys are strings for Ecto changeset compatibility
    attrs =
      attrs
      |> Enum.map(fn {k, v} -> {to_string(k), v} end)
      |> Map.new()
      |> Map.put("workspace_id", workspace_id)
      |> Map.put("key_hash", key_hash)
      |> Map.put("key_prefix", key_prefix)

    case %ApiKey{} |> ApiKey.changeset(attrs) |> Repo.insert() do
      {:ok, api_key} ->
        # Return the raw key only on creation
        {:ok, api_key, raw_key}

      error ->
        error
    end
  end

  @doc """
  Revokes an API key.
  """
  @spec revoke_api_key(Ecto.UUID.t(), Ecto.UUID.t(), String.t() | nil) ::
          {:ok, ApiKey.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def revoke_api_key(api_key_id, revoked_by_id, reason \\ nil) do
    case Repo.get(ApiKey, api_key_id) do
      nil ->
        {:error, :not_found}

      api_key ->
        api_key
        |> ApiKey.changeset(%{
          revoked_at: DateTime.utc_now(),
          revoked_by_id: revoked_by_id,
          revoked_reason: reason
        })
        |> Repo.update()
    end
  end

  @doc """
  Lists API keys for a workspace.
  """
  @spec list_api_keys(Ecto.UUID.t()) :: [ApiKey.t()]
  def list_api_keys(workspace_id) do
    ApiKey
    |> where([k], k.workspace_id == ^workspace_id)
    |> where([k], is_nil(k.revoked_at))
    |> order_by([k], desc: k.inserted_at)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Checks rate limits for an API key.
  """
  @spec check_rate_limit(Ecto.UUID.t()) :: :ok | {:error, :rate_limited}
  def check_rate_limit(api_key_id) do
    RateLimiter.check(api_key_id)
  end

  @doc """
  Logs API key usage.
  """
  @spec log_api_usage(ApiKey.t(), Plug.Conn.t()) :: :ok
  def log_api_usage(%ApiKey{} = api_key, conn) do
    %ApiKeyLog{}
    |> ApiKeyLog.changeset(%{
      api_key_id: api_key.id,
      workspace_id: api_key.workspace_id,
      endpoint: conn.request_path,
      method: conn.method,
      ip_address: get_ip_address(conn),
      user_agent: get_user_agent(conn),
      request_id: get_request_id(conn),
      inserted_at: DateTime.utc_now()
    })
    |> Repo.insert()

    # Update usage count
    from(k in ApiKey, where: k.id == ^api_key.id)
    |> Repo.update_all(inc: [usage_count: 1])

    :ok
  end

  ## User Authentication

  @doc """
  Gets a user by email.
  """
  @spec get_user_by_email(binary()) :: User.t() | nil
  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  @doc """
  Gets a user by email and password.
  """
  @spec get_user_by_email_and_password(binary(), binary()) :: User.t() | nil
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email)
    if User.valid_password?(user, password), do: user
  end

  @doc """
  Gets a single user.
  """
  @spec get_user!(Ecto.UUID.t()) :: User.t()
  def get_user!(id), do: Repo.get!(User, id)

  @spec get_user(Ecto.UUID.t()) :: User.t() | nil
  def get_user(id), do: Repo.get(User, id)

  @doc """
  Registers a user.
  """
  @spec register_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs, hash_password: true, validate_email: true)
    |> Repo.insert()
  end

  @doc """
  Authenticates a user and generates JWT tokens.

  Security Policy: Unconfirmed accounts cannot login (returns :unconfirmed_account error).
  This is enforced before token generation to prevent security bypass.
  """
  @spec authenticate_user(binary(), binary(), String.t() | nil) ::
          {:ok, User.t(), binary(), binary()}
          | {:error, :invalid_credentials | :account_locked | :unconfirmed_account}
  def authenticate_user(email, password, ip_address \\ nil) do
    user = get_user_by_email(email)

    cond do
      user == nil ->
        # Prevent timing attacks
        User.valid_password?(nil, password)
        {:error, :invalid_credentials}

      User.locked?(user) ->
        {:error, :account_locked}

      User.valid_password?(user, password) ->
        # Check confirmation status BEFORE generating tokens (security enforcement)
        if user.confirmed_at == nil do
          {:error, :unconfirmed_account}
        else
          with {:ok, user} <- User.reset_failed_attempts(user),
               {:ok, user} <- User.track_sign_in(user, ip_address),
               {:ok, access_token, refresh_token} <- Guardian.generate_tokens(user) do
            {:ok, user, access_token, refresh_token}
          end
        end

      true ->
        User.increment_failed_attempts(user)
        {:error, :invalid_credentials}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking user changes.
  """
  @spec change_user_registration(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_registration(%User{} = user, attrs \\ %{}) do
    User.registration_changeset(user, attrs, hash_password: false, validate_email: false)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.
  """
  @spec change_user_email(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_email(user, attrs \\ %{}) do
    User.email_changeset(user, attrs, validate_email: false)
  end

  @doc """
  Emulates that the email will change without actually changing it
  in the database.
  """
  @spec apply_user_email(User.t(), binary(), map()) ::
          {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def apply_user_email(user, password, attrs) do
    user
    |> User.email_changeset(attrs)
    |> User.validate_current_password(password)
    |> Ecto.Changeset.apply_action(:update)
  end

  @doc """
  Updates the user email in token.
  """
  @spec update_user_email(User.t(), binary()) :: :ok | :error
  def update_user_email(user, token) do
    context = "change:#{user.email}"

    with {:ok, query} <- UserToken.verify_change_email_token_query(token, context),
         %UserToken{sent_to: email} = Repo.one(query),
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
  """
  @spec change_user_password(User.t(), map()) :: Ecto.Changeset.t()
  def change_user_password(user, attrs \\ %{}) do
    User.password_changeset(user, attrs, hash_password: false)
  end

  @doc """
  Updates the user password.
  """
  @spec update_user_password(User.t(), binary(), map()) ::
          {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_user_password(user, password, attrs) do
    changeset =
      user
      |> User.password_changeset(attrs)
      |> User.validate_current_password(password)

    Ecto.Multi.new()
    |> Ecto.Multi.update(:user, changeset)
    |> Ecto.Multi.delete_all(:tokens, UserToken.user_and_contexts_query(user, :all))
    |> Repo.transaction()
    |> case do
      {:ok, %{user: user}} -> {:ok, user}
      {:error, :user, changeset, _} -> {:error, changeset}
    end
  end

  ## Session

  @doc """
  Generates a session token.
  """
  @spec generate_user_session_token(User.t()) :: binary()
  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Gets the user with the given signed token.
  """
  @spec get_user_by_session_token(binary()) :: User.t() | nil
  def get_user_by_session_token(token) do
    {:ok, query} = UserToken.verify_session_token_query(token)
    Repo.one(query)
  end

  @doc """
  Deletes the signed token with the given context.
  """
  @spec delete_user_session_token(binary()) :: :ok
  def delete_user_session_token(token) do
    Repo.delete_all(UserToken.token_and_context_query(token, "session"))
    :ok
  end

  ## Confirmation

  @doc """
  Delivers the confirmation email instructions to the given user.
  """
  @spec deliver_user_confirmation_instructions(User.t(), (binary() -> binary())) ::
          {:ok, map()} | {:error, :already_confirmed}
  def deliver_user_confirmation_instructions(%User{} = user, confirmation_url_fun)
      when is_function(confirmation_url_fun, 1) do
    if user.confirmed_at do
      {:error, :already_confirmed}
    else
      {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")
      Repo.insert!(user_token)

      # Use environment-appropriate email delivery
      email_module = get_email_module()

      email_module.deliver_confirmation_instructions(
        user,
        confirmation_url_fun.(encoded_token)
      )
    end
  end

  @doc """
  Confirms a user by the given token.
  """
  @spec confirm_user(binary()) :: {:ok, User.t()} | :error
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
  """
  @spec deliver_user_reset_password_instructions(User.t(), (binary() -> binary())) :: {:ok, map()}
  def deliver_user_reset_password_instructions(%User{} = user, reset_password_url_fun)
      when is_function(reset_password_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")
    Repo.insert!(user_token)

    # Use environment-appropriate email delivery
    email_module = get_email_module()

    email_module.deliver_reset_password_instructions(
      user,
      reset_password_url_fun.(encoded_token)
    )
  end

  @doc """
  Gets the user by reset password token.
  """
  @spec get_user_by_reset_password_token(binary()) :: User.t() | nil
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
  """
  @spec reset_user_password(User.t(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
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

  @doc """
  Generates a confirmation token for a user and stores it in the database.

  This function creates a hashed confirmation token using the existing UserToken
  infrastructure and returns the user with virtual token fields populated for test compatibility.
  """
  @spec generate_confirmation_token(User.t()) :: {:ok, User.t()} | {:error, any()}
  def generate_confirmation_token(%User{} = user) do
    # Generate token using existing infrastructure
    {encoded_token, user_token} = UserToken.build_email_token(user, "confirm")

    case Repo.insert(user_token) do
      {:ok, _token_record} ->
        # Return user with virtual token fields populated for test compatibility
        updated_user = %{
          user
          | confirmation_token: encoded_token,
            confirmation_sent_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        }

        {:ok, updated_user}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Generates a password reset token for a user and stores it in the database.

  This function creates a hashed password reset token using the existing UserToken
  infrastructure and returns the user with virtual token fields populated for test compatibility.
  """
  @spec generate_password_reset_token(User.t()) :: {:ok, User.t()} | {:error, any()}
  def generate_password_reset_token(%User{} = user) do
    # Generate token using existing infrastructure
    {encoded_token, user_token} = UserToken.build_email_token(user, "reset_password")

    case Repo.insert(user_token) do
      {:ok, _token_record} ->
        # Return user with virtual token fields populated for test compatibility
        updated_user = %{
          user
          | reset_password_token: encoded_token,
            reset_password_sent_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        }

        {:ok, updated_user}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Updates a user.
  """
  @spec update_user(User.t(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_user(%User{} = user, attrs) do
    user
    |> User.email_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a user (soft delete).
  """
  @spec delete_user(User.t()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def delete_user(%User{} = user) do
    # In a real app, you'd want to properly handle:
    # - Transfer workspace ownership
    # - Archive user data
    # - Cancel subscriptions
    # For now, just soft delete by locking the account
    user
    |> Ecto.Changeset.change(locked_at: DateTime.utc_now())
    |> Repo.update()
  end

  # Private functions

  defp generate_api_key do
    # Generate a secure random API key
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
    |> String.replace(["+", "/"], fn
      "+" -> "-"
      "/" -> "_"
    end)
    # Prefix with "sk_" for secret key
    |> then(&"sk_#{&1}")
  end

  defp hash_api_key(api_key) do
    :crypto.hash(:sha256, api_key)
    |> Base.encode16(case: :lower)
  end

  defp update_last_used(api_key) do
    Task.start(fn ->
      from(k in ApiKey, where: k.id == ^api_key.id)
      |> Repo.update_all(set: [last_used_at: DateTime.utc_now()])
    end)
  end

  defp get_ip_address(conn) do
    forwarded_for = Plug.Conn.get_req_header(conn, "x-forwarded-for")

    case forwarded_for do
      [h | _] ->
        h |> String.split(",") |> List.first() |> String.trim()

      [] ->
        # Convert tuple IP to string properly
        case conn.remote_ip do
          {a, b, c, d} ->
            "#{a}.#{b}.#{c}.#{d}"

          {a, b, c, d, e, f, g, h} ->
            # Format IPv6 address
            "#{Integer.to_string(a, 16)}:#{Integer.to_string(b, 16)}:#{Integer.to_string(c, 16)}:#{Integer.to_string(d, 16)}:#{Integer.to_string(e, 16)}:#{Integer.to_string(f, 16)}:#{Integer.to_string(g, 16)}:#{Integer.to_string(h, 16)}"

          nil ->
            "127.0.0.1"

          _ ->
            "127.0.0.1"
        end
    end
  end

  defp get_user_agent(conn) do
    case Plug.Conn.get_req_header(conn, "user-agent") do
      [ua | _] -> ua
      [] -> nil
    end
  end

  defp get_request_id(conn) do
    case Plug.Conn.get_resp_header(conn, "x-request-id") do
      [id | _] -> id
      [] -> nil
    end
  end

  # Get the appropriate email module based on environment
  defp get_email_module do
    # Check if we should use staging wrapper (staging env OR whitelist enabled in prod)
    if System.get_env("ENVIRONMENT") == "staging" ||
         System.get_env("STAGING_EMAIL_ENABLED") == "true" do
      Sparkline.Email.StagingWrapper
    else
      Sparkline.Mailer
    end
  end
end
