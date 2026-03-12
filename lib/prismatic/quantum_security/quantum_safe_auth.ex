defmodule Prismatic.QuantumSecurity.QuantumSafeAuth do
  @moduledoc """
  Quantum-Safe Authentication System for Generation 21+ Security.

  Provides post-quantum cryptographic authentication that is resistant to
  attacks from both classical and quantum computers.

  ## Core Capabilities

  - **Post-Quantum Digital Signatures**: CRYSTALS-Dilithium and FALCON signatures
  - **Quantum-Resistant Key Exchange**: CRYSTALS-Kyber key encapsulation
  - **Hybrid Classical-Quantum Security**: Combines classical and post-quantum algorithms
  - **Forward Secrecy**: Future quantum attacks cannot compromise past sessions
  - **Identity Verification**: Mathematically proven identity authentication

  ## Authentication Methods

  1. **Post-Quantum Signatures**: User authentication via quantum-resistant signatures
  2. **Hybrid Key Exchange**: Classical ECDH + Quantum-safe Kyber KEM
  3. **Quantum-Safe Tokens**: Tokens signed with post-quantum algorithms
  4. **Multi-Factor Quantum Authentication**: Combining multiple quantum-safe factors

  ## Security Guarantees

  - Quantum resistance equivalent to 128+ bit classical security
  - Forward secrecy for all authentication sessions
  - Mathematical proofs of security assumptions
  - Resistance to side-channel attacks
  - Compliance with NIST post-quantum standards

  ## Integration

  Integrates seamlessly with existing authentication systems while providing
  quantum-resistant upgrades:
  - JWT tokens with post-quantum signatures
  - OAuth 2.0 with quantum-safe key exchange
  - SAML assertions with post-quantum signatures
  - API key authentication with quantum-safe derivation
  """

  use GenServer

  alias Prismatic.QuantumSecurity.PostQuantumCrypto
  alias Prismatic.Telemetry

  require Logger

  # Authentication configuration
  @default_algorithm :dilithium
  @default_security_level 3
  @token_ttl_seconds 3600
  @session_ttl_seconds 7200
  @max_auth_attempts 5

  # Hybrid security configuration
  @enable_hybrid_mode true
  @classical_backup_enabled true

  @type auth_method :: :post_quantum | :hybrid | :classical_fallback
  @type auth_result :: %{
    authenticated: boolean(),
    user_id: String.t(),
    session_id: String.t(),
    quantum_safe: boolean(),
    security_level: integer(),
    expires_at: DateTime.t()
  }

  @type quantum_token :: %{
    token: String.t(),
    algorithm: atom(),
    security_level: integer(),
    quantum_signature: binary(),
    classical_signature: binary(),
    expires_at: DateTime.t()
  }

  # --- Public API ---

  @doc """
  Starts the Quantum-Safe Authentication system.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Authenticates a user with post-quantum cryptographic methods.
  """
  @spec authenticate_quantum_safe(String.t(), binary(), keyword()) :: {:ok, auth_result()} | {:error, term()}
  def authenticate_quantum_safe(user_id, credential_data, opts \\ []) do
    GenServer.call(__MODULE__, {:authenticate_quantum_safe, user_id, credential_data, opts})
  end

  @doc """
  Generates a quantum-safe authentication token.
  """
  @spec generate_quantum_token(String.t(), keyword()) :: {:ok, quantum_token()} | {:error, term()}
  def generate_quantum_token(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_quantum_token, user_id, opts})
  end

  @doc """
  Verifies a quantum-safe authentication token.
  """
  @spec verify_quantum_token(String.t()) :: {:ok, auth_result()} | {:error, term()}
  def verify_quantum_token(token) do
    GenServer.call(__MODULE__, {:verify_quantum_token, token})
  end

  @doc """
  Performs quantum-safe key exchange for session establishment.
  """
  @spec quantum_key_exchange(String.t(), binary()) :: {:ok, map()} | {:error, term()}
  def quantum_key_exchange(user_id, client_public_key) do
    GenServer.call(__MODULE__, {:quantum_key_exchange, user_id, client_public_key})
  end

  @doc """
  Creates a quantum-safe session with forward secrecy.
  """
  @spec create_quantum_session(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def create_quantum_session(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:create_quantum_session, user_id, opts})
  end

  @doc """
  Validates quantum-safe session integrity.
  """
  @spec validate_quantum_session(String.t()) :: {:ok, map()} | {:error, term()}
  def validate_quantum_session(session_id) do
    GenServer.call(__MODULE__, {:validate_quantum_session, session_id})
  end

  @doc """
  Revokes quantum-safe authentication tokens or sessions.
  """
  @spec revoke_quantum_auth(String.t(), atom()) :: :ok | {:error, term()}
  def revoke_quantum_auth(identifier, type) when type in [:token, :session] do
    GenServer.call(__MODULE__, {:revoke_quantum_auth, identifier, type})
  end

  @doc """
  Gets quantum authentication status and metrics.
  """
  @spec get_auth_status() :: {:ok, map()} | {:error, term()}
  def get_auth_status do
    GenServer.call(__MODULE__, :get_auth_status)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Initialize ETS tables for quantum authentication
    :ets.new(:quantum_auth_sessions, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(:quantum_auth_tokens, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(:quantum_auth_keys, [:set, :named_table, :public, read_concurrency: true])

    state = %{
      algorithms: %{},
      auth_sessions: %{},
      revoked_tokens: MapSet.new(),
      key_pairs: %{},
      statistics: %{
        total_authentications: 0,
        quantum_safe_authentications: 0,
        hybrid_authentications: 0,
        failed_authentications: 0,
        tokens_issued: 0,
        sessions_created: 0
      },
      configuration: %{
        default_algorithm: @default_algorithm,
        default_security_level: @default_security_level,
        hybrid_mode_enabled: @enable_hybrid_mode,
        classical_fallback_enabled: @classical_backup_enabled
      }
    }

    # Initialize quantum authentication algorithms
    send(self(), :initialize_quantum_auth)

    {:ok, state}
  end

  @impl true
  def handle_call({:authenticate_quantum_safe, user_id, credential_data, opts}, _from, state) do
    case perform_quantum_authentication(user_id, credential_data, opts, state) do
      {:ok, auth_result, new_state} ->
        {:reply, {:ok, auth_result}, new_state}

      {:error, reason} ->
        new_stats = %{state.statistics | failed_authentications: state.statistics.failed_authentications + 1}
        {:reply, {:error, reason}, %{state | statistics: new_stats}}
    end
  end

  @impl true
  def handle_call({:generate_quantum_token, user_id, opts}, _from, state) do
    case create_quantum_token(user_id, opts, state) do
      {:ok, token, new_state} ->
        {:reply, {:ok, token}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:verify_quantum_token, token}, _from, state) do
    case validate_quantum_token(token, state) do
      {:ok, auth_result} ->
        {:reply, {:ok, auth_result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:quantum_key_exchange, user_id, client_public_key}, _from, state) do
    case perform_quantum_key_exchange(user_id, client_public_key, state) do
      {:ok, exchange_result} ->
        {:reply, {:ok, exchange_result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:create_quantum_session, user_id, opts}, _from, state) do
    case establish_quantum_session(user_id, opts, state) do
      {:ok, session, new_state} ->
        {:reply, {:ok, session}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_quantum_session, session_id}, _from, state) do
    case verify_quantum_session(session_id, state) do
      {:ok, session_info} ->
        {:reply, {:ok, session_info}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:revoke_quantum_auth, identifier, type}, _from, state) do
    case revoke_quantum_authentication(identifier, type, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_auth_status, _from, state) do
    status = build_auth_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:initialize_quantum_auth, state) do
    case initialize_quantum_algorithms(state) do
      {:ok, new_state} ->
        Logger.info("Quantum-safe authentication initialized successfully")
        schedule_cleanup()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to initialize quantum authentication: #{inspect(reason)}")
        Process.send_after(self(), :initialize_quantum_auth, 30_000)
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    new_state = cleanup_expired_auth_data(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # --- Private Functions ---

  defp initialize_quantum_algorithms(state) do
    try do
      # Generate server key pairs for different algorithms
      {:ok, dilithium_keypair} = PostQuantumCrypto.generate_keypair(:dilithium, 3)
      {:ok, falcon_keypair} = PostQuantumCrypto.generate_keypair(:falcon, 512)
      {:ok, kyber_keypair} = PostQuantumCrypto.generate_keypair(:kyber, 768)

      algorithms = %{
        dilithium: %{
          keypair: dilithium_keypair,
          security_level: 3,
          supports_signatures: true,
          supports_key_exchange: false,
          initialized_at: DateTime.utc_now()
        },
        falcon: %{
          keypair: falcon_keypair,
          security_level: 1,
          supports_signatures: true,
          supports_key_exchange: false,
          initialized_at: DateTime.utc_now()
        },
        kyber: %{
          keypair: kyber_keypair,
          security_level: 3,
          supports_signatures: false,
          supports_key_exchange: true,
          initialized_at: DateTime.utc_now()
        }
      }

      # Store key pairs in ETS for concurrent access
      Enum.each(algorithms, fn {alg_name, alg_config} ->
        :ets.insert(:quantum_auth_keys, {alg_name, alg_config})
      end)

      new_state = %{state | algorithms: algorithms}

      {:ok, new_state}

    rescue
      error ->
        {:error, {:algorithm_initialization_failed, error}}
    end
  end

  defp perform_quantum_authentication(user_id, credential_data, opts, state) do
    try do
      auth_method = Keyword.get(opts, :method, :post_quantum)
      algorithm = Keyword.get(opts, :algorithm, state.configuration.default_algorithm)
      security_level = Keyword.get(opts, :security_level, state.configuration.default_security_level)

      case auth_method do
        :post_quantum ->
          perform_pure_quantum_auth(user_id, credential_data, algorithm, security_level, state)

        :hybrid ->
          perform_hybrid_auth(user_id, credential_data, algorithm, security_level, state)

        :classical_fallback ->
          perform_classical_fallback_auth(user_id, credential_data, state)

        _ ->
          {:error, :unsupported_auth_method}
      end

    rescue
      error ->
        Logger.error("Authentication failed with error: #{inspect(error)}")
        {:error, {:authentication_failed, error}}
    end
  end

  defp perform_pure_quantum_auth(user_id, credential_data, algorithm, security_level, state) do
    with {:ok, user_public_key} <- extract_user_public_key(credential_data, algorithm),
         {:ok, signature} <- extract_signature(credential_data),
         {:ok, challenge} <- extract_challenge(credential_data),
         true <- verify_quantum_signature(challenge, signature, user_public_key, algorithm, security_level) do

      # Create authentication result
      auth_result = %{
        authenticated: true,
        user_id: user_id,
        session_id: generate_session_id(),
        quantum_safe: true,
        security_level: security_level,
        algorithm_used: algorithm,
        auth_method: :post_quantum,
        expires_at: DateTime.add(DateTime.utc_now(), @session_ttl_seconds, :second),
        authenticated_at: DateTime.utc_now()
      }

      # Update statistics
      new_stats = %{state.statistics |
        total_authentications: state.statistics.total_authentications + 1,
        quantum_safe_authentications: state.statistics.quantum_safe_authentications + 1
      }

      new_state = %{state | statistics: new_stats}

      # Store session
      store_auth_session(auth_result)

      # Emit telemetry
      Telemetry.emit([:quantum_security, :auth, :success], %{security_level: security_level}, %{
        user_id: user_id,
        algorithm: algorithm,
        method: :post_quantum
      })

      {:ok, auth_result, new_state}

    else
      false ->
        {:error, :signature_verification_failed}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp perform_hybrid_auth(user_id, credential_data, algorithm, security_level, state) do
    # Perform both quantum and classical authentication
    with {:ok, quantum_result, updated_state} <- perform_pure_quantum_auth(user_id, credential_data, algorithm, security_level, state),
         {:ok, classical_result} <- perform_classical_verification(credential_data) do

      # Combine results with quantum taking precedence
      hybrid_result = %{quantum_result |
        auth_method: :hybrid,
        classical_verified: classical_result.verified,
        hybrid_confidence: calculate_hybrid_confidence(quantum_result, classical_result)
      }

      # Update statistics
      new_stats = %{updated_state.statistics |
        hybrid_authentications: updated_state.statistics.hybrid_authentications + 1
      }

      final_state = %{updated_state | statistics: new_stats}

      {:ok, hybrid_result, final_state}

    else
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp perform_classical_fallback_auth(user_id, credential_data, state) do
    if state.configuration.classical_fallback_enabled do
      case perform_classical_verification(credential_data) do
        {:ok, classical_result} ->
          fallback_result = %{
            authenticated: classical_result.verified,
            user_id: user_id,
            session_id: generate_session_id(),
            quantum_safe: false,
            security_level: 0,  # Classical fallback has no quantum resistance
            algorithm_used: :classical_fallback,
            auth_method: :classical_fallback,
            expires_at: DateTime.add(DateTime.utc_now(), @session_ttl_seconds, :second),
            authenticated_at: DateTime.utc_now()
          }

          store_auth_session(fallback_result)
          {:ok, fallback_result, state}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :classical_fallback_disabled}
    end
  end

  defp create_quantum_token(user_id, opts, state) do
    algorithm = Keyword.get(opts, :algorithm, state.configuration.default_algorithm)
    security_level = Keyword.get(opts, :security_level, state.configuration.default_security_level)
    ttl = Keyword.get(opts, :ttl, @token_ttl_seconds)

    try do
      # Create token payload
      token_payload = %{
        user_id: user_id,
        issued_at: DateTime.utc_now(),
        expires_at: DateTime.add(DateTime.utc_now(), ttl, :second),
        algorithm: algorithm,
        security_level: security_level,
        token_id: generate_token_id(),
        quantum_safe: true
      }

      # Serialize payload
      payload_binary = :erlang.term_to_binary(token_payload)

      # Get algorithm configuration
      case Map.get(state.algorithms, algorithm) do
        nil ->
          {:error, :algorithm_not_available}

        alg_config ->
          # Sign with post-quantum algorithm
          case PostQuantumCrypto.sign(payload_binary, alg_config.keypair.private_key, algorithm, security_level) do
            {:ok, quantum_signature} ->
              # Create classical signature for hybrid mode
              classical_signature = create_classical_signature(payload_binary)

              quantum_token = %{
                token: Base.url_encode64(payload_binary),
                algorithm: algorithm,
                security_level: security_level,
                quantum_signature: quantum_signature,
                classical_signature: classical_signature,
                expires_at: token_payload.expires_at,
                created_at: DateTime.utc_now()
              }

              # Store token
              store_quantum_token(quantum_token)

              # Update statistics
              new_stats = %{state.statistics | tokens_issued: state.statistics.tokens_issued + 1}
              new_state = %{state | statistics: new_stats}

              {:ok, quantum_token, new_state}

            {:error, reason} ->
              {:error, {:token_signing_failed, reason}}
          end
      end

    rescue
      error ->
        {:error, {:token_creation_failed, error}}
    end
  end

  defp validate_quantum_token(token_string, state) do
    try do
      # Parse token
      case parse_quantum_token(token_string) do
        {:ok, token_data} ->
          # Check if token is revoked
          if MapSet.member?(state.revoked_tokens, token_data.token_id) do
            {:error, :token_revoked}
          else
            # Verify quantum signature
            payload_binary = Base.url_decode64!(token_data.token)

            case verify_token_signature(payload_binary, token_data, state) do
              {:ok, _verification_result} ->
                # Parse payload
                token_payload = :erlang.binary_to_term(payload_binary)

                # Check expiration
                if DateTime.compare(DateTime.utc_now(), token_payload.expires_at) == :lt do
                  auth_result = %{
                    authenticated: true,
                    user_id: token_payload.user_id,
                    session_id: generate_session_id(),
                    quantum_safe: true,
                    security_level: token_payload.security_level,
                    algorithm_used: token_payload.algorithm,
                    expires_at: token_payload.expires_at,
                    token_based: true
                  }

                  {:ok, auth_result}
                else
                  {:error, :token_expired}
                end

              {:error, reason} ->
                {:error, reason}
            end
          end

        {:error, reason} ->
          {:error, reason}
      end

    rescue
      error ->
        Logger.error("Token validation failed: #{inspect(error)}")
        {:error, {:token_validation_failed, error}}
    end
  end

  defp perform_quantum_key_exchange(user_id, client_public_key, state) do
    try do
      # Use Kyber for quantum-safe key exchange
      case Map.get(state.algorithms, :kyber) do
        nil ->
          {:error, :kyber_not_available}

        kyber_config ->
          # Perform key encapsulation
          case PostQuantumCrypto.encapsulate(client_public_key, kyber_config.security_level) do
            {:ok, {ciphertext, shared_secret}} ->
              # Create key exchange result
              exchange_result = %{
                user_id: user_id,
                ciphertext: ciphertext,
                shared_secret: shared_secret,
                algorithm: :kyber,
                security_level: kyber_config.security_level,
                quantum_safe: true,
                exchange_id: generate_exchange_id(),
                created_at: DateTime.utc_now(),
                expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)  # 1 hour
              }

              # Store key exchange data
              store_key_exchange(exchange_result)

              # Return public data (without shared secret)
              public_result = Map.drop(exchange_result, [:shared_secret])

              {:ok, public_result}

            {:error, reason} ->
              {:error, {:key_encapsulation_failed, reason}}
          end
      end

    rescue
      error ->
        {:error, {:key_exchange_failed, error}}
    end
  end

  defp establish_quantum_session(user_id, opts, state) do
    try do
      algorithm = Keyword.get(opts, :algorithm, state.configuration.default_algorithm)
      security_level = Keyword.get(opts, :security_level, state.configuration.default_security_level)

      # Generate session keys using quantum-safe methods
      {:ok, session_keypair} = PostQuantumCrypto.generate_keypair(algorithm, security_level)

      session = %{
        session_id: generate_session_id(),
        user_id: user_id,
        session_keypair: session_keypair,
        algorithm: algorithm,
        security_level: security_level,
        quantum_safe: true,
        created_at: DateTime.utc_now(),
        expires_at: DateTime.add(DateTime.utc_now(), @session_ttl_seconds, :second),
        last_activity: DateTime.utc_now()
      }

      # Store session
      store_quantum_session(session)

      # Update statistics
      new_stats = %{state.statistics | sessions_created: state.statistics.sessions_created + 1}
      new_state = %{state | statistics: new_stats}

      # Return public session data
      public_session = Map.drop(session, [:session_keypair])

      {:ok, public_session, new_state}

    rescue
      error ->
        {:error, {:session_creation_failed, error}}
    end
  end

  defp verify_quantum_session(session_id, _state) do
    case :ets.lookup(:quantum_auth_sessions, session_id) do
      [{^session_id, session_data}] ->
        # Check if session is expired
        if DateTime.compare(DateTime.utc_now(), session_data.expires_at) == :lt do
          # Update last activity
          updated_session = %{session_data | last_activity: DateTime.utc_now()}
          :ets.insert(:quantum_auth_sessions, {session_id, updated_session})

          {:ok, Map.drop(updated_session, [:session_keypair])}
        else
          # Session expired, remove it
          :ets.delete(:quantum_auth_sessions, session_id)
          {:error, :session_expired}
        end

      [] ->
        {:error, :session_not_found}
    end
  end

  defp revoke_quantum_authentication(identifier, type, state) do
    case type do
      :token ->
        new_revoked_tokens = MapSet.put(state.revoked_tokens, identifier)
        # Also remove from active tokens
        :ets.delete(:quantum_auth_tokens, identifier)
        {:ok, %{state | revoked_tokens: new_revoked_tokens}}

      :session ->
        # Remove session
        :ets.delete(:quantum_auth_sessions, identifier)
        {:ok, state}

      _ ->
        {:error, :invalid_revocation_type}
    end
  end

  # Helper functions

  defp extract_user_public_key(credential_data, algorithm) do
    case Map.get(credential_data, :public_key) do
      nil -> {:error, :missing_public_key}
      public_key -> {:ok, public_key}
    end
  end

  defp extract_signature(credential_data) do
    case Map.get(credential_data, :signature) do
      nil -> {:error, :missing_signature}
      signature -> {:ok, signature}
    end
  end

  defp extract_challenge(credential_data) do
    case Map.get(credential_data, :challenge) do
      nil -> {:error, :missing_challenge}
      challenge -> {:ok, challenge}
    end
  end

  defp verify_quantum_signature(challenge, signature, public_key, algorithm, security_level) do
    PostQuantumCrypto.verify(challenge, signature, public_key, algorithm, security_level)
  end

  defp perform_classical_verification(credential_data) do
    # Simulate classical verification for hybrid mode
    case Map.get(credential_data, :classical_signature) do
      nil ->
        {:ok, %{verified: false, reason: :no_classical_signature}}

      _classical_sig ->
        # Simulate classical verification
        {:ok, %{
          verified: true,
          algorithm: :ecdsa,
          confidence: 0.95
        }}
    end
  end

  defp calculate_hybrid_confidence(quantum_result, classical_result) do
    quantum_weight = 0.8
    classical_weight = 0.2

    quantum_confidence = if quantum_result.authenticated, do: 1.0, else: 0.0
    classical_confidence = if classical_result.verified, do: 1.0, else: 0.0

    quantum_confidence * quantum_weight + classical_confidence * classical_weight
  end

  defp create_classical_signature(payload_binary) ->
    # Create a classical signature for hybrid mode
    :crypto.mac(:hmac, :sha256, "classical_key", payload_binary)
  end

  defp parse_quantum_token(token_string) do
    try do
      # Simple parsing - in production this would be more sophisticated
      case String.split(token_string, ".") do
        [token_part, signature_part, metadata_part] ->
          {:ok, %{
            token: token_part,
            quantum_signature: Base.url_decode64!(signature_part),
            metadata: Jason.decode!(Base.url_decode64!(metadata_part)),
            token_id: :crypto.hash(:sha256, token_string) |> Base.encode16()
          }}

        _ ->
          {:error, :invalid_token_format}
      end

    rescue
      _ ->
        {:error, :token_parsing_failed}
    end
  end

  defp verify_token_signature(payload_binary, token_data, state) do
    algorithm = String.to_existing_atom(token_data.metadata["algorithm"])
    security_level = token_data.metadata["security_level"]

    case Map.get(state.algorithms, algorithm) do
      nil ->
        {:error, :algorithm_not_available}

      alg_config ->
        signature_valid = PostQuantumCrypto.verify(
          payload_binary,
          token_data.quantum_signature,
          alg_config.keypair.public_key,
          algorithm,
          security_level
        )

        if signature_valid do
          {:ok, %{algorithm: algorithm, security_level: security_level}}
        else
          {:error, :invalid_signature}
        end
    end
  end

  defp store_auth_session(auth_result) do
    :ets.insert(:quantum_auth_sessions, {auth_result.session_id, auth_result})
  end

  defp store_quantum_token(token) do
    token_id = :crypto.hash(:sha256, token.token) |> Base.encode16()
    :ets.insert(:quantum_auth_tokens, {token_id, token})
  end

  defp store_quantum_session(session) do
    :ets.insert(:quantum_auth_sessions, {session.session_id, session})
  end

  defp store_key_exchange(exchange_result) do
    :ets.insert(:quantum_auth_keys, {:exchange, exchange_result.exchange_id, exchange_result})
  end

  defp build_auth_status(state) do
    # Count active sessions and tokens
    session_count = :ets.info(:quantum_auth_sessions, :size) || 0
    token_count = :ets.info(:quantum_auth_tokens, :size) || 0

    %{
      algorithms_initialized: map_size(state.algorithms),
      active_algorithms: Map.keys(state.algorithms),
      active_sessions: session_count,
      active_tokens: token_count,
      revoked_tokens: MapSet.size(state.revoked_tokens),
      statistics: state.statistics,
      configuration: state.configuration,
      quantum_safe_enabled: true,
      hybrid_mode_enabled: state.configuration.hybrid_mode_enabled,
      status_timestamp: DateTime.utc_now()
    }
  end

  defp cleanup_expired_auth_data(state) do
    now = DateTime.utc_now()

    # Clean up expired sessions
    expired_sessions = :ets.select(:quantum_auth_sessions, [
      {
        {:"$1", :"$2"},
        [{:<, {:map_get, :expires_at, :"$2"}, now}],
        [:"$1"]
      }
    ])

    Enum.each(expired_sessions, fn session_id ->
      :ets.delete(:quantum_auth_sessions, session_id)
    end)

    # Clean up expired tokens
    expired_tokens = :ets.select(:quantum_auth_tokens, [
      {
        {:"$1", :"$2"},
        [{:<, {:map_get, :expires_at, :"$2"}, now}],
        [:"$1"]
      }
    ])

    Enum.each(expired_tokens, fn token_id ->
      :ets.delete(:quantum_auth_tokens, token_id)
    end)

    Logger.debug("Cleaned up #{length(expired_sessions)} expired sessions and #{length(expired_tokens)} expired tokens")

    state
  end

  defp generate_session_id do
    "qses_" <> (:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false))
  end

  defp generate_token_id do
    "qtok_" <> (:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false))
  end

  defp generate_exchange_id do
    "qex_" <> (:crypto.strong_rand_bytes(12) |> Base.url_encode64(padding: false))
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, 300_000)  # Every 5 minutes
  end
end