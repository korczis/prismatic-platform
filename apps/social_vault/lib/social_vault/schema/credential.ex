defmodule SocialVault.Schema.Credential do
  @moduledoc """
  Secure credential storage for social media platforms.

  Credentials are encrypted at rest using Cloak and include automatic token refresh
  capabilities for OAuth-based platforms.

  ## Fields

  * `platform` - Social media platform (facebook, linkedin, twitter, etc.)
  * `account_identifier` - Platform-specific account identifier (username, email, etc.)
  * `credential_type` - Type of credential (oauth2, api_key, password, etc.)
  * `access_token` - Encrypted access token (for OAuth)
  * `refresh_token` - Encrypted refresh token (for OAuth)
  * `token_expires_at` - When the access token expires
  * `api_key` - Encrypted API key (for API key auth)
  * `api_secret` - Encrypted API secret (for API key auth)
  * `username` - Encrypted username (for password auth)
  * `password` - Encrypted password (for password auth)
  * `metadata` - Additional platform-specific credential data
  * `last_used_at` - When credential was last used
  * `last_refreshed_at` - When token was last refreshed
  * `status` - Credential status (active, expired, revoked, invalid)
  * `rotation_required_at` - When credential rotation is required

  ## Security

  All sensitive fields are encrypted using Cloak with AES-256-GCM encryption.
  Credentials are automatically marked for rotation based on platform policies.

  ## Examples

      iex> credential = %SocialVault.Schema.Credential{
      ...>   platform: "facebook",
      ...>   account_identifier: "user@example.com",
      ...>   credential_type: "oauth2"
      ...> }
      iex> credential.platform
      "facebook"

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary() | nil,
          platform: String.t(),
          account_identifier: String.t(),
          credential_type: String.t(),
          access_token: String.t() | nil,
          refresh_token: String.t() | nil,
          token_expires_at: DateTime.t() | nil,
          api_key: String.t() | nil,
          api_secret: String.t() | nil,
          username: String.t() | nil,
          password: String.t() | nil,
          metadata: map() | nil,
          last_used_at: DateTime.t() | nil,
          last_refreshed_at: DateTime.t() | nil,
          status: String.t(),
          rotation_required_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "social_vault_credentials" do
    field(:platform, :string)
    field(:account_identifier, :string)
    field(:credential_type, :string)

    # OAuth2 fields - encrypted
    field(:access_token, SocialVault.Encrypted.Binary)
    field(:refresh_token, SocialVault.Encrypted.Binary)
    field(:token_expires_at, :utc_datetime_usec)

    # API Key fields - encrypted
    field(:api_key, SocialVault.Encrypted.Binary)
    field(:api_secret, SocialVault.Encrypted.Binary)

    # Password auth fields - encrypted
    field(:username, SocialVault.Encrypted.Binary)
    field(:password, SocialVault.Encrypted.Binary)

    # Metadata and tracking
    field(:metadata, :map, default: %{})
    field(:last_used_at, :utc_datetime_usec)
    field(:last_refreshed_at, :utc_datetime_usec)
    field(:status, :string, default: "active")
    field(:rotation_required_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(platform account_identifier credential_type status)a
  @optional_fields ~w(access_token refresh_token token_expires_at api_key api_secret
                     username password metadata last_used_at last_refreshed_at
                     rotation_required_at)a

  @valid_platforms ~w(facebook linkedin twitter instagram tiktok youtube github)
  @valid_credential_types ~w(oauth2 api_key password session_cookie)
  @valid_statuses ~w(active expired revoked invalid rotation_required)

  @doc """
  Creates a changeset for a credential.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(credential, attrs) do
    credential
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_platform()
    |> validate_credential_type()
    |> validate_status()
    |> validate_credential_fields()
    |> unique_constraint([:platform, :account_identifier],
      name: :social_vault_credentials_platform_account_index
    )
  end

  @doc """
  Marks credential as used.
  """
  @spec touch_last_used(t()) :: Ecto.Changeset.t()
  def touch_last_used(credential) do
    change(credential, %{last_used_at: DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  @doc """
  Updates OAuth tokens after refresh.
  """
  @spec update_tokens(t(), String.t(), String.t() | nil, DateTime.t()) :: Ecto.Changeset.t()
  def update_tokens(credential, access_token, refresh_token, expires_at) do
    attrs = %{
      access_token: access_token,
      token_expires_at: expires_at,
      last_refreshed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: "active"
    }

    attrs =
      if refresh_token do
        Map.put(attrs, :refresh_token, refresh_token)
      else
        attrs
      end

    cast(credential, attrs, [
      :access_token,
      :refresh_token,
      :token_expires_at,
      :last_refreshed_at,
      :status
    ])
  end

  @doc """
  Marks credential as expired.
  """
  @spec mark_expired(t()) :: Ecto.Changeset.t()
  def mark_expired(credential) do
    change(credential, %{status: "expired"})
  end

  @doc """
  Marks credential as requiring rotation.
  """
  @spec require_rotation(t(), DateTime.t()) :: Ecto.Changeset.t()
  def require_rotation(credential, rotation_required_at \\ nil) do
    rotation_required_at =
      rotation_required_at || DateTime.utc_now() |> DateTime.truncate(:second)

    change(credential, %{
      status: "rotation_required",
      rotation_required_at: rotation_required_at
    })
  end

  @doc """
  Checks if token is expired or about to expire.
  """
  @spec token_expired?(t(), integer()) :: boolean()
  def token_expired?(credential, buffer_seconds \\ 300) do
    case credential.token_expires_at do
      nil ->
        false

      expires_at ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        buffer = DateTime.add(now, buffer_seconds, :second)
        DateTime.compare(expires_at, buffer) == :lt
    end
  end

  # Private functions

  defp validate_platform(changeset) do
    validate_inclusion(changeset, :platform, @valid_platforms,
      message: "must be one of: #{Enum.join(@valid_platforms, ", ")}"
    )
  end

  defp validate_credential_type(changeset) do
    validate_inclusion(changeset, :credential_type, @valid_credential_types,
      message: "must be one of: #{Enum.join(@valid_credential_types, ", ")}"
    )
  end

  defp validate_status(changeset) do
    validate_inclusion(changeset, :status, @valid_statuses,
      message: "must be one of: #{Enum.join(@valid_statuses, ", ")}"
    )
  end

  defp validate_credential_fields(changeset) do
    case get_field(changeset, :credential_type) do
      "oauth2" ->
        validate_required(changeset, [:access_token])

      "api_key" ->
        validate_required(changeset, [:api_key])

      "password" ->
        validate_required(changeset, [:username, :password])

      _ ->
        changeset
    end
  end
end
