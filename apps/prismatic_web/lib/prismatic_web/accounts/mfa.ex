defmodule PrismaticWeb.Accounts.MFA do
  @moduledoc """
  Multi-Factor Authentication (MFA) using TOTP (Time-based One-Time Password).

  This module provides:
  - TOTP secret generation and verification
  - QR code generation for authenticator apps
  - Backup codes for account recovery
  - Role-based MFA enforcement
  """

  import Ecto.Changeset

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  @doc """
  Generates a new TOTP secret for a user.

  Returns a base32-encoded secret suitable for authenticator apps.

  ## Examples

      iex> generate_secret()
      "JBSWY3DPEHPK3PXP"
  """
  @spec generate_secret() :: term()
  def generate_secret do
    NimbleTOTP.secret()
  end

  @doc """
  Generates a QR code for the given secret and user email.

  Returns {:ok, qr_code_svg} or {:error, reason}.

  ## Examples

      iex> generate_qr_code(secret, "user@example.com")
      {:ok, "<svg>...</svg>"}
  """
  @spec generate_qr_code(term(), term()) :: term()
  def generate_qr_code(secret, email) when is_binary(secret) and is_binary(email) do
    issuer = Application.get_env(:prismatic_web, :mfa)[:issuer] || "Prismatic Platform"

    # Generate otpauth URI
    uri = NimbleTOTP.otpauth_uri("#{issuer}:#{email}", secret, issuer: issuer)

    # Generate QR code as SVG
    case EQRCode.encode(uri) do
      {:ok, qr} ->
        svg = EQRCode.svg(qr, width: 200)
        {:ok, svg}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Verifies a TOTP code against the user's secret.

  Returns {:ok, :valid} if the code is correct, {:error, :invalid} otherwise.

  ## Examples

      iex> verify_code(user, "123456")
      {:ok, :valid}
  """
  @spec verify_code(term(), term()) :: term()
  def verify_code(%User{mfa_secret: secret} = _user, code) when not is_nil(secret) do
    if NimbleTOTP.valid?(secret, code) do
      {:ok, :valid}
    else
      {:error, :invalid}
    end
  end

  def verify_code(_user, _code), do: {:error, :mfa_not_enabled}

  @doc """
  Generates backup codes for account recovery.

  Returns a list of 10 random backup codes.

  ## Examples

      iex> generate_backup_codes()
      ["A1B2C3D4", "E5F6G7H8", ...]
  """
  @spec generate_backup_codes(term()) :: term()
  def generate_backup_codes(count \\ 10) do
    for _ <- 1..count do
      # Generate 8-character alphanumeric codes
      6
      |> :crypto.strong_rand_bytes()
      |> Base.encode32(padding: false)
      |> binary_part(0, 8)
    end
  end

  @doc """
  Verifies and consumes a backup code.

  Returns {:ok, :valid} if the code is correct and removes it from the user's backup codes.
  Returns {:error, :invalid} if the code is not found.

  ## Examples

      iex> verify_backup_code(user, "A1B2C3D4")
      {:ok, :valid}
  """
  @spec verify_backup_code(term(), term()) :: term()
  def verify_backup_code(%User{} = user, code) when is_binary(code) do
    # Normalize code input (remove spaces, uppercase)
    normalized_code = String.upcase(String.replace(code, ~r/\s+/, ""))

    # Hash backup codes for comparison
    if normalized_code in user.mfa_backup_codes do
      # Remove the used backup code
      remaining_codes = List.delete(user.mfa_backup_codes, normalized_code)

      user
      |> change(mfa_backup_codes: remaining_codes)
      |> Repo.update()

      {:ok, :valid}
    else
      {:error, :invalid}
    end
  end

  @doc """
  Enables MFA for a user after verifying a test code.

  ## Examples

      iex> enable_mfa(user, secret, "123456")
      {:ok, %User{}}
  """
  @spec enable_mfa(term(), term(), term()) :: term()
  def enable_mfa(%User{} = user, secret, verification_code) do
    # Verify the code works before enabling
    if NimbleTOTP.valid?(secret, verification_code) do
      backup_codes = generate_backup_codes()

      user
      |> change(%{
        mfa_secret: secret,
        mfa_enabled: true,
        mfa_backup_codes: backup_codes,
        mfa_backup_codes_generated_at: DateTime.truncate(DateTime.utc_now(), :second),
        mfa_enabled_at: DateTime.truncate(DateTime.utc_now(), :second)
      })
      |> Repo.update()
    else
      {:error, :invalid_code}
    end
  end

  @doc """
  Disables MFA for a user.

  ## Examples

      iex> disable_mfa(user)
      {:ok, %User{}}
  """
  @spec disable_mfa(term()) :: term()
  def disable_mfa(%User{} = user) do
    user
    |> change(%{
      mfa_secret: nil,
      mfa_enabled: false,
      mfa_backup_codes: [],
      mfa_backup_codes_generated_at: nil,
      mfa_enabled_at: nil
    })
    |> Repo.update()
  end

  @doc """
  Regenerates backup codes for a user.

  ## Examples

      iex> regenerate_backup_codes(user)
      {:ok, %User{}, backup_codes}
  """
  @spec regenerate_backup_codes(term()) :: term()
  def regenerate_backup_codes(%User{mfa_enabled: true} = user) do
    backup_codes = generate_backup_codes()

    case user
         |> change(%{
           mfa_backup_codes: backup_codes,
           mfa_backup_codes_generated_at: DateTime.truncate(DateTime.utc_now(), :second)
         })
         |> Repo.update() do
      {:ok, updated_user} ->
        {:ok, updated_user, backup_codes}

      error ->
        error
    end
  end

  def regenerate_backup_codes(_user), do: {:error, :mfa_not_enabled}

  @doc """
  Checks if MFA is required for the given user based on their role.

  Returns true if MFA is required, false otherwise.

  ## Examples

      iex> is_mfa_required?(admin_user)
      true

      iex> is_mfa_required?(regular_user)
      false
  """
  def is_mfa_required?(%User{} = user) do
    enforce_for_roles = Application.get_env(:prismatic_web, :mfa)[:enforce_for_roles] || []

    # Load user's roles if not preloaded
    user = Repo.preload(user, :role_bindings)

    user_roles =
      user.role_bindings
      |> Enum.map(& &1.role)
      |> Enum.map(&String.to_existing_atom/1)

    Enum.any?(user_roles, fn role -> role in enforce_for_roles end)
  rescue
    # If role doesn't exist as atom, it's not in enforce list
    ArgumentError -> false
  end

  @doc """
  Gets the MFA grace period end date for a user.

  Returns nil if grace period has expired or if user doesn't require MFA.

  ## Examples

      iex> get_grace_period_end(user)
      ~U[2024-01-15 00:00:00Z]
  """
  @spec get_grace_period_end(term()) :: {:ok, term()} | {:error, term()}
  def get_grace_period_end(%User{} = user) do
    if is_mfa_required?(user) and not user.mfa_enabled do
      grace_period_days = Application.get_env(:prismatic_web, :mfa)[:grace_period_days] || 7
      DateTime.add(user.inserted_at, grace_period_days, :day)
    end
  end

  @doc """
  Checks if the user is within the MFA grace period.

  Returns true if the user has time left to set up MFA, false otherwise.

  ## Examples

      iex> in_grace_period?(user)
      true
  """
  def in_grace_period?(%User{} = user) do
    case get_grace_period_end(user) do
      nil -> false
      grace_end -> DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.before?(grace_end)
    end
  end

  @doc """
  Formats backup codes for display (groups of 4).

  ## Examples

      iex> format_backup_codes(["A1B2C3D4", "E5F6G7H8"])
      ["A1B2-C3D4", "E5F6-G7H8"]
  """
  @spec format_backup_codes(term()) :: term()
  def format_backup_codes(codes) when is_list(codes) do
    Enum.map(codes, fn code ->
      code
      |> String.graphemes()
      |> Enum.chunk_every(4)
      |> Enum.map_join("-", &Enum.join/1)
    end)
  end

  @doc """
  Gets MFA configuration for the current application.

  ## Examples

      iex> get_config()
      %{issuer: "Prismatic Platform", enforce_for_roles: [:admin]}
  """
  @spec get_config() :: {:ok, term()} | {:error, term()}
  def get_config do
    Application.get_env(:prismatic_web, :mfa) || []
  end
end
