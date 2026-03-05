defmodule PrismaticWeb.Accounts.User do
  @moduledoc """
  User schema for authentication and account management.

  Supports secure password hashing with Bcrypt, email verification,
  MFA, account lockout, and role-based access control.

  ## Fields

  - `email` - User's email address (unique, required)
  - `hashed_password` - Bcrypt hashed password
  - `username` - Optional display name
  - `role` - User role (user, admin, moderator)
  - `confirmed_at` - Email confirmation timestamp
  - `mfa_enabled` - Multi-factor authentication enabled
  - `locked_at` - Account lockout timestamp
  - `credits` - Billing credits balance

  ## Security

  - Bcrypt password hashing with timing attack protection
  - Password strength validation (min 8 chars, mixed case, special chars)
  - Account lockout after failed attempts
  - MFA support with backup codes
  """

  @behaviour Access

  use Ecto.Schema

  import Ecto.Changeset

  # Implement Access behavior for get_in/2 compatibility
  @impl Access
  def fetch(struct, key) do
    case Map.fetch(struct, key) do
      {:ok, value} -> {:ok, value}
      :error -> :error
    end
  end

  @impl Access
  def get_and_update(struct, key, fun) do
    current = Map.get(struct, key)

    case fun.(current) do
      {get, update} -> {get, Map.put(struct, key, update)}
      :pop -> {current, Map.delete(struct, key)}
    end
  end

  @impl Access
  def pop(struct, key, default \\ nil) do
    case Map.fetch(struct, key) do
      {:ok, value} -> {value, Map.delete(struct, key)}
      :error -> {default, struct}
    end
  end

  @type t :: %__MODULE__{
          id: binary(),
          email: String.t(),
          hashed_password: String.t() | nil,
          name: String.t() | nil,
          username: String.t() | nil,
          role: String.t(),
          tenant_id: binary() | nil,
          confirmed_at: DateTime.t() | nil,
          mfa_enabled: boolean(),
          credits: integer(),
          locked_at: DateTime.t() | nil,
          locked_until: DateTime.t() | nil,
          failed_login_attempts: integer(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field(:email, :string)
    field(:password, :string, virtual: true, redact: true)
    field(:hashed_password, :string)
    field(:name, :string)
    field(:role, :string, default: "user")
    field(:confirmed_at, :naive_datetime)
    field(:confirmation_token, :string)
    field(:reset_password_token, :string)
    field(:reset_password_sent_at, :naive_datetime)

    # MFA fields from migration
    field(:mfa_enabled, :boolean, default: false)
    field(:mfa_secret, :binary)
    field(:mfa_backup_codes, {:array, :string}, default: [])
    field(:mfa_backup_codes_generated_at, :utc_datetime)
    field(:mfa_enabled_at, :utc_datetime)

    # Virtual fields for additional data not in DB
    field(:username, :string, virtual: true)
    field(:tenant_id, :binary_id, virtual: true)
    field(:clearance, :string, virtual: true)
    field(:role_bindings, {:array, :map}, virtual: true, default: [])
    field(:avatar_url, :string, virtual: true)
    field(:encrypted_backup_codes, :string, virtual: true)
    field(:credits, :integer, virtual: true, default: 0)
    field(:locked_at, :utc_datetime, virtual: true)
    field(:locked_until, :utc_datetime, virtual: true)
    field(:failed_login_attempts, :integer, virtual: true, default: 0)
    field(:last_failed_login_at, :utc_datetime, virtual: true)

    timestamps(type: :utc_datetime)
  end

  @doc """
  A user changeset for registration.

  ## Options

    * `:hash_password` - Hashes the password so it can be stored securely
      in the database. Defaults to `true`.

    * `:validate_email` - Validates the uniqueness of the email.
      Defaults to `true`.
  """
  @spec registration_changeset(%__MODULE__{}, map(), keyword()) :: Ecto.Changeset.t()
  def registration_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email, :password, :name, :username])
    |> validate_required([:name])
    |> validate_email(opts)
    |> validate_password(opts)
    |> put_default_role()
  end

  @doc """
  A user changeset for changing the email.
  """
  @spec email_changeset(%__MODULE__{}, map(), keyword()) :: Ecto.Changeset.t()
  def email_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email])
    |> validate_email(opts)
    |> case do
      %{changes: %{email: _}} = changeset -> changeset
      %{} = changeset -> add_error(changeset, :email, "did not change")
    end
  end

  @doc """
  A user changeset for changing the password.

  ## Options

    * `:hash_password` - Hashes the password. Defaults to `true`.
  """
  @spec password_changeset(%__MODULE__{}, map(), keyword()) :: Ecto.Changeset.t()
  def password_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:password])
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(opts)
  end

  @doc """
  Creates a confirmation changeset.
  """
  @spec confirm_changeset(Ecto.Changeset.t() | %__MODULE__{}) :: Ecto.Changeset.t()
  def confirm_changeset(%Ecto.Changeset{} = changeset) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    Ecto.Changeset.change(changeset, %{confirmed_at: now})
  end

  def confirm_changeset(%__MODULE__{} = user) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    change(user, %{confirmed_at: now})
  end

  @doc """
  General update changeset.
  """
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(user_or_changeset, attrs) do
    user_or_changeset
    |> cast(attrs, [:email, :name, :username, :role, :confirmed_at, :avatar_url])
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
  end

  @doc """
  Validates the current password otherwise adds an error to the changeset.
  """
  @spec validate_current_password(Ecto.Changeset.t(), String.t()) :: Ecto.Changeset.t()
  def validate_current_password(changeset, password) do
    if valid_password?(changeset.data, password) do
      changeset
    else
      add_error(changeset, :current_password, "is not valid")
    end
  end

  @doc """
  Verifies the password.

  If there is no user or the user doesn't have a password, we call
  `Bcrypt.no_user_verify()` to avoid timing attacks.
  """
  @spec valid_password?(%__MODULE__{} | nil, String.t()) :: boolean()
  def valid_password?(%__MODULE__{hashed_password: hashed_password}, password)
      when is_binary(hashed_password) and byte_size(password) > 0 do
    Bcrypt.verify_pass(password, hashed_password)
  end

  def valid_password?(_, _) do
    Bcrypt.no_user_verify()
    false
  end

  @doc """
  Checks if the account is locked.
  """
  @spec locked?(%__MODULE__{}) :: boolean()
  def locked?(%__MODULE__{locked_until: nil}), do: false

  def locked?(%__MODULE__{locked_until: locked_until}) do
    DateTime.before?(DateTime.utc_now(), locked_until)
  end

  @doc """
  Creates a lockout changeset.
  """
  @spec lockout_changeset(%__MODULE__{}, DateTime.t()) :: Ecto.Changeset.t()
  def lockout_changeset(user, locked_until) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    change(user, %{
      locked_at: now,
      locked_until: locked_until
    })
  end

  @doc """
  Increments failed login attempts.
  """
  @spec failed_login_changeset(%__MODULE__{}) :: Ecto.Changeset.t()
  def failed_login_changeset(user) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    change(user, %{
      failed_login_attempts: (user.failed_login_attempts || 0) + 1,
      last_failed_login_at: now
    })
  end

  @doc """
  Resets failed login attempts after successful login.
  """
  @spec reset_failed_logins_changeset(%__MODULE__{}) :: Ecto.Changeset.t()
  def reset_failed_logins_changeset(user) do
    change(user, %{
      failed_login_attempts: 0,
      last_failed_login_at: nil,
      locked_at: nil,
      locked_until: nil
    })
  end

  # Private functions

  defp validate_email(changeset, opts) do
    changeset
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
    |> maybe_validate_unique_email(opts)
  end

  defp validate_password(changeset, opts) do
    changeset
    |> validate_required([:password])
    |> validate_length(:password, min: 8, max: 72)
    |> validate_format(:password, ~r/[a-z]/, message: "at least one lower case character")
    |> validate_format(:password, ~r/[A-Z]/, message: "at least one upper case character")
    |> validate_format(:password, ~r/[!?@#$%^&*_0-9]/, message: "at least one digit or punctuation character")
    |> maybe_hash_password(opts)
  end

  defp put_default_role(changeset) do
    case get_field(changeset, :role) do
      nil -> put_change(changeset, :role, "user")
      _ -> changeset
    end
  end

  defp maybe_hash_password(changeset, opts) do
    hash_password? = Keyword.get(opts, :hash_password, true)
    password = get_change(changeset, :password)

    if hash_password? && password && changeset.valid? do
      changeset
      |> validate_length(:password, max: 72, count: :bytes)
      |> put_change(:hashed_password, Bcrypt.hash_pwd_salt(password))
      |> delete_change(:password)
    else
      changeset
    end
  end

  defp maybe_validate_unique_email(changeset, opts) do
    if Keyword.get(opts, :validate_email, true) do
      changeset
      |> unsafe_validate_unique(:email, PrismaticWeb.Repo)
      |> unique_constraint(:email)
    else
      changeset
    end
  end
end
