defmodule PrismaticWeb.Plugs.RequireMfa do
  @moduledoc """
  Plug to enforce Multi-Factor Authentication (MFA) for users who require it.

  This plug checks if:
  1. The user requires MFA based on their role
  2. The user has MFA enabled
  3. The user has completed MFA verification in this session

  If MFA is required but not verified, the user is redirected to the MFA verification page.

  ## Usage

      # In router.ex
      pipeline :protected do
        plug :browser
        plug PrismaticWeb.Plugs.Auth
        plug PrismaticWeb.Plugs.RequireAuthenticatedUser
        plug PrismaticWeb.Plugs.RequireMfa
      end

  ## Options

  - `:skip_grace_period` - Whether to skip the grace period check (default: false)
  - `:redirect_to` - Path to redirect for MFA verification (default: "/auth/mfa/verify")

  ## Session Keys

  - `:mfa_verified` - Boolean indicating if MFA has been verified in this session
  - `:mfa_verified_at` - Timestamp of when MFA was verified
  - `:mfa_pending_user_id` - User ID pending MFA verification

  ## Examples

      # Default behavior
      plug PrismaticWeb.Plugs.RequireMfa

      # Skip grace period (strict enforcement)
      plug PrismaticWeb.Plugs.RequireMfa, skip_grace_period: true

      # Custom redirect path
      plug PrismaticWeb.Plugs.RequireMfa, redirect_to: "/security/mfa"
  """

  import Phoenix.Controller
  import Plug.Conn

  alias PrismaticWeb.Accounts.MFA

  @default_redirect_path "/auth/mfa/verify"
  @mfa_session_timeout_hours 8

  def init(opts) do
    %{
      skip_grace_period: Keyword.get(opts, :skip_grace_period, false),
      redirect_to: Keyword.get(opts, :redirect_to, @default_redirect_path)
    }
  end

  @spec call(term(), term()) :: term()
  def call(conn, opts) do
    user = Map.get(conn.assigns, :current_user)

    cond do
      # No user authenticated - let RequireAuthenticatedUser handle it
      is_nil(user) ->
        conn

      # User doesn't require MFA
      not MFA.is_mfa_required?(user) ->
        conn

      # MFA is required and user has it enabled - check verification
      user.mfa_enabled ->
        check_mfa_verification(conn, user, opts)

      # MFA is required but not enabled - check grace period
      true ->
        handle_mfa_not_enabled(conn, user, opts)
    end
  end

  # Check if MFA has been verified in this session
  defp check_mfa_verification(conn, user, opts) do
    if get_session(conn, :mfa_verified) do
      # Check if verification is still valid (within timeout)
      verified_at = get_session(conn, :mfa_verified_at)

      if mfa_session_valid?(verified_at) do
        conn
      else
        # Session expired, require re-verification
        require_mfa_verification(conn, user, opts)
      end
    else
      # Not verified yet
      require_mfa_verification(conn, user, opts)
    end
  end

  # Handle case where MFA is required but user hasn't enabled it yet
  defp handle_mfa_not_enabled(conn, _user, %{skip_grace_period: true} = _opts) do
    # Grace period disabled - redirect to setup immediately
    conn
    |> put_flash(:warning, "You must set up Multi-Factor Authentication to continue.")
    |> redirect(to: "/settings/security/mfa")
    |> halt()
  end

  defp handle_mfa_not_enabled(conn, user, _opts) do
    if MFA.in_grace_period?(user) do
      # Still in grace period - show warning but allow access
      grace_end = MFA.get_grace_period_end(user)
      days_left = DateTime.diff(grace_end, DateTime.truncate(DateTime.utc_now(), :second), :day)

      put_flash(
        conn,
        :warning,
        "You have #{days_left} days to set up Multi-Factor Authentication. " <>
          "Visit Security Settings to enable MFA."
      )
    else
      # Grace period expired - force setup
      conn
      |> put_flash(
        :error,
        "Multi-Factor Authentication is required for your account. " <>
          "Please set it up now to continue."
      )
      |> redirect(to: "/settings/security/mfa")
      |> halt()
    end
  end

  # Redirect user to MFA verification page
  defp require_mfa_verification(conn, user, %{redirect_to: redirect_path}) do
    conn
    |> put_session(:mfa_pending_user_id, user.id)
    |> delete_session(:mfa_verified)
    |> delete_session(:mfa_verified_at)
    |> put_flash(:info, "Please enter your verification code to continue.")
    |> redirect(to: redirect_path)
    |> halt()
  end

  # Check if MFA session verification is still valid
  defp mfa_session_valid?(nil), do: false

  defp mfa_session_valid?(verified_at) when is_binary(verified_at) do
    case DateTime.from_iso8601(verified_at) do
      {:ok, dt, _offset} ->
        mfa_session_valid?(dt)

      _ ->
        false
    end
  end

  defp mfa_session_valid?(%DateTime{} = verified_at) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    timeout_seconds = @mfa_session_timeout_hours * 3600

    DateTime.diff(now, verified_at, :second) < timeout_seconds
  end

  defp mfa_session_valid?(_), do: false

  @doc """
  Marks MFA as verified for the current session.

  Call this after successful MFA verification to allow the user to proceed.

  ## Examples

      conn
      |> RequireMfa.mark_mfa_verified()
      |> redirect(to: "/dashboard")
  """
  @spec mark_mfa_verified(term()) :: term()
  def mark_mfa_verified(conn) do
    conn
    |> put_session(:mfa_verified, true)
    |> put_session(:mfa_verified_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601())
    |> delete_session(:mfa_pending_user_id)
  end

  @doc """
  Clears MFA verification from the session.

  Call this on logout or when you want to require re-verification.

  ## Examples

      conn
      |> RequireMfa.clear_mfa_verification()
      |> redirect(to: "/login")
  """
  @spec clear_mfa_verification(term()) :: term()
  def clear_mfa_verification(conn) do
    conn
    |> delete_session(:mfa_verified)
    |> delete_session(:mfa_verified_at)
    |> delete_session(:mfa_pending_user_id)
  end
end
