defmodule PrismaticWeb.Accounts.User do
  @moduledoc """
  Stub schema for user accounts.
  This is a placeholder until the full accounts system is implemented.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "users" do
    field(:email, :string)
    field(:password_hash, :string)
    field(:hashed_password, :string)
    field(:confirmed_at, :utc_datetime)
    field(:username, :string)
    field(:role, :string)
    field(:tenant_id, :binary_id)
    field(:clearance, :string)
    field(:role_bindings, {:array, :map}, default: [])
    field(:avatar_url, :string)

    # MFA fields
    field(:mfa_enabled, :boolean, default: false)
    field(:mfa_secret, :string)
    field(:encrypted_backup_codes, :string)
    field(:mfa_backup_codes, {:array, :string}, default: [])

    # Billing fields
    field(:credits, :integer, default: 0)

    # Account lockout fields
    field(:locked_at, :utc_datetime)
    field(:locked_until, :utc_datetime)
    field(:failed_login_attempts, :integer, default: 0)
    field(:last_failed_login_at, :utc_datetime)

    timestamps()
  end

  @doc """
  Creates a confirmation changeset.
  Stub implementation.
  """
  @spec confirm_changeset(Ecto.Changeset.t() | %__MODULE__{}) :: Ecto.Changeset.t()
  def confirm_changeset(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.change(changeset, %{confirmed_at: DateTime.truncate(DateTime.utc_now(), :second)})
  end

  def confirm_changeset(%__MODULE__{} = user) do
    user
    |> change()
    |> change(%{confirmed_at: DateTime.truncate(DateTime.utc_now(), :second)})
  end

  @doc """
  Creates a password changeset.
  Stub implementation.
  """
  @spec password_changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def password_changeset(%__MODULE__{} = user, attrs) do
    user
    |> cast(attrs, [:password_hash])
    |> validate_required([:password_hash])
  end

  @doc """
  Creates a general changeset.
  Stub implementation.
  """
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(user_or_changeset, attrs) do
    user_or_changeset
    |> cast(attrs, [:email, :username, :role, :confirmed_at])
    |> validate_required([:email])
  end

  @doc """
  Validates password.
  Stub implementation - always returns false.
  """
  @spec valid_password?(%__MODULE__{}, String.t()) :: boolean()
  def valid_password?(_user, _password) do
    false
  end
end
