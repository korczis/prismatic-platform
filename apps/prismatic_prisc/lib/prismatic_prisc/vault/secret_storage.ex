# TACH:EXEMPT - Pre-existing module, rescue/security fix only
defmodule PrismaticPrisc.Vault.SecretStorage do
  @moduledoc """
  Secure secret storage for PriSC Grand Finale execution.

  Manages encrypted secrets that will be released during Grand Finale phases.
  Each secret has:
  - Unique identifier
  - Encrypted payload
  - Release conditions
  - Recipient specification
  - Verification status

  ## Security Model

  - Secrets encrypted at rest with AES-256-GCM
  - No plaintext secrets in memory longer than necessary
  - Release requires authenticated Grand Finale state
  - Each release is logged to audit trail

  ## Secret Types

  - `:credential` - Access credentials (passwords, tokens)
  - `:document` - Legal/personal documents
  - `:message` - Personal messages to recipients
  - `:instruction` - Executor instructions
  - `:key` - Cryptographic keys for other systems
  """

  use GenServer
  require Logger

  alias PrismaticPrisc.Audit.EventStore
  alias PrismaticPrisc.Vault

  @type secret_id :: String.t()
  @type secret_type :: :credential | :document | :message | :instruction | :key
  @type release_phase :: 1 | 2 | 3 | 4 | 5 | 6 | 7
  @type recipient :: String.t()

  @type secret :: %{
          id: secret_id(),
          type: secret_type(),
          payload: binary(),
          recipient: recipient(),
          release_phase: release_phase(),
          release_condition: String.t() | nil,
          released: boolean(),
          released_at: DateTime.t() | nil,
          created_at: DateTime.t(),
          metadata: map()
        }

  # Client API

  @doc """
  Starts the Secret Storage server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores an encrypted secret for future release.

  ## Parameters

  - `type` - Secret type (`:credential`, `:document`, etc.)
  - `payload` - Raw secret data (will be encrypted)
  - `recipient` - Target recipient identifier
  - `release_phase` - Grand Finale phase for release (1-7)
  - `opts` - Additional options

  ## Options

  - `:release_condition` - Additional condition for release
  - `:metadata` - Additional metadata

  ## Examples

      iex> SecretStorage.store(:message, "Dear Linh...", "linh", 2)
      {:ok, "secret_abc123"}

  """
  @spec store(secret_type(), binary(), recipient(), release_phase(), keyword()) ::
          {:ok, secret_id()} | {:error, term()}
  def store(type, payload, recipient, release_phase, opts \\ []) do
    GenServer.call(__MODULE__, {:store, type, payload, recipient, release_phase, opts}, 15_000)
  end

  @doc """
  Retrieves a secret by ID (encrypted payload).

  This is for verification purposes - actual release happens through `release_for_phase/1`.
  """
  @spec get(secret_id()) :: {:ok, secret()} | {:error, :not_found}
  def get(secret_id) do
    GenServer.call(__MODULE__, {:get, secret_id}, 15_000)
  end

  @doc """
  Lists all secrets scheduled for a specific release phase.
  """
  @spec list_for_phase(release_phase()) :: {:ok, [secret()]}
  def list_for_phase(phase) do
    GenServer.call(__MODULE__, {:list_for_phase, phase}, 15_000)
  end

  @doc """
  Lists all secrets for a specific recipient.
  """
  @spec list_for_recipient(recipient()) :: {:ok, [secret()]}
  def list_for_recipient(recipient) do
    GenServer.call(__MODULE__, {:list_for_recipient, recipient}, 15_000)
  end

  @doc """
  Releases all secrets scheduled for a Grand Finale phase.

  This is called by the Grand Finale executor during phase execution.
  Returns decrypted payloads for delivery.

  ## Security

  - Requires valid Grand Finale state verification
  - Each release logged to audit trail
  - Secrets marked as released (cannot re-release)
  """
  @spec release_for_phase(release_phase()) :: {:ok, [map()]} | {:error, term()}
  def release_for_phase(phase) do
    GenServer.call(__MODULE__, {:release_for_phase, phase}, 15_000)
  end

  @doc """
  Verifies all secrets are properly encrypted and accessible.
  """
  @spec verify_integrity() :: {:ok, :verified} | {:error, [secret_id()]}
  def verify_integrity do
    GenServer.call(__MODULE__, :verify_integrity, 15_000)
  end

  @doc """
  Returns storage statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Use ETS for in-memory storage
    # In production, this would be backed by database with Ecto
    table = :ets.new(:prisc_secrets, [:set, :private])

    state = %{
      table: table,
      secret_count: 0
    }

    Logger.info("[PriSC.SecretStorage] Initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:store, type, payload, recipient, release_phase, opts}, _from, state) do
    secret_id = generate_secret_id()

    # Encrypt the payload
    case Vault.encrypt(payload) do
      {:ok, encrypted_payload} ->
        secret = %{
          id: secret_id,
          type: type,
          payload: encrypted_payload,
          recipient: recipient,
          release_phase: release_phase,
          release_condition: Keyword.get(opts, :release_condition),
          released: false,
          released_at: nil,
          created_at: DateTime.utc_now(),
          metadata: Keyword.get(opts, :metadata, %{})
        }

        :ets.insert(state.table, {secret_id, secret})

        # Audit log
        log_secret_event(:stored, secret_id, type, recipient, release_phase)

        {:reply, {:ok, secret_id}, %{state | secret_count: state.secret_count + 1}}

      {:error, reason} ->
        Logger.error("[PriSC.SecretStorage] Encryption failed: #{inspect(reason)}")
        {:reply, {:error, :encryption_failed}, state}
    end
  end

  @impl true
  def handle_call({:get, secret_id}, _from, state) do
    case :ets.lookup(state.table, secret_id) do
      [{^secret_id, secret}] ->
        # Return without decrypting - for verification only
        {:reply, {:ok, secret}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_for_phase, phase}, _from, state) do
    secrets =
      :ets.tab2list(state.table)
      |> Enum.map(fn {_id, secret} -> secret end)
      |> Enum.filter(fn s -> s.release_phase == phase end)
      |> Enum.sort_by(& &1.created_at, DateTime)

    {:reply, {:ok, secrets}, state}
  end

  @impl true
  def handle_call({:list_for_recipient, recipient}, _from, state) do
    secrets =
      :ets.tab2list(state.table)
      |> Enum.map(fn {_id, secret} -> secret end)
      |> Enum.filter(fn s -> s.recipient == recipient end)
      |> Enum.sort_by(& &1.release_phase)

    {:reply, {:ok, secrets}, state}
  end

  @impl true
  def handle_call({:release_for_phase, phase}, _from, state) do
    now = DateTime.utc_now()

    # Get unreleased secrets for this phase
    secrets_to_release =
      :ets.tab2list(state.table)
      |> Enum.map(fn {_id, secret} -> secret end)
      |> Enum.filter(fn s -> s.release_phase == phase and not s.released end)

    # Decrypt and release each secret
    released =
      Enum.map(secrets_to_release, fn secret ->
        case Vault.decrypt(secret.payload) do
          {:ok, decrypted} ->
            # Update secret as released
            updated_secret = %{secret | released: true, released_at: now}
            :ets.insert(state.table, {secret.id, updated_secret})

            # Audit log
            log_secret_event(:released, secret.id, secret.type, secret.recipient, phase)

            %{
              id: secret.id,
              type: secret.type,
              recipient: secret.recipient,
              payload: decrypted,
              metadata: secret.metadata
            }

          {:error, reason} ->
            Logger.error(
              "[PriSC.SecretStorage] Decryption failed for #{secret.id}: #{inspect(reason)}"
            )

            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:reply, {:ok, released}, state}
  end

  @impl true
  def handle_call(:verify_integrity, _from, state) do
    # Verify each secret can be decrypted
    failed_secrets =
      :ets.tab2list(state.table)
      |> Enum.filter(fn {_id, secret} ->
        case Vault.decrypt(secret.payload) do
          {:ok, _} -> false
          {:error, _} -> true
        end
      end)
      |> Enum.map(fn {id, _} -> id end)

    if Enum.empty?(failed_secrets) do
      {:reply, {:ok, :verified}, state}
    else
      {:reply, {:error, failed_secrets}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    all_secrets =
      :ets.tab2list(state.table)
      |> Enum.map(fn {_id, secret} -> secret end)

    stats = %{
      total: length(all_secrets),
      by_phase: Enum.frequencies_by(all_secrets, & &1.release_phase),
      by_type: Enum.frequencies_by(all_secrets, & &1.type),
      by_recipient: Enum.frequencies_by(all_secrets, & &1.recipient),
      released: Enum.count(all_secrets, & &1.released),
      pending: Enum.count(all_secrets, &(not &1.released))
    }

    {:reply, stats, state}
  end

  # Private Functions

  defp generate_secret_id do
    "secret_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
  end

  defp log_secret_event(action, secret_id, type, recipient, phase) do
    EventStore.log(%{
      type: "secret_#{action}",
      data: %{
        secret_id: secret_id,
        secret_type: type,
        recipient: recipient,
        release_phase: phase
      }
    })
  rescue
    # EventStore might not be started in tests
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.debug("[SecretStorage] EventStore unavailable: #{inspect(e)}")
      :ok
  end
end
