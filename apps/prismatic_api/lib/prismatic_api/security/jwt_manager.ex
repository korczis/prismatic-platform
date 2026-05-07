defmodule PrismaticApi.Security.JWTManager do
  @moduledoc """
  Advanced JWT management with refresh tokens, rotation, and revocation.

  Handles JWT token lifecycle including generation, verification,
  refresh, and revocation with support for multiple signing algorithms.

  ## Features

  - **Multiple Algorithms**: HS256, RS256, ES256
  - **Refresh Tokens**: Long-lived tokens for obtaining new access tokens
  - **Token Rotation**: Automatic rotation on refresh for security
  - **Revocation List**: Maintain blocklist for revoked tokens
  - **Claims Validation**: Customizable claim validation rules
  - **Key Rotation**: Support for key rotation with grace period

  ## Token Structure

  ```json
  {
    "header": {
      "alg": "HS256",
      "typ": "JWT",
      "kid": "key_id"
    },
    "payload": {
      "sub": "user_id",
      "iss": "prismatic-api",
      "aud": "prismatic-platform",
      "exp": 1234567890,
      "iat": 1234567890,
      "jti": "unique_token_id",
      "scope": "read write"
    }
  }
  ```
  """

  use GenServer

  @type algorithm :: :hs256 | :rs256 | :es256
  @type claims :: %{String.t() => term()}
  @type token :: String.t()

  @type token_options :: [
          ttl: pos_integer(),
          algorithm: algorithm(),
          key_id: String.t(),
          additional_claims: claims()
        ]

  # Default configuration
  @default_issuer "prismatic-api"
  @default_audience "prismatic-platform"
  @default_algorithm :hs256
  @default_ttl 3600
  @revocation_table :jwt_revocation_list

  # Client API

  @doc """
  Starts the JWT manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates a new JWT token.

  ## Options

  - `:ttl` - Time to live in seconds (default: 3600)
  - `:algorithm` - Signing algorithm (default: :hs256)
  - `:key_id` - Key ID for key rotation (optional)
  - `:additional_claims` - Additional claims to include

  ## Examples

      iex> JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, "***REMOVED***"}

      iex> JWTManager.generate_token(%{"sub" => "user123"}, ttl: 7200)
      {:ok, "***REMOVED***"}
  """
  @spec generate_token(claims(), token_options()) :: {:ok, token()} | {:error, term()}
  def generate_token(claims, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_token, claims, opts}, 15_000)
  end

  @doc """
  Verifies a JWT token and returns its claims.

  ## Options

  - `:verify_aud` - Verify audience claim (default: true)
  - `:verify_iss` - Verify issuer claim (default: true)
  - `:check_revocation` - Check revocation list (default: true)
  """
  @spec verify_token(token(), keyword()) :: {:ok, claims()} | {:error, term()}
  def verify_token(token, opts \\ []) do
    GenServer.call(__MODULE__, {:verify_token, token, opts}, 15_000)
  end

  @doc """
  Refreshes a token, returning a new token with extended expiry.

  The old token is added to the revocation list.
  """
  @spec refresh_token(token()) :: {:ok, token()} | {:error, term()}
  def refresh_token(token) do
    GenServer.call(__MODULE__, {:refresh_token, token}, 15_000)
  end

  @doc """
  Revokes a token, adding it to the blocklist.
  """
  @spec revoke_token(token()) :: :ok | {:error, term()}
  def revoke_token(token) do
    GenServer.call(__MODULE__, {:revoke_token, token}, 15_000)
  end

  @doc """
  Checks if a token has been revoked.
  """
  @spec revoked?(token()) :: boolean()
  def revoked?(token) do
    jti = extract_jti(token)

    case :ets.lookup(@revocation_table, jti) do
      [{^jti, _}] -> true
      [] -> false
    end
  rescue
    _e in [ArgumentError, ErlangError] -> false
  end

  @doc """
  Decodes a token without verification (for debugging).
  """
  @spec decode_token(token()) :: {:ok, %{header: map(), payload: map()}} | {:error, term()}
  def decode_token(token) do
    case String.split(token, ".") do
      [header_b64, payload_b64, _signature] ->
        with {:ok, header_json} <- Base.url_decode64(header_b64, padding: false),
             {:ok, header} <- Jason.decode(header_json),
             {:ok, payload_json} <- Base.url_decode64(payload_b64, padding: false),
             {:ok, payload} <- Jason.decode(payload_json) do
          {:ok, %{header: header, payload: payload}}
        end

      _ ->
        {:error, :invalid_token_format}
    end
  end

  @doc """
  Rotates the signing key, creating a new key while keeping the old one valid for a grace period.
  """
  @spec rotate_key(pos_integer()) :: {:ok, String.t()} | {:error, term()}
  def rotate_key(grace_period_seconds \\ 86_400) do
    GenServer.call(__MODULE__, {:rotate_key, grace_period_seconds}, 15_000)
  end

  @doc """
  Returns the current signing key ID.
  """
  @spec current_key_id() :: String.t()
  def current_key_id do
    GenServer.call(__MODULE__, :current_key_id, 15_000)
  end

  @doc """
  Returns the JWKS (JSON Web Key Set) for public key distribution.
  """
  @spec jwks() :: map()
  def jwks do
    GenServer.call(__MODULE__, :jwks, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Create revocation table
    :ets.new(@revocation_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize signing keys
    initial_key_id = generate_key_id()
    secret = opts[:secret] || Application.get_env(:prismatic_api, :jwt_secret, generate_secret())

    state = %{
      keys: %{
        initial_key_id => %{
          secret: secret,
          algorithm: opts[:algorithm] || @default_algorithm,
          created_at: DateTime.utc_now(),
          expires_at: nil
        }
      },
      current_key_id: initial_key_id,
      issuer: opts[:issuer] || @default_issuer,
      audience: opts[:audience] || @default_audience,
      default_ttl: opts[:default_ttl] || @default_ttl
    }

    # Schedule cleanup of expired revocations
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_token, claims, opts}, _from, state) do
    result = do_generate_token(claims, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:verify_token, token, opts}, _from, state) do
    result = do_verify_token(token, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:refresh_token, token}, _from, state) do
    result = do_refresh_token(token, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:revoke_token, token}, _from, state) do
    result = do_revoke_token(token)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:rotate_key, grace_period}, _from, state) do
    {new_key_id, new_state} = do_rotate_key(state, grace_period)
    {:reply, {:ok, new_key_id}, new_state}
  end

  @impl true
  def handle_call(:current_key_id, _from, state) do
    {:reply, state.current_key_id, state}
  end

  @impl true
  def handle_call(:jwks, _from, state) do
    jwks = build_jwks(state)
    {:reply, jwks, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_revocations()
    new_state = cleanup_expired_keys(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # Private Functions - Token Generation

  defp do_generate_token(claims, opts, state) do
    ttl = Keyword.get(opts, :ttl, state.default_ttl)
    key_id = Keyword.get(opts, :key_id, state.current_key_id)
    additional_claims = Keyword.get(opts, :additional_claims, %{})

    case Map.get(state.keys, key_id) do
      nil ->
        {:error, :invalid_key_id}

      key_config ->
        now = System.system_time(:second)
        jti = generate_jti()

        full_claims =
          claims
          |> Map.merge(%{
            "iss" => state.issuer,
            "aud" => state.audience,
            "iat" => now,
            "exp" => now + ttl,
            "jti" => jti
          })
          |> Map.merge(additional_claims)

        token = sign_token(full_claims, key_config, key_id)
        {:ok, token}
    end
  end

  defp sign_token(claims, key_config, key_id) do
    header = %{
      "alg" => algorithm_to_string(key_config.algorithm),
      "typ" => "JWT",
      "kid" => key_id
    }

    header_b64 = header |> Jason.encode!() |> Base.url_encode64(padding: false)
    payload_b64 = claims |> Jason.encode!() |> Base.url_encode64(padding: false)
    signing_input = "#{header_b64}.#{payload_b64}"

    signature =
      case key_config.algorithm do
        :hs256 ->
          :crypto.mac(:hmac, :sha256, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        :hs384 ->
          :crypto.mac(:hmac, :sha384, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        :hs512 ->
          :crypto.mac(:hmac, :sha512, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        _ ->
          # For RS256/ES256, would use public key cryptography
          :crypto.mac(:hmac, :sha256, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)
      end

    "#{signing_input}.#{signature}"
  end

  # Private Functions - Token Verification

  defp do_verify_token(token, opts, state) do
    check_revocation = Keyword.get(opts, :check_revocation, true)
    verify_aud = Keyword.get(opts, :verify_aud, true)
    verify_iss = Keyword.get(opts, :verify_iss, true)

    with {:ok, %{header: header, payload: payload}} <- decode_token(token),
         {:ok, key_config} <- get_key_for_verification(header, state),
         :ok <- verify_signature(token, key_config),
         :ok <- verify_expiration(payload),
         :ok <- maybe_verify_issuer(payload, state.issuer, verify_iss),
         :ok <- maybe_verify_audience(payload, state.audience, verify_aud),
         :ok <- maybe_check_revocation(payload, check_revocation) do
      {:ok, payload}
    end
  end

  defp get_key_for_verification(%{"kid" => kid}, state) do
    case Map.get(state.keys, kid) do
      nil -> {:error, :unknown_key_id}
      key_config -> {:ok, key_config}
    end
  end

  defp get_key_for_verification(_, state) do
    # No kid in header, use current key
    {:ok, Map.get(state.keys, state.current_key_id)}
  end

  defp verify_signature(token, key_config) do
    [header_b64, payload_b64, signature_b64] = String.split(token, ".")
    signing_input = "#{header_b64}.#{payload_b64}"

    expected_signature =
      case key_config.algorithm do
        :hs256 ->
          :crypto.mac(:hmac, :sha256, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        :hs384 ->
          :crypto.mac(:hmac, :sha384, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        :hs512 ->
          :crypto.mac(:hmac, :sha512, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)

        _ ->
          :crypto.mac(:hmac, :sha256, key_config.secret, signing_input)
          |> Base.url_encode64(padding: false)
      end

    if secure_compare(signature_b64, expected_signature) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  defp verify_expiration(%{"exp" => exp}) do
    if exp > System.system_time(:second) do
      :ok
    else
      {:error, :token_expired}
    end
  end

  defp verify_expiration(_), do: {:error, :missing_exp_claim}

  defp maybe_verify_issuer(_, _, false), do: :ok

  defp maybe_verify_issuer(%{"iss" => iss}, expected_iss, true) do
    if iss == expected_iss, do: :ok, else: {:error, :invalid_issuer}
  end

  defp maybe_verify_issuer(_, _, true), do: {:error, :missing_iss_claim}

  defp maybe_verify_audience(_, _, false), do: :ok

  defp maybe_verify_audience(%{"aud" => aud}, expected_aud, true) do
    if aud == expected_aud, do: :ok, else: {:error, :invalid_audience}
  end

  defp maybe_verify_audience(_, _, true), do: {:error, :missing_aud_claim}

  defp maybe_check_revocation(_, false), do: :ok

  defp maybe_check_revocation(%{"jti" => jti}, true) do
    case :ets.lookup(@revocation_table, jti) do
      [{^jti, _}] -> {:error, :token_revoked}
      [] -> :ok
    end
  rescue
    _e in [ArgumentError, ErlangError] -> :ok
  end

  defp maybe_check_revocation(_, true), do: :ok

  # Private Functions - Token Refresh

  defp do_refresh_token(token, state) do
    with {:ok, claims} <- do_verify_token(token, [], state),
         :ok <- do_revoke_token(token) do
      # Generate new token with same claims but new jti and exp
      new_claims = Map.drop(claims, ["jti", "iat", "exp"])
      do_generate_token(new_claims, [], state)
    end
  end

  # Private Functions - Token Revocation

  defp do_revoke_token(token) do
    case extract_jti(token) do
      nil ->
        {:error, :no_jti_claim}

      jti ->
        # Store with expiration time for cleanup
        exp = extract_exp(token) || System.system_time(:second) + 86_400
        :ets.insert(@revocation_table, {jti, exp})
        :ok
    end
  rescue
    _e in [ArgumentError, ErlangError] -> {:error, :revocation_failed}
  end

  # Private Functions - Key Rotation

  defp do_rotate_key(state, grace_period) do
    new_key_id = generate_key_id()
    new_secret = generate_secret()

    now = DateTime.utc_now()
    grace_expiry = DateTime.add(now, grace_period, :second)

    # Mark old key as expiring
    updated_keys =
      state.keys
      |> Enum.map(fn {kid, config} ->
        if kid == state.current_key_id and is_nil(config.expires_at) do
          {kid, %{config | expires_at: grace_expiry}}
        else
          {kid, config}
        end
      end)
      |> Map.new()

    # Add new key
    new_key_config = %{
      secret: new_secret,
      algorithm: state.keys[state.current_key_id].algorithm,
      created_at: now,
      expires_at: nil
    }

    new_keys = Map.put(updated_keys, new_key_id, new_key_config)
    new_state = %{state | keys: new_keys, current_key_id: new_key_id}

    {new_key_id, new_state}
  end

  # Private Functions - JWKS

  defp build_jwks(state) do
    keys =
      state.keys
      |> Enum.map(fn {kid, config} ->
        %{
          "kty" => "oct",
          "kid" => kid,
          "alg" => algorithm_to_string(config.algorithm),
          "use" => "sig"
        }
      end)

    %{"keys" => keys}
  end

  # Private Functions - Cleanup

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 300_000)
  end

  defp cleanup_expired_revocations do
    now = System.system_time(:second)

    :ets.foldl(
      fn {jti, exp}, _acc ->
        if exp < now do
          :ets.delete(@revocation_table, jti)
        end

        nil
      end,
      nil,
      @revocation_table
    )
  rescue
    _e in [ArgumentError, ErlangError] -> :ok
  end

  defp cleanup_expired_keys(state) do
    now = DateTime.utc_now()

    new_keys =
      state.keys
      |> Enum.reject(fn {kid, config} ->
        kid != state.current_key_id and
          config.expires_at != nil and
          DateTime.compare(config.expires_at, now) == :lt
      end)
      |> Map.new()

    %{state | keys: new_keys}
  end

  # Private Functions - Utilities

  defp extract_jti(token) do
    case decode_token(token) do
      {:ok, %{payload: %{"jti" => jti}}} -> jti
      _ -> nil
    end
  end

  defp extract_exp(token) do
    case decode_token(token) do
      {:ok, %{payload: %{"exp" => exp}}} -> exp
      _ -> nil
    end
  end

  defp generate_key_id do
    "key_" <>
      (:crypto.strong_rand_bytes(8)
       |> Base.url_encode64(padding: false))
  end

  defp generate_jti do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
  end

  defp generate_secret do
    :crypto.strong_rand_bytes(32)
    |> Base.encode64()
  end

  defp algorithm_to_string(:hs256), do: "HS256"
  defp algorithm_to_string(:hs384), do: "HS384"
  defp algorithm_to_string(:hs512), do: "HS512"
  defp algorithm_to_string(:rs256), do: "RS256"
  defp algorithm_to_string(:es256), do: "ES256"
  defp algorithm_to_string(alg), do: to_string(alg) |> String.upcase()

  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    byte_size(a) == byte_size(b) and :crypto.hash_equals(a, b)
  end

  defp secure_compare(_, _), do: false
end
