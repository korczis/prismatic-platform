defmodule PrismaticQuantumSecurity.KeyManager do
  @moduledoc """
  Key Manager for post-quantum cryptographic key lifecycle management.

  This GenServer provides high-level key management services including:
  - Keypair generation with algorithm selection
  - Automatic key rotation based on configurable policies
  - Key derivation and hierarchical key management
  - Integration with SessionVault for secure storage
  - Performance-aware key caching and reuse

  ## Key Rotation Policies

  Different algorithms have different rotation requirements:

  - **CRYSTALS-Dilithium**: 24 hours (default authentication keys)
  - **FALCON**: 12 hours (compact signatures, more frequent rotation)
  - **SPHINCS+**: 30 days (long-term signatures, less frequent)
  - **CRYSTALS-Kyber**: 6 hours (session keys, frequent rotation)

  ## Usage Examples

      # Generate a keypair for authentication
      {:ok, key_id} = KeyManager.generate_keypair(:authentication)

      # Get public key for sharing
      {:ok, public_key} = KeyManager.get_public_key(key_id)

      # Sign with managed key
      {:ok, signature} = KeyManager.sign_with(key_id, message)

      # Verify with public key
      :ok = KeyManager.verify_with(public_key, message, signature)

      # Force key rotation
      {:ok, new_key_id} = KeyManager.rotate_key(key_id)
  """

  use GenServer

  require Logger

  alias PrismaticQuantumSecurity.{AlgorithmRegistry, SessionVault}

  @default_rotation_policies %{
    # Algorithm rotation intervals in seconds
    # 6 hours
    :kyber_512 => 6 * 3600,
    # 6 hours
    :kyber_768 => 6 * 3600,
    # 6 hours
    :kyber_1024 => 6 * 3600,
    # 24 hours
    :dilithium_2 => 24 * 3600,
    # 24 hours
    :dilithium_3 => 24 * 3600,
    # 24 hours
    :dilithium_5 => 24 * 3600,
    # 12 hours
    :falcon_512 => 12 * 3600,
    # 12 hours
    :falcon_1024 => 12 * 3600,
    # 30 days
    :sphincs_sha2_128s => 30 * 24 * 3600,
    # 30 days
    :sphincs_sha2_256s => 30 * 24 * 3600
  }

  @use_case_preferences %{
    # Use case -> preferred algorithms (in order of preference)
    :authentication => [:dilithium_3, :dilithium_5, :dilithium_2],
    :key_exchange => [:kyber_768, :kyber_1024, :kyber_512],
    :long_term_signatures => [:sphincs_sha2_256s, :sphincs_sha2_128s],
    :compact_signatures => [:falcon_1024, :falcon_512],
    :high_security => [:kyber_1024, :dilithium_5, :sphincs_sha2_256s],
    :standard_security => [:kyber_768, :dilithium_3],
    :low_latency => [:kyber_512, :dilithium_2, :falcon_512]
  }

  defstruct [:rotation_timer, :policies, :active_keys, :started_at]

  # Client API

  @doc """
  Start the key manager GenServer.

  ## Options

  - `:rotation_policies` - Custom rotation policies (defaults to standard policies)
  - `:auto_rotation` - Enable automatic rotation (default: true)
  - `:rotation_check_interval` - Interval between rotation checks in ms (default: 300_000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate a keypair for a specific use case.

  The KeyManager selects the most appropriate algorithm based on the use case
  and current security policies.

  ## Use Cases

  - `:authentication` - For signing authentication tokens and API requests
  - `:key_exchange` - For establishing secure communication channels
  - `:long_term_signatures` - For document signing and audit trails
  - `:compact_signatures` - For resource-constrained environments
  - `:high_security` - For maximum security requirements
  - `:standard_security` - For typical security requirements
  - `:low_latency` - For performance-critical applications

  ## Examples

      {:ok, key_id} = KeyManager.generate_keypair(:authentication)
      {:ok, key_id} = KeyManager.generate_keypair(:key_exchange, algorithm: :kyber_1024)
  """
  @spec generate_keypair(atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def generate_keypair(use_case, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_keypair, use_case, opts}, 5_000)
  end

  @doc """
  Get public key by key ID.

  ## Examples

      {:ok, public_key} = KeyManager.get_public_key(key_id)
  """
  @spec get_public_key(String.t()) :: {:ok, binary()} | {:error, term()}
  def get_public_key(key_id) when is_binary(key_id) do
    SessionVault.get_public_key(key_id)
  end

  @doc """
  Sign a message using a managed key.

  ## Examples

      {:ok, signature} = KeyManager.sign_with(key_id, "message to sign")
  """
  @spec sign_with(String.t(), binary()) :: {:ok, binary()} | {:error, term()}
  def sign_with(key_id, message) when is_binary(key_id) and is_binary(message) do
    GenServer.call(__MODULE__, {:sign_with, key_id, message}, 5_000)
  end

  @doc """
  Verify a signature using a public key.

  ## Examples

      :ok = KeyManager.verify_with(public_key, "message", signature)
      {:error, :invalid_signature} = KeyManager.verify_with(public_key, "wrong", signature)
  """
  @spec verify_with(binary(), binary(), binary()) :: :ok | {:error, term()}
  def verify_with(public_key, message, signature)
      when is_binary(public_key) and is_binary(message) and is_binary(signature) do
    GenServer.call(__MODULE__, {:verify_with, public_key, message, signature}, 5_000)
  end

  @doc """
  Perform key exchange (KEM encapsulation) using a public key.

  ## Examples

      {:ok, {shared_secret, ciphertext}} = KeyManager.encapsulate(public_key)
  """
  @spec encapsulate(binary()) :: {:ok, {binary(), binary()}} | {:error, term()}
  def encapsulate(public_key) when is_binary(public_key) do
    GenServer.call(__MODULE__, {:encapsulate, public_key}, 5_000)
  end

  @doc """
  Perform key exchange (KEM decapsulation) using a managed private key.

  ## Examples

      {:ok, shared_secret} = KeyManager.decapsulate(key_id, ciphertext)
  """
  @spec decapsulate(String.t(), binary()) :: {:ok, binary()} | {:error, term()}
  def decapsulate(key_id, ciphertext) when is_binary(key_id) and is_binary(ciphertext) do
    GenServer.call(__MODULE__, {:decapsulate, key_id, ciphertext}, 5_000)
  end

  @doc """
  Manually rotate a key.

  Generates a new keypair with the same algorithm and replaces the old key.

  ## Examples

      {:ok, new_key_id} = KeyManager.rotate_key(old_key_id)
  """
  @spec rotate_key(String.t()) :: {:ok, String.t()} | {:error, term()}
  def rotate_key(key_id) when is_binary(key_id) do
    GenServer.call(__MODULE__, {:rotate_key, key_id}, 5_000)
  end

  @doc """
  List all active keys managed by KeyManager.

  ## Examples

      [
        %{key_id: "abc123", algorithm: :dilithium_3, use_case: :authentication, expires_at: ~U[...]},
        %{key_id: "def456", algorithm: :kyber_768, use_case: :key_exchange, expires_at: ~U[...]}
      ] = KeyManager.list_active_keys()
  """
  @spec list_active_keys() :: [map()]
  def list_active_keys do
    GenServer.call(__MODULE__, :list_active_keys, 5_000)
  end

  @doc """
  Get key manager statistics and health information.

  ## Examples

      %{
        total_keys: 12,
        keys_by_algorithm: %{dilithium_3: 5, kyber_768: 4, falcon_1024: 3},
        keys_by_use_case: %{authentication: 8, key_exchange: 4},
        rotation_events_today: 15,
        average_key_age_hours: 8.5
      } = KeyManager.stats()
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Check and perform automatic key rotation for expired keys.

  This is called automatically by the rotation timer, but can be triggered manually.

  ## Examples

      {:ok, rotated_count} = KeyManager.check_rotations()
  """
  @spec check_rotations() :: {:ok, non_neg_integer()}
  def check_rotations do
    GenServer.call(__MODULE__, :check_rotations, 5_000)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("[KeyManager] Initializing quantum key manager")

    policies = Keyword.get(opts, :rotation_policies, @default_rotation_policies)
    auto_rotation = Keyword.get(opts, :auto_rotation, true)
    # 5 minutes
    check_interval = Keyword.get(opts, :rotation_check_interval, 300_000)

    # Schedule automatic rotation checking
    rotation_timer =
      if auto_rotation do
        Process.send_after(self(), :check_rotations, check_interval)
      else
        nil
      end

    state = %__MODULE__{
      rotation_timer: rotation_timer,
      policies: policies,
      active_keys: %{},
      started_at: DateTime.utc_now()
    }

    Logger.info(
      "[KeyManager] Quantum key manager initialized with #{map_size(policies)} rotation policies"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:generate_keypair, use_case, opts}, _from, state) do
    case select_algorithm_for_use_case(use_case, opts) do
      {:ok, algorithm} ->
        case generate_keypair_internal(algorithm, use_case, opts) do
          {:ok, key_id} ->
            # Track the key in state
            key_info = %{
              algorithm: algorithm,
              use_case: use_case,
              created_at: DateTime.utc_now(),
              last_rotated: DateTime.utc_now(),
              rotation_count: 0
            }

            new_state = %{state | active_keys: Map.put(state.active_keys, key_id, key_info)}

            Logger.debug("[KeyManager] Generated #{algorithm} keypair for #{use_case}: #{key_id}")

            :telemetry.execute(
              [:prismatic_quantum_security, :key_manager, :keypair_generated],
              %{count: 1},
              %{algorithm: algorithm, use_case: use_case, key_id: key_id}
            )

            {:reply, {:ok, key_id}, new_state}

          {:error, _reason} = error ->
            {:reply, error, state}
        end

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:sign_with, key_id, message}, _from, state) do
    case Map.get(state.active_keys, key_id) do
      %{algorithm: algorithm} ->
        with {:ok, algorithm_module} <- AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)),
             {:ok, result} <-
               SessionVault.with_private_key(key_id, fn private_key ->
                 algorithm_module.sign(message, private_key)
               end) do
          case result do
            {:ok, signature} ->
              :telemetry.execute(
                [:prismatic_quantum_security, :key_manager, :sign],
                %{message_size: byte_size(message)},
                %{algorithm: algorithm, key_id: key_id}
              )

              {:reply, {:ok, signature}, state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        else
          {:error, reason} -> {:reply, {:error, reason}, state}
        end

      nil ->
        {:reply, {:error, :key_not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:verify_with, public_key, message, signature}, _from, state) do
    # For verification, we need to determine which algorithm was used
    # This could be improved by storing algorithm metadata with public keys
    case detect_algorithm_from_key_size(byte_size(public_key)) do
      {:ok, algorithm} ->
        case AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)) do
          {:ok, algorithm_module} ->
            result = algorithm_module.verify(message, signature, public_key)

            :telemetry.execute(
              [:prismatic_quantum_security, :key_manager, :verify],
              %{message_size: byte_size(message), signature_size: byte_size(signature)},
              %{algorithm: algorithm, result: result}
            )

            {:reply, result, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:encapsulate, public_key}, _from, state) do
    case detect_kem_algorithm_from_key_size(byte_size(public_key)) do
      {:ok, algorithm} ->
        case AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)) do
          {:ok, algorithm_module} ->
            case algorithm_module.encapsulate(public_key) do
              {:ok, {shared_secret, ciphertext}} ->
                :telemetry.execute(
                  [:prismatic_quantum_security, :key_manager, :encapsulate],
                  %{
                    public_key_size: byte_size(public_key),
                    ciphertext_size: byte_size(ciphertext)
                  },
                  %{algorithm: algorithm}
                )

                {:reply, {:ok, {shared_secret, ciphertext}}, state}

              {:error, reason} ->
                {:reply, {:error, reason}, state}
            end

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:decapsulate, key_id, ciphertext}, _from, state) do
    case Map.get(state.active_keys, key_id) do
      %{algorithm: algorithm} ->
        with {:ok, algorithm_module} <- AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)),
             {:ok, result} <-
               SessionVault.with_private_key(key_id, fn private_key ->
                 algorithm_module.decapsulate(ciphertext, private_key)
               end) do
          case result do
            {:ok, shared_secret} ->
              :telemetry.execute(
                [:prismatic_quantum_security, :key_manager, :decapsulate],
                %{ciphertext_size: byte_size(ciphertext)},
                %{algorithm: algorithm, key_id: key_id}
              )

              {:reply, {:ok, shared_secret}, state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        else
          {:error, reason} -> {:reply, {:error, reason}, state}
        end

      nil ->
        {:reply, {:error, :key_not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:rotate_key, key_id}, _from, state) do
    case Map.get(state.active_keys, key_id) do
      %{algorithm: algorithm, use_case: use_case} = key_info ->
        case generate_keypair_internal(algorithm, use_case, []) do
          {:ok, new_key_id} ->
            # Get the new keypair
            case SessionVault.get_public_key(new_key_id) do
              {:ok, new_public_key} ->
                # Get private key and rotate
                case SessionVault.with_private_key(new_key_id, fn new_private_key ->
                       SessionVault.rotate_key(key_id, new_public_key, new_private_key)
                     end) do
                  {:ok, {:ok, final_key_id}} ->
                    # Update tracking
                    updated_key_info = %{
                      key_info
                      | last_rotated: DateTime.utc_now(),
                        rotation_count: key_info.rotation_count + 1
                    }

                    new_state =
                      state
                      |> Map.update!(:active_keys, &Map.delete(&1, key_id))
                      |> Map.update!(:active_keys, &Map.put(&1, final_key_id, updated_key_info))

                    Logger.debug("[KeyManager] Rotated key: #{key_id} → #{final_key_id}")

                    :telemetry.execute(
                      [:prismatic_quantum_security, :key_manager, :key_rotated],
                      %{rotation_count: updated_key_info.rotation_count},
                      %{algorithm: algorithm, old_key_id: key_id, new_key_id: final_key_id}
                    )

                    {:reply, {:ok, final_key_id}, new_state}

                  {:ok, {:error, reason}} ->
                    {:reply, {:error, reason}, state}

                  {:error, reason} ->
                    {:reply, {:error, reason}, state}
                end

              {:error, reason} ->
                {:reply, {:error, reason}, state}
            end

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      nil ->
        {:reply, {:error, :key_not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_active_keys, _from, state) do
    active_keys =
      state.active_keys
      |> Enum.map(fn {key_id, key_info} ->
        expires_at =
          calculate_expiration(key_info.last_rotated, key_info.algorithm, state.policies)

        %{
          key_id: key_id,
          algorithm: key_info.algorithm,
          use_case: key_info.use_case,
          created_at: key_info.created_at,
          last_rotated: key_info.last_rotated,
          rotation_count: key_info.rotation_count,
          expires_at: expires_at
        }
      end)

    {:reply, active_keys, state}
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    keys = Map.values(state.active_keys)
    now = DateTime.utc_now()

    keys_by_algorithm =
      keys
      |> Enum.group_by(& &1.algorithm)
      |> Enum.into(%{}, fn {alg, list} -> {alg, length(list)} end)

    keys_by_use_case =
      keys
      |> Enum.group_by(& &1.use_case)
      |> Enum.into(%{}, fn {uc, list} -> {uc, length(list)} end)

    total_rotations = keys |> Enum.map(& &1.rotation_count) |> Enum.sum()

    average_age_hours =
      case keys do
        [] ->
          0.0

        _ ->
          total_age_seconds =
            keys
            |> Enum.map(&DateTime.diff(now, &1.created_at, :second))
            |> Enum.sum()

          total_age_seconds / length(keys) / 3600
      end

    stats = %{
      total_keys: length(keys),
      keys_by_algorithm: keys_by_algorithm,
      keys_by_use_case: keys_by_use_case,
      total_rotations: total_rotations,
      average_key_age_hours: Float.round(average_age_hours, 1),
      started_at: state.started_at
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:check_rotations, _from, state) do
    rotations_performed = check_and_perform_rotations(state)

    if rotations_performed > 0 do
      Logger.info("[KeyManager] Performed #{rotations_performed} automatic key rotations")
    end

    {:reply, {:ok, rotations_performed}, state}
  end

  @impl GenServer
  def handle_info(:check_rotations, state) do
    rotations_performed = check_and_perform_rotations(state)

    if rotations_performed > 0 do
      Logger.debug("[KeyManager] Automatic rotation check: #{rotations_performed} keys rotated")
    end

    # Schedule next check
    # 5 minutes
    rotation_timer = Process.send_after(self(), :check_rotations, 300_000)

    {:noreply, %{state | rotation_timer: rotation_timer}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[KeyManager] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Implementation

  defp select_algorithm_for_use_case(use_case, opts) do
    # Check for explicit algorithm override
    case Keyword.get(opts, :algorithm) do
      nil ->
        # Use preference mapping
        case Map.get(@use_case_preferences, use_case, []) do
          [] ->
            {:error, {:unsupported_use_case, use_case}}

          preferences ->
            case find_available_algorithm(preferences) do
              {:ok, _algorithm} = result ->
                result

              {:error, :none_available} ->
                {:error, {:no_available_algorithm_for_use_case, use_case}}
            end
        end

      explicit_algorithm ->
        {:ok, explicit_algorithm}
    end
  end

  defp find_available_algorithm([]) do
    {:error, :none_available}
  end

  defp find_available_algorithm([algorithm | rest]) do
    case AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)) do
      {:ok, _module} -> {:ok, algorithm}
      {:error, :not_found} -> find_available_algorithm(rest)
    end
  end

  defp generate_keypair_internal(algorithm, use_case, opts) do
    case AlgorithmRegistry.get_algorithm(Atom.to_string(algorithm)) do
      {:ok, algorithm_module} ->
        case algorithm_module.keypair() do
          {:ok, {public_key, private_key}} ->
            # Store in SessionVault with appropriate TTL
            ttl = get_ttl_for_algorithm(algorithm, opts)

            metadata = %{
              algorithm: algorithm,
              use_case: use_case,
              generated_by: :key_manager
            }

            SessionVault.store_keypair(public_key, private_key, ttl: ttl, metadata: metadata)

          {:error, reason} ->
            {:error, {:keypair_generation_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:algorithm_not_found, algorithm, reason}}
    end
  end

  defp get_ttl_for_algorithm(algorithm, opts) do
    # Allow TTL override via options
    case Keyword.get(opts, :ttl) do
      nil ->
        # Use default rotation policy
        Map.get(@default_rotation_policies, algorithm, 24 * 3600)

      ttl ->
        ttl
    end
  end

  defp detect_algorithm_from_key_size(key_size) do
    # This is a heuristic based on known key sizes
    # In production, we'd want algorithm metadata embedded with keys
    case key_size do
      # Dilithium2 public key
      1312 -> {:ok, :dilithium_2}
      # Dilithium3 public key
      1952 -> {:ok, :dilithium_3}
      # Dilithium5 public key
      2592 -> {:ok, :dilithium_5}
      # FALCON-512 public key
      897 -> {:ok, :falcon_512}
      # FALCON-1024 public key
      1793 -> {:ok, :falcon_1024}
      _ -> {:error, {:unknown_algorithm_for_key_size, key_size}}
    end
  end

  defp detect_kem_algorithm_from_key_size(key_size) do
    case key_size do
      # Kyber-512 public key
      800 -> {:ok, :kyber_512}
      # Kyber-768 public key
      1184 -> {:ok, :kyber_768}
      # Kyber-1024 public key
      1568 -> {:ok, :kyber_1024}
      _ -> {:error, {:unknown_kem_algorithm_for_key_size, key_size}}
    end
  end

  defp calculate_expiration(last_rotated, algorithm, policies) do
    ttl_seconds = Map.get(policies, algorithm, 24 * 3600)
    DateTime.add(last_rotated, ttl_seconds, :second)
  end

  defp check_and_perform_rotations(state) do
    now = DateTime.utc_now()

    expired_keys =
      state.active_keys
      |> Enum.filter(fn {_key_id, key_info} ->
        expires_at =
          calculate_expiration(key_info.last_rotated, key_info.algorithm, state.policies)

        DateTime.compare(now, expires_at) != :lt
      end)

    Enum.reduce(expired_keys, 0, fn {key_id, key_info}, count ->
      case perform_single_rotation(key_id, key_info) do
        {:ok, new_key_id} ->
          Logger.info(
            "[KeyManager] Auto-rotated expired key #{key_id} (#{key_info.algorithm}) -> #{new_key_id}"
          )

          :telemetry.execute(
            [:prismatic_quantum_security, :key_manager, :key_rotated],
            %{rotation_count: key_info.rotation_count + 1},
            %{
              algorithm: key_info.algorithm,
              old_key_id: key_id,
              new_key_id: new_key_id,
              trigger: :automatic
            }
          )

          count + 1

        {:error, reason} ->
          Logger.warning(
            "[KeyManager] Failed to auto-rotate key #{key_id} (#{key_info.algorithm}): #{inspect(reason)}"
          )

          count
      end
    end)
  end

  defp perform_single_rotation(key_id, %{algorithm: algorithm, use_case: use_case}) do
    with {:ok, new_key_id} <- generate_keypair_internal(algorithm, use_case, []),
         {:ok, new_public_key} <- SessionVault.get_public_key(new_key_id),
         {:ok, rotation_result} <-
           SessionVault.with_private_key(new_key_id, fn new_private_key ->
             SessionVault.rotate_key(key_id, new_public_key, new_private_key)
           end) do
      case rotation_result do
        {:ok, final_key_id} -> {:ok, final_key_id}
        {:error, reason} -> {:error, reason}
      end
    end
  end
end
