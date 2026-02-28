defmodule Prismatic.Accounts.User do
  @moduledoc """
  User schema for authentication and account management.

  Supports secure password hashing with Bcrypt, email verification,
  and role-based access control.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary(),
          email: String.t(),
          hashed_password: String.t(),
          name: String.t(),
          role: String.t(),
          confirmed_at: DateTime.t() | nil,
          confirmation_token: String.t() | nil,
          reset_password_token: String.t() | nil,
          reset_password_sent_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field :email, :string
    field :hashed_password, :string
    field :password, :string, virtual: true, redact: true
    field :name, :string
    field :role, :string, default: "user"
    field :terms_accepted, :boolean, virtual: true

    # Email verification
    field :confirmed_at, :utc_datetime
    field :confirmation_token, :string

    # Password reset
    field :reset_password_token, :string
    field :reset_password_sent_at, :utc_datetime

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
  @spec registration_changeset(term(), term(), term()) :: term()
  def registration_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email, :password, :name, :terms_accepted])
    |> validate_email(opts)
    |> validate_password(opts)
    |> validate_name()
    |> validate_terms_accepted()
    |> put_role()
  end

  @doc """
  A user changeset for changing the email.

  It requires the email to change otherwise an error is added.
  """
  @spec email_changeset(term(), term(), term()) :: term()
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

    * `:hash_password` - Hashes the password so it can be stored securely
      in the database and ensures the password field is cleared to prevent
      leaks in the logs. If password hashing is not needed and clearing the
      password field is not desired (like when using this changeset for
      validations on a LiveView form), this option can be set to `false`.
      Defaults to `true`.
  """
  @spec password_changeset(term(), term(), term()) :: term()
  def password_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:password])
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(opts)
  end

  @doc """
  Changeset for email confirmation.
  """
  @spec confirm_changeset(term()) :: term()
  def confirm_changeset(user) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    change(user, %{
      confirmed_at: now,
      confirmation_token: nil
    })
  end

  @doc """
  Changeset for password reset token.
  """
  @spec reset_password_changeset(term(), term()) :: term()
  def reset_password_changeset(user, token) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    change(user, %{
      reset_password_token: token,
      reset_password_sent_at: now
    })
  end

  @doc """
  Validates the current password otherwise adds an error to the changeset.
  """
  @spec validate_current_password(term(), term()) :: :ok | {:error, term()}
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
  def valid_password?(%__MODULE__{hashed_password: hashed_password}, password)
      when is_binary(hashed_password) and byte_size(password) > 0 do
    Bcrypt.verify_pass(password, hashed_password)
  end

  def valid_password?(_, _) do
    Bcrypt.no_user_verify()
    false
  end

  @doc """
  Validates that email confirmation token is valid.
  """
  def valid_confirmation_token?(%__MODULE__{confirmation_token: token}, token)
      when is_binary(token) and byte_size(token) > 0, do: true

  def valid_confirmation_token?(_, _), do: false

  @doc """
  Validates that password reset token is valid and not expired.
  """
  def valid_reset_token?(
        %__MODULE__{
          reset_password_token: token,
          reset_password_sent_at: sent_at
        },
        token
      )
      when is_binary(token) and byte_size(token) > 0 do
    # Token is valid for 1 hour
    expires_at = DateTime.add(sent_at, 3600, :second)
    DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), expires_at) == :lt
  end

  def valid_reset_token?(_, _), do: false

  @doc """
  A user changeset for admin use.

  Allows setting the role and bypassing certain validations.
  """
  @spec admin_changeset(term(), term()) :: term()
  def admin_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :name, :role, :confirmed_at])
    |> validate_required([:email, :name, :role])
    # Skip uniqueness check for admin updates
    |> validate_email(validate_email: false)
    |> validate_role()
  end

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
    |> validate_format(:password, ~r/[!?@#$%^&*_0-9]/,
      message: "at least one digit or punctuation character"
    )
    |> maybe_hash_password(opts)
  end

  defp validate_name(changeset) do
    changeset
    |> validate_required([:name])
    |> validate_length(:name, min: 2, max: 80)
    |> validate_format(:name, ~r/^[a-zA-ZáčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ\s\-'\.]+$/u,
      message: "must contain only letters, spaces, hyphens, apostrophes, and dots"
    )
  end

  defp put_role(changeset) do
    # Default role to "user" if not provided
    case get_field(changeset, :role) do
      nil -> put_change(changeset, :role, "user")
      _ -> changeset
    end
  end

  defp validate_role(changeset) do
    validate_inclusion(changeset, :role, ["user", "admin", "moderator"])
  end

  defp maybe_hash_password(changeset, opts) do
    hash_password? = Keyword.get(opts, :hash_password, true)
    password = get_change(changeset, :password)

    if hash_password? && password && changeset.valid? do
      changeset
      # If using Bcrypt, then further validate it is at most 72 bytes long
      |> validate_length(:password, max: 72, count: :bytes)
      # Hashes the password in the background
      |> put_change(:hashed_password, Bcrypt.hash_pwd_salt(password))
      |> delete_change(:password)
    else
      changeset
    end
  end

  defp maybe_validate_unique_email(changeset, opts) do
    if Keyword.get(opts, :validate_email, true) do
      changeset
      |> unsafe_validate_unique(:email, Prismatic.Repo)
      |> unique_constraint(:email)
    else
      changeset
    end
  end

  defp validate_terms_accepted(changeset) do
    if get_change(changeset, :terms_accepted) == true do
      changeset
    else
      add_error(changeset, :terms_accepted, "musíte souhlasit s podmínkami používání")
    end
  end

  @doc """
  A user changeset for updating user attributes.

  Allows updating name, email, and other non-sensitive fields.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(user, attrs) do
    user
    |> cast(attrs, [:name, :email, :role])
    |> validate_required([:name, :email])
    |> validate_email([])
  end
end
