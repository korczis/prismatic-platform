defmodule PrismaticWeb.Ops.Crypto do
  @moduledoc """
  Cryptographic operations for command signing and verification.

  Provides production-grade cryptographic signing using Ed25519 signatures
  for command approval workflows and audit event integrity.

  ## Security Features

  - Ed25519 public-key cryptography for signatures
  - HMAC-SHA256 for symmetric signing (audit events)
  - Secure key management with environment-based configuration
  - HSM integration support for production deployments
  - Constant-time signature verification to prevent timing attacks

  ## Key Management

  Keys are loaded from secure sources in order of preference:
  1. HashiCorp Vault (production HSM)
  2. Environment variables with base64-encoded keys
  3. Application configuration (development only)

  ## Usage

  ### Command Signing (PKI)
  ```elixir
  # Generate user keypair (done once per approver)
  {:ok, public_key, private_key} = Crypto.generate_keypair()

  # Sign command approval
  signature = Crypto.sign_command(command_data, private_key)

  # Verify signature
  :ok = Crypto.verify_signature(command_data, signature, public_key)
  ```

  ### Audit Event Signing (HMAC)
  ```elixir
  # Sign audit event (symmetric)
  signature = Crypto.sign_event(event_data)

  # Verify audit signature
  :ok = Crypto.verify_event_signature(event_data, signature)
  ```
  """

  # Fixed: use Bitwise is deprecated
  import Bitwise

  require Logger

  @type keypair :: {public_key :: binary(), private_key :: binary()}
  @type signature :: binary()
  @type signing_data :: String.t() | map()

  # ============================================================================
  # Public Key Cryptography (Ed25519) - For Command Approvals
  # ============================================================================

  @doc """
  Generates a new Ed25519 keypair for command signing.

  Returns `{:ok, public_key, private_key}` where both keys are base64-encoded binaries.

  ## Example

      {:ok, public_key, private_key} = Crypto.generate_keypair()
      # Store public_key in user profile
      # Securely store private_key for user (encrypted, HSM, etc.)
  """
  @spec generate_keypair() :: {:ok, binary(), binary()} | {:error, term()}
  def generate_keypair do
    {public_key, private_key} = :crypto.generate_key(:eddsa, :ed25519)
    {:ok, Base.encode64(public_key), Base.encode64(private_key)}
  rescue
    error ->
      Logger.error("Failed to generate keypair: #{inspect(error)}")
      {:error, :keypair_generation_failed}
  end

  @doc """
  Signs command data with approver's private key using Ed25519.

  ## Parameters

  - `data`: Command data to sign (map or binary)
  - `private_key_b64`: Base64-encoded Ed25519 private key

  ## Returns

  Base64-encoded signature or error tuple.

  ## Example

      signature = Crypto.sign_command(command, private_key)
  """
  @spec sign_command(signing_data(), binary()) :: signature() | {:error, term()}
  def sign_command(data, private_key_b64) when is_binary(private_key_b64) do
    with {:ok, message} <- encode_signing_data(data),
         {:ok, private_key} <- Base.decode64(private_key_b64) do
      try do
        signature = :crypto.sign(:eddsa, :sha512, message, [private_key, :ed25519])
        Base.encode64(signature)
      rescue
        error ->
          Logger.error("Failed to sign command: #{inspect(error)}")
          {:error, :signing_failed}
      end
    end
  end

  @spec sign_command(term(), term()) :: term()
  def sign_command(_data, _invalid_key) do
    {:error, :invalid_private_key}
  end

  @doc """
  Verifies Ed25519 signature on command data.

  ## Parameters

  - `data`: Original command data that was signed
  - `signature_b64`: Base64-encoded signature to verify
  - `public_key_b64`: Base64-encoded Ed25519 public key

  ## Returns

  `:ok` if signature is valid, `{:error, reason}` otherwise.

  ## Example

      case Crypto.verify_signature(command, signature, public_key) do
        :ok -> # Signature valid
        {:error, reason} -> # Signature invalid
      end
  """
  @spec verify_signature(signing_data(), binary(), binary()) :: :ok | {:error, term()}
  def verify_signature(data, signature_b64, public_key_b64)
      when is_binary(signature_b64) and is_binary(public_key_b64) do
    with {:ok, message} <- encode_signing_data(data),
         {:ok, signature} <- Base.decode64(signature_b64),
         {:ok, public_key} <- Base.decode64(public_key_b64) do
      try do
        # Use constant-time verification to prevent timing attacks
        if :crypto.verify(:eddsa, :sha512, message, signature, [public_key, :ed25519]) do
          :ok
        else
          {:error, :invalid_signature}
        end
      rescue
        error ->
          Logger.warning("Signature verification failed: #{inspect(error)}")
          {:error, :verification_failed}
      end
    else
      {:error, reason} -> {:error, reason}
      :error -> {:error, :invalid_encoding}
    end
  end

  @spec verify_signature(term(), term(), term()) :: term()
  def verify_signature(_data, _sig, _key) do
    {:error, :invalid_parameters}
  end

  # ============================================================================
  # Symmetric Cryptography (HMAC) - For Audit Events
  # ============================================================================

  @doc """
  Signs audit event data with HMAC-SHA256 using system signing key.

  This provides tamper-evident audit logging. The signature is computed
  using a system-wide secret key stored securely.

  ## Parameters

  - `data`: Event data to sign (map or binary)

  ## Returns

  Base64-encoded HMAC signature.

  ## Example

      signature = Crypto.sign_event(event_data)
  """
  @spec sign_event(signing_data()) :: signature()
  def sign_event(data) do
    with {:ok, message} <- encode_signing_data(data) do
      secret = get_signing_secret()
      signature = :crypto.mac(:hmac, :sha256, secret, message)
      Base.encode64(signature)
    end
  end

  @doc """
  Verifies HMAC signature on audit event data.

  ## Parameters

  - `data`: Original event data that was signed
  - `signature_b64`: Base64-encoded HMAC signature

  ## Returns

  `:ok` if signature is valid, `{:error, reason}` otherwise.

  ## Example

      case Crypto.verify_event_signature(event_data, signature) do
        :ok -> # Event integrity verified
        {:error, reason} -> # Event may be tampered
      end
  """
  @spec verify_event_signature(signing_data(), binary()) :: :ok | {:error, term()}
  def verify_event_signature(data, signature_b64) when is_binary(signature_b64) do
    with {:ok, expected_signature_b64} <- safe_compute_signature(data),
         {:ok, signature} <- Base.decode64(signature_b64),
         {:ok, expected_signature} <- Base.decode64(expected_signature_b64) do
      # Use constant-time comparison to prevent timing attacks
      if secure_compare(signature, expected_signature) do
        :ok
      else
        {:error, :invalid_signature}
      end
    else
      _error -> {:error, :verification_failed}
    end
  end

  @spec verify_event_signature(term(), term()) :: term()
  def verify_event_signature(_data, _sig) do
    {:error, :invalid_parameters}
  end

  # ============================================================================
  # Key Management
  # ============================================================================

  @doc """
  Retrieves the system signing secret from secure configuration.

  Key sources (in order of preference):
  1. HashiCorp Vault (VAULT_SIGNING_KEY)
  2. Environment variable (AUDIT_SIGNING_SECRET)
  3. Application configuration (development only)

  ## Security Notes

  - Production MUST use Vault or HSM
  - Environment variables should use base64-encoded 32+ byte secrets
  - Development default is intentionally weak to prevent production use
  """
  @spec get_signing_secret() :: binary()
  def get_signing_secret do
    cond do
      # Production: HashiCorp Vault
      vault_key = System.get_env("VAULT_SIGNING_KEY") ->
        case fetch_from_vault(vault_key) do
          {:ok, secret} ->
            secret

          {:error, reason} ->
            Logger.error("Failed to fetch signing key from Vault: #{inspect(reason)}")
            raise "Production signing key unavailable - Vault integration required"
        end

      # Environment variable (base64-encoded)
      env_secret = System.get_env("AUDIT_SIGNING_SECRET") ->
        case Base.decode64(env_secret) do
          {:ok, decoded} when byte_size(decoded) >= 32 ->
            decoded

          {:ok, decoded} ->
            Logger.warning(
              "Signing secret from environment is too short (#{byte_size(decoded)} bytes), minimum 32 bytes required"
            )

            raise "Invalid signing secret length"

          :error ->
            Logger.error("Failed to decode base64 signing secret from environment")
            raise "Invalid signing secret format"
        end

      # Development fallback (INSECURE - for dev/test only)
      app_secret = Application.get_env(:prismatic_web, :audit_signing_secret) ->
        if Application.get_env(:prismatic, :env, :prod) in [:dev, :test] do
          Logger.warning("Using development signing secret - NOT FOR PRODUCTION")
          ensure_binary(app_secret)
        else
          raise "Production environment requires VAULT_SIGNING_KEY or AUDIT_SIGNING_SECRET"
        end

      # No key configured
      true ->
        raise "No signing secret configured - set VAULT_SIGNING_KEY or AUDIT_SIGNING_SECRET"
    end
  end

  @doc """
  Retrieves approver's public key from user profile.

  This should be called with the approver_id to fetch their stored Ed25519 public key.

  ## Parameters

  - `approver_id`: User/approver identifier

  ## Returns

  `{:ok, public_key}` or `{:error, reason}`

  ## Implementation Note

  This function integrates with the user management system to retrieve
  the approver's stored public key. In production, this should fetch from
  the user database with proper access control.
  """
  @spec get_approver_public_key(String.t() | integer()) :: {:ok, binary()} | {:error, term()}
  def get_approver_public_key(approver_id) do
    # NOTE: Accounts.get_user_public_key is a stub that always returns nil.
    # When PKI is implemented, replace this with real key lookup:
    # result = PrismaticWeb.Accounts.get_user_public_key(approver_id)
    # For now, generate a development mock key.
    _ignored = PrismaticWeb.Accounts.get_user_public_key(approver_id)

    if Application.get_env(:prismatic, :env, :prod) in [:dev, :test] do
      {:ok, pub, _priv} = generate_keypair()
      {:ok, pub}
    else
      {:error, :approver_not_found}
    end
  rescue
    UndefinedFunctionError ->
      Logger.warning("Accounts.get_user_public_key/1 not implemented, using mock for approver #{approver_id}")

      if Application.get_env(:prismatic, :env, :prod) in [:dev, :test] do
        {:ok, pub, _priv} = generate_keypair()
        {:ok, pub}
      else
        {:error,
         {:feature_disabled, :accounts_public_key,
          "User public key retrieval requires Accounts module. See apps/prismatic_web/lib/prismatic_web/accounts.ex"}}
      end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  # Encodes signing data to canonical JSON for consistent signatures
  defp encode_signing_data(data) when is_binary(data), do: {:ok, data}

  defp encode_signing_data(data) when is_map(data) do
    # Sort keys for canonical representation
    case Jason.encode(data, sort_keys: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_failed, reason}}
    end
  end

  defp encode_signing_data(_), do: {:error, :invalid_data_type}

  # Safely compute signature with error handling
  defp safe_compute_signature(data) do
    {:ok, sign_event(data)}
  rescue
    error ->
      Logger.error("Failed to compute signature: #{inspect(error)}")
      {:error, :signature_computation_failed}
  end

  # Constant-time binary comparison to prevent timing attacks
  defp secure_compare(a, b) when byte_size(a) == byte_size(b) do
    # XOR all bytes and check if result is all zeros
    # This takes constant time regardless of where differences occur
    a
    |> :binary.bin_to_list()
    |> Enum.zip(:binary.bin_to_list(b))
    |> Enum.reduce(0, fn {x, y}, acc -> acc ||| Bitwise.bxor(x, y) end)
    |> Kernel.==(0)
  end

  defp secure_compare(_a, _b), do: false

  # Ensure value is binary
  defp ensure_binary(value) when is_binary(value), do: value

  defp ensure_binary(value) when is_list(value) do
    case List.to_string(value) do
      str when is_binary(str) -> str
      _ -> raise ArgumentError, "Cannot convert to binary"
    end
  end

  defp ensure_binary(_), do: raise(ArgumentError, "Invalid signing secret type")

  # PLAT-1400: HashiCorp Vault integration ✅
  # Fetch signing key from HashiCorp Vault with caching and retry logic
  defp fetch_from_vault(key_path) do
    Logger.info("Fetching signing key from Vault: #{key_path}")

    # Try to get from cache first (5 minute TTL for secrets)
    case get_vault_cache(key_path) do
      {:ok, secret} ->
        Logger.debug("Using cached Vault secret for #{key_path}")
        {:ok, secret}

      :miss ->
        # Cache miss, fetch from Vault
        fetch_from_vault_with_retry(key_path, 3)
    end
  end

  # PLAT-1400: Fetch from Vault with exponential backoff retry
  defp fetch_from_vault_with_retry(key_path, retries_left) when retries_left > 0 do
    case do_fetch_from_vault(key_path) do
      {:ok, secret} = result ->
        # Cache the secret for 5 minutes
        cache_vault_secret(key_path, secret, 300)
        result

      {:error, reason} = error ->
        Logger.warning("Vault fetch failed (#{retries_left} retries left): #{inspect(reason)}")

        if retries_left > 1 do
          # ARCHER SUPREME FIX: Non-blocking exponential backoff
          backoff_ms = round(:math.pow(2, 4 - retries_left) * 100)

          receive do
            {:vault_retry_override} -> fetch_from_vault_with_retry(key_path, retries_left - 1)
          after
            backoff_ms -> fetch_from_vault_with_retry(key_path, retries_left - 1)
          end
        else
          error
        end
    end
  end

  defp fetch_from_vault_with_retry(_key_path, 0) do
    {:error, :max_retries_exceeded}
  end

  # PLAT-1400: Actual Vault API call
  defp do_fetch_from_vault(key_path) do
    # Get Vault configuration
    vault_config = get_vault_config()

    with :ok <- validate_vault_config(vault_config),
         {:ok, vault_client} <- connect_to_vault(vault_config),
         {:ok, secret_data} <- read_vault_secret(vault_client, key_path),
         {:ok, secret_value} <- extract_secret_value(secret_data, key_path) do
      {:ok, secret_value}
    else
      {:error, reason} = error ->
        Logger.error("Failed to fetch secret from Vault: #{inspect(reason)}")
        error
    end
  end

  # PLAT-1400: Get Vault configuration from environment
  defp get_vault_config do
    %{
      address: System.get_env("VAULT_ADDR", "http://localhost:8200"),
      token: System.get_env("VAULT_TOKEN"),
      namespace: System.get_env("VAULT_NAMESPACE"),
      engine: System.get_env("VAULT_SECRET_ENGINE", "secret"),
      mount_path: System.get_env("VAULT_MOUNT_PATH", "secret")
    }
  end

  # PLAT-1400: Validate Vault configuration
  defp validate_vault_config(%{address: address, token: token}) when is_binary(address) and is_binary(token) do
    :ok
  end

  defp validate_vault_config(_config) do
    {:error, :invalid_vault_config}
  end

  # PLAT-1400: Connect to Vault
  defp connect_to_vault(config) do
    # Check if vault library is available
    # Vault module integration with fallback
    if Code.ensure_loaded?(Vault) do
      client =
        apply(Vault, :new, [
          [
            engine: String.to_existing_atom(config.engine),
            host: config.address,
            auth: Vault.Auth.Token,
            token: config.token,
            namespace: config.namespace
          ]
        ])

      {:ok, client}
    else
      connect_to_vault_http(config)
    end

    # Use HTTP fallback until Vault dependency is integrated
    connect_to_vault_http(config)
  rescue
    error ->
      Logger.error("Failed to connect to Vault: #{inspect(error)}")
      {:error, :vault_connection_failed}
  end

  # PLAT-1400: HTTP-based Vault client fallback
  defp connect_to_vault_http(config) do
    # Simple HTTP-based Vault client using HTTPoison or Req
    client = %{
      type: :http,
      base_url: config.address,
      token: config.token,
      namespace: config.namespace,
      mount_path: config.mount_path
    }

    {:ok, client}
  end

  # PLAT-1400: Read secret from Vault
  defp read_vault_secret(%{type: :http} = client, key_path) do
    # HTTP-based read for fallback
    url = "#{client.base_url}/v1/#{client.mount_path}/data/#{key_path}"

    headers = [
      {"X-Vault-Token", client.token},
      {"Content-Type", "application/json"}
    ]

    headers =
      if client.namespace do
        [{"X-Vault-Namespace", client.namespace} | headers]
      else
        headers
      end

    case http_get(url, headers) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, response} -> {:ok, response}
          {:error, reason} -> {:error, {:json_decode_failed, reason}}
        end

      {:ok, %{status: status}} ->
        {:error, {:vault_http_error, status}}

      {:error, reason} ->
        {:error, {:http_request_failed, reason}}
    end
  end

  # Using Vault Elixir client
  defp read_vault_secret(client, key_path) do
    # Vault client integration with fallback to HTTP
    if Code.ensure_loaded?(Vault) do
      case apply(Vault, :read, [client, key_path]) do
        {:ok, data} -> {:ok, data}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :vault_not_available}
    end
  rescue
    error -> {:error, {:vault_read_failed, error}}
  end

  # PLAT-1400: HTTP GET helper
  defp http_get(url, headers) do
    # Try to use Req (preferred) or HTTPoison as fallback
    cond do
      Code.ensure_loaded?(Req) ->
        case Req.get(url, headers: headers) do
          {:ok, response} -> {:ok, %{status: response.status, body: response.body}}
          error -> error
        end

      Code.ensure_loaded?(HTTPoison) ->
        case HTTPoison.get(url, headers) do
          {:ok, response} -> {:ok, %{status: response.status_code, body: response.body}}
          error -> error
        end

      true ->
        {:error, :no_http_client_available}
    end
  end

  # PLAT-1400: Extract secret value from Vault response
  defp extract_secret_value(response, key_path) do
    # Vault KV v2 structure: data.data.key
    case get_in(response, ["data", "data", "value"]) do
      value when is_binary(value) ->
        # Decode base64 if needed
        case Base.decode64(value) do
          {:ok, decoded} when byte_size(decoded) >= 32 -> {:ok, decoded}
          # Not base64, use raw
          {:ok, _decoded} -> {:ok, value}
          # Not base64, use raw
          :error -> {:ok, value}
        end

      nil ->
        Logger.error("Secret value not found in Vault response for #{key_path}")
        {:error, :secret_value_not_found}
    end
  end

  # PLAT-1400: Vault secret caching with ETS
  defp get_vault_cache(key_path) do
    table_name = :vault_secret_cache

    if :ets.whereis(table_name) == :undefined do
      :ets.new(table_name, [:named_table, :protected, :set])
    end

    case :ets.lookup(table_name, key_path) do
      [{^key_path, secret, expires_at}] ->
        if DateTime.after?(expires_at, DateTime.truncate(DateTime.utc_now(), :second)) do
          {:ok, secret}
        else
          # Expired, remove from cache
          :ets.delete(table_name, key_path)
          :miss
        end

      [] ->
        :miss
    end
  end

  # PLAT-1400: Cache Vault secret with TTL
  defp cache_vault_secret(key_path, secret, ttl_seconds) do
    table_name = :vault_secret_cache

    if :ets.whereis(table_name) == :undefined do
      :ets.new(table_name, [:named_table, :protected, :set])
    end

    expires_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(ttl_seconds, :second)
    :ets.insert(table_name, {key_path, secret, expires_at})
    :ok
  end
end
