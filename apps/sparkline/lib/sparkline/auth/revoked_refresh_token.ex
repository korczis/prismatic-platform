defmodule Sparkline.Auth.RevokedRefreshToken do
  @moduledoc """
  Schema for tracking revoked JWT refresh tokens.

  When a refresh token is rotated (exchanged for a new one), the old token
  is recorded here to prevent replay attacks. Entries are automatically
  cleaned up after the token's TTL expires, as they are no longer needed
  for revocation checks.
  """
  use Ecto.Schema
  import Ecto.Query

  alias Sparkline.Auth.User
  alias Sparkline.Repo

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "revoked_refresh_tokens" do
    field :token_hash, :string
    field :expires_at, :utc_datetime_usec
    field :revoked_at, :utc_datetime_usec

    belongs_to :user, User

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc """
  Returns true if the given token has been revoked.
  """
  @spec revoked?(String.t()) :: boolean()
  def revoked?(token) when is_binary(token) do
    hash = hash_token(token)

    from(r in __MODULE__, where: r.token_hash == ^hash)
    |> Repo.exists?()
  end

  @doc """
  Revokes a refresh token by storing its hash in the revocation table.
  """
  @spec revoke(String.t(), String.t(), DateTime.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def revoke(token, user_id, expires_at) when is_binary(token) do
    %__MODULE__{
      token_hash: hash_token(token),
      user_id: user_id,
      expires_at: expires_at,
      revoked_at: DateTime.utc_now()
    }
    |> Repo.insert(on_conflict: :nothing)
  end

  @doc """
  Removes expired revocation entries that are no longer needed.
  Returns the number of deleted rows.
  """
  @spec cleanup_expired() :: {non_neg_integer(), nil}
  def cleanup_expired do
    now = DateTime.utc_now()

    from(r in __MODULE__, where: r.expires_at < ^now)
    |> Repo.delete_all()
  end

  @doc """
  Revokes all refresh tokens for a user (e.g., on password change).
  This is a convenience function - individual tokens should still be
  revoked via `revoke/3` during normal rotation.
  """
  @spec revoke_all_for_user(String.t()) :: {non_neg_integer(), nil}
  def revoke_all_for_user(user_id) do
    from(r in __MODULE__, where: r.user_id == ^user_id)
    |> Repo.delete_all()
  end

  defp hash_token(token) do
    :crypto.hash(:sha256, token)
    |> Base.encode16(case: :lower)
  end
end
