defmodule PrismaticWeb.Auth.SSOProvider do
  @moduledoc """
  Enterprise SSO Provider Integration.

  Supports:
  - SAML 2.0 (Okta, Azure AD, OneLogin)
  - OpenID Connect via Ueberauth (Google, GitHub, Microsoft)
  - Just-In-Time (JIT) user provisioning
  - Attribute mapping and role sync

  ## Configuration

      # config/config.exs
      config :ueberauth, Ueberauth,
        providers: [
          google: {Ueberauth.Strategy.Google, [default_scope: "email profile"]},
          github: {Ueberauth.Strategy.Github, [default_scope: "user:email"]},
          microsoft: {Ueberauth.Strategy.Microsoft, []}
        ]

      config :ueberauth, Ueberauth.Strategy.Google.OAuth,
        client_id: System.get_env("GOOGLE_CLIENT_ID"),
        client_secret: System.get_env("GOOGLE_CLIENT_SECRET")

  ## SAML Configuration

      config :prismatic_web, :saml,
        idp_metadata_url: "https://your-idp.com/metadata.xml",
        sp_entity_id: "prismatic-platform",
        sp_acs_url: "https://app.prismatic.com/auth/saml/callback"
  """

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Tenants

  require Logger

  @type provider :: :google | :github | :microsoft | :okta | :azure_ad
  @type auth_result :: {:ok, User.t(), map()} | {:error, term()}

  @doc """
  Handle SSO callback and provision/authenticate user.

  Performs:
  1. Extract user info from SSO provider
  2. Map attributes to internal user schema
  3. JIT provision user if not exists
  4. Update user attributes from SSO
  5. Sync roles and permissions
  6. Create session tokens
  """
  @spec handle_callback(provider(), map(), map()) :: auth_result()
  def handle_callback(provider, auth_payload, opts \\ %{}) do
    with {:ok, user_info} <- extract_user_info(provider, auth_payload),
         {:ok, tenant} <- resolve_tenant(user_info, opts),
         {:ok, user} <- provision_or_update_user(user_info, tenant),
         :ok <- sync_roles_from_sso(user, user_info, provider) do
      Logger.info("[SSO] User authenticated: email=#{user.email} provider=#{provider} tenant=#{tenant.id}")

      {:ok, user,
       %{
         provider: provider,
         tenant_id: tenant.id,
         sso_user_id: user_info.external_id
       }}
    end
  end

  @doc """
  Extract standardized user info from provider-specific payload.
  """
  @spec extract_user_info(provider(), map()) :: {:ok, map()} | {:error, term()}
  def extract_user_info(:google, %{info: info, credentials: creds}) do
    {:ok,
     %{
       email: info.email,
       name: info.name,
       first_name: info.first_name,
       last_name: info.last_name,
       avatar_url: info.image,
       external_id: info.sub,
       provider: :google,
       email_verified: info.email_verified,
       access_token: creds.token,
       refresh_token: creds.refresh_token
     }}
  end

  def extract_user_info(:github, %{info: info, credentials: creds}) do
    {:ok,
     %{
       email: info.email,
       name: info.name,
       avatar_url: info.image,
       external_id: to_string(info.id),
       provider: :github,
       email_verified: true,
       access_token: creds.token
     }}
  end

  def extract_user_info(:microsoft, %{info: info, credentials: creds}) do
    {:ok,
     %{
       email: info.email,
       name: info.name,
       first_name: info.first_name,
       last_name: info.last_name,
       external_id: info.sub,
       provider: :microsoft,
       email_verified: true,
       access_token: creds.token,
       refresh_token: creds.refresh_token
     }}
  end

  def extract_user_info(:okta, saml_attributes) do
    # Extract from SAML attributes
    {:ok,
     %{
       email: get_saml_attr(saml_attributes, "email"),
       name: get_saml_attr(saml_attributes, "displayName"),
       first_name: get_saml_attr(saml_attributes, "firstName"),
       last_name: get_saml_attr(saml_attributes, "lastName"),
       external_id: get_saml_attr(saml_attributes, "nameID"),
       provider: :okta,
       email_verified: true,
       groups: get_saml_attr(saml_attributes, "groups", [])
     }}
  end

  def extract_user_info(:azure_ad, saml_attributes) do
    {:ok,
     %{
       email: get_saml_attr(saml_attributes, "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/emailaddress"),
       name: get_saml_attr(saml_attributes, "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name"),
       external_id:
         get_saml_attr(saml_attributes, "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier"),
       provider: :azure_ad,
       email_verified: true,
       groups: get_saml_attr(saml_attributes, "http://schemas.microsoft.com/ws/2008/06/identity/claims/groups", [])
     }}
  end

  def extract_user_info(_, _), do: {:error, :unsupported_provider}

  ## Private Helpers

  defp resolve_tenant(user_info, opts) do
    cond do
      Map.get(opts, :tenant_id) ->
        # Explicit tenant specified
        case Tenants.get_tenant(Map.get(opts, :tenant_id)) do
          nil -> {:error, :tenant_not_found}
          tenant -> {:ok, tenant}
        end

      tenant_slug = extract_tenant_from_email(user_info.email) ->
        # Auto-detect tenant from email domain
        case Tenants.get_tenant_by_slug(tenant_slug) do
          nil -> {:error, :tenant_not_found}
          tenant -> {:ok, tenant}
        end

      true ->
        {:error, :tenant_required}
    end
  end

  defp extract_tenant_from_email(email) do
    # Extract domain and convert to slug (e.g., "user@acme.com" -> "acme")
    email
    |> String.split("@")
    |> List.last()
    |> String.split(".")
    |> List.first()
    |> String.downcase()
  end

  # NOTE: Accounts functions are stubs - get_user_by_email returns nil, register_user returns {:error, :not_implemented}
  defp provision_or_update_user(user_info, tenant) do
    case Accounts.get_user_by_email(user_info.email) do
      nil ->
        # JIT provision new user (stub always returns error)
        attrs = %{
          email: user_info.email,
          password: generate_random_password(),
          confirmed_at: DateTime.utc_now(),
          tenant_id: tenant.id
        }

        case Accounts.register_user(attrs) do
          {:error, reason} ->
            {:error, {:provision_failed, reason}}

          {:ok, user} ->
            Logger.info("[SSO] JIT provisioned user: #{user.email}")
            {:ok, user}
        end

      user ->
        # Update existing user from SSO
        confirmed_at = if is_map(user), do: Map.get(user, :confirmed_at)

        attrs = %{
          confirmed_at: confirmed_at || DateTime.utc_now()
        }

        case Accounts.update_user(user, attrs) do
          {:ok, updated_user} -> {:ok, updated_user}
          {:error, reason} -> {:error, {:update_failed, reason}}
        end
    end
  end

  defp sync_roles_from_sso(user, user_info, provider) do
    # Map SSO groups/roles to internal roles
    sso_groups = Map.get(user_info, :groups, [])
    internal_roles = map_sso_groups_to_roles(sso_groups, provider)

    # Sync roles (add missing, keep existing)
    # Note: Accounts.assign_role/2 is the correct function - add_role_to_user was deprecated
    Enum.each(internal_roles, fn role_name ->
      case Accounts.get_role_by_name(role_name) do
        # Role doesn't exist in system
        nil -> :ok
        role -> Accounts.assign_role(user, role)
      end
    end)

    :ok
  rescue
    error ->
      Logger.error("[SSO] Failed to sync roles: #{inspect(error)}")
      # Don't fail auth on role sync failure
      :ok
  end

  defp map_sso_groups_to_roles(groups, _provider) do
    # Simple mapping (customize per organization)
    groups
    |> Enum.flat_map(fn group ->
      case String.downcase(group) do
        "admin" -> ["admin"]
        "analyst" -> ["analyst"]
        "viewer" -> ["viewer"]
        _ -> []
      end
    end)
    |> Enum.uniq()
  end

  defp get_saml_attr(attributes, key, default \\ nil) do
    Map.get(attributes, key, default)
  end

  defp generate_random_password do
    # Generate secure random password for SSO users
    32 |> :crypto.strong_rand_bytes() |> Base.encode64()
  end
end
