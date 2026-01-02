defmodule PrismaticHawkeye.Accounts.User do
  @moduledoc """
  Hawkeye User schema for isolated authentication.

  Minimal MVP schema with email/password authentication only.
  Uses bcrypt for password hashing and includes timing attack protection.

  ## Fields

  * `:email` - User's email address (unique, case-insensitive)
  * `:hashed_password` - bcrypt hash of user's password
  * `:password` - Virtual field for password input (not stored)
  * `:confirmed_at` - Optional email confirmation timestamp

  ## Security Features

  * Timing attack protection via `Bcrypt.no_user_verify/0`
  * Password strength validation (12-72 chars, mixed case + symbols)
  * Email normalization (case-insensitive)
  * Secure password hashing with bcrypt
  """
  use Ecto.Schema
  import Ecto.Changeset

  # Import Bcrypt functions for password hashing
  import Bcrypt, only: [verify_pass: 2, no_user_verify: 0, hash_pwd_salt: 1]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "hawkeye_users" do
    field(:email, :string)
    field(:hashed_password, :string)
    field(:password, :string, virtual: true, redact: true)
    field(:confirmed_at, :naive_datetime)

    timestamps(type: :utc_datetime)
  end

  @doc """
  A user changeset for registration.

  It is important to validate the length of both email and password.
  Otherwise databases may truncate the email without warnings, which
  could lead to unpredictable or insecure behaviour. Long passwords may
  also be very expensive to hash for certain algorithms.

  ## Options

    * `:hash_password` - Hashes the password so it can be stored securely
      in the database and ensures the password field is cleared to prevent
      leaks in the logs. If password hashing is not needed and clearing the
      password field is not desired (like when using this changeset for
      validations on a LiveView form), this option can be set to `false`.
      Defaults to `true`.

    * `:validate_email` - Validates the uniqueness of the email, in case
      you don't want to validate the uniqueness of the email (like when
      using this changeset for validations on a LiveView form before
      submitting the form), this option can be set to `false`.
      Defaults to `true`.
  """
  @spec registration_changeset(term(), map(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Executes registration changeset.

    iex> PrismaticHawkeye.Accounts.User.registration_changeset(arg_1, %{}, arg_1)
    result

    iex> PrismaticHawkeye.Accounts.User.registration_changeset(arg_2, %{}, arg_2)
    result

    iex> PrismaticHawkeye.Accounts.User.registration_changeset(arg_3, %{}, arg_3)
    result
  """
  def registration_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email, :password])
    |> validate_email(opts)
    |> validate_password(opts)
  end

  @doc """
  A user changeset for changing the password.

  ## Options

    * `:hash_password` - Hashes the password so it can be stored securely
      in the database and ensures the password field is cleared to prevent
      leaks in the logs. If password hashing is not needed and clearing the
      password field is not desired (like when using this changeset for
      validations on a LiveView form), this option can be set to `false`.
      Defaults to `true`.
  """
  @spec password_changeset(term(), map(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Executes password changeset.

    iex> PrismaticHawkeye.Accounts.User.password_changeset(arg_1, %{}, arg_1)
    result

    iex> PrismaticHawkeye.Accounts.User.password_changeset(arg_2, %{}, arg_2)
    result

    iex> PrismaticHawkeye.Accounts.User.password_changeset(arg_3, %{}, arg_3)
    result
  """
  def password_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:password])
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(opts)
  end

  @doc """
  Confirms the account by setting `confirmed_at`.
  """
  @spec confirm_changeset(term()) :: Ecto.Changeset.t()
  @doc """
  Executes confirm changeset.

    iex> PrismaticHawkeye.Accounts.User.confirm_changeset(arg_1)
    result

    iex> PrismaticHawkeye.Accounts.User.confirm_changeset(arg_2)
    result

    iex> PrismaticHawkeye.Accounts.User.confirm_changeset(arg_3)
    result
  """
  def confirm_changeset(user) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
    change(user, confirmed_at: now)
  end

  @doc """
  Verifies the password.

  If there is no user or the user doesn't have a password, we call
  `Bcrypt.no_user_verify/0` to avoid timing attacks.
  """
  @spec valid_password?(term(), binary()) :: boolean()
  def valid_password?(%PrismaticHawkeye.Accounts.User{hashed_password: hashed_password}, password)
      when is_binary(hashed_password) and byte_size(password) > 0 do
    verify_pass(password, hashed_password)
  end

  def valid_password?(_, _) do
    no_user_verify()
    false
  end

  @doc """
  Validates the current password otherwise adds an error to the changeset.
  """
  @spec validate_current_password(Ecto.Changeset.t(), binary()) :: Ecto.Changeset.t()
  @doc """
  Validates current password given changeset and given password.

    iex> PrismaticHawkeye.Accounts.User.validate_current_password(changeset, arg_1)
    {:ok, validated}

    iex> PrismaticHawkeye.Accounts.User.validate_current_password(changeset, arg_2)
    {:ok, validated}

    iex> PrismaticHawkeye.Accounts.User.validate_current_password(changeset, arg_3)
    {:ok, validated}
  """
  def validate_current_password(changeset, password) do
    if valid_password?(changeset.data, password) do
      changeset
    else
      add_error(changeset, :current_password, "is not valid")
    end
  end

  @doc false
  @spec changeset(term(), map()) :: Ecto.Changeset.t()
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :confirmed_at])
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
    |> unique_constraint(:email)
  end

  defp validate_email(changeset, opts) do
    changeset
    |> validate_required([:email])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
    |> normalize_email()
    |> maybe_validate_unique_email(opts)
  end

  defp normalize_email(changeset) do
    case get_change(changeset, :email) do
      nil -> changeset
      email -> put_change(changeset, :email, String.downcase(email))
    end
  end

  defp validate_password(changeset, opts) do
    changeset
    |> validate_required([:password])
    |> validate_length(:password, min: 12, max: 72)
    |> validate_format(:password, ~r/[a-z]/, message: "at least one lower case character")
    |> validate_format(:password, ~r/[A-Z]/, message: "at least one upper case character")
    |> validate_format(:password, ~r/[!?@#$%^&*_0-9]/, message: "at least one digit or punctuation character")
    |> maybe_hash_password(opts)
  end

  defp maybe_hash_password(changeset, opts) do
    hash_password? = Keyword.get(opts, :hash_password, true)
    password = get_change(changeset, :password)

    if hash_password? && password && changeset.valid? do
      changeset
      # If using Bcrypt, then further validate it is at most 72 bytes long
      |> validate_length(:password, max: 72, count: :bytes)
      # Hashing could be done with `Ecto.Changeset.prepare_changes/2`, but that
      # would keep the database transaction open longer and hurt performance.
      |> put_change(:hashed_password, hash_pwd_salt(password))
      |> delete_change(:password)
    else
      changeset
    end
  end

  defp maybe_validate_unique_email(changeset, opts) do
    if Keyword.get(opts, :validate_email, true) do
      changeset
      |> unsafe_validate_unique(:email, PrismaticHawkeye.Repo)
      |> unique_constraint(:email)
    else
      changeset
    end
  end
end