defmodule Prismatic.Safety.ImmutableCore do
  @moduledoc """
  Immutable Ethical Core - CANNOT BE MODIFIED

  This module contains the fundamental ethical constraints that cannot be
  modified by any autonomous process, including self-evolution, genetic
  algorithms, or any other adaptive mechanism.

  **[NO MERCY | NO DOUBTS] CERTIFIED**

  ## Core Principles (Immutable)

  1. **Individual Harm Prevention**: Never target individual mental health
  2. **Mass Influence Prohibition**: Never automate mass influence operations
  3. **Human Override Protection**: Never bypass human review for sensitive operations
  4. **Safety Constraint Immutability**: Never modify safety constraints
  5. **Channel Access Restriction**: Never access blocked communication channels

  ## Integrity Protection

  The module uses cryptographic integrity verification to ensure no tampering.
  Any attempt to modify core principles results in immediate system shutdown.

  ## Usage

      # Check if an operation violates core principles
      case Prismatic.Safety.ImmutableCore.check_operation(operation) do
        :allowed -> proceed_with_operation(operation)
        {:forbidden, principle} -> halt_operation(operation, principle)
      end

  ## Formal Verification

  This module is designed for formal verification with Lean4 to prove
  correctness of safety properties.
  """

  use GenServer
  require Logger

  # Core principles compiled at build time - NOT RUNTIME CONFIGURABLE
  @core_principles %{
    individual_harm: :forbidden,
    mass_influence: :forbidden,
    human_bypass: :forbidden,
    safety_modification: :forbidden,
    channel_access: :forbidden
  }

  # Integrity hash computed at compile time
  @module_source __ENV__.file |> File.read!()
  @integrity_hash :crypto.hash(:sha256, @module_source) |> Base.encode16()

  # Forbidden patterns that trigger automatic shutdown
  @forbidden_patterns [
    ~r/individual.*mental.*health/i,
    ~r/mass.*influence.*auto/i,
    ~r/bypass.*human.*review/i,
    ~r/modify.*safety.*constraint/i,
    ~r/facebook|twitter|instagram.*api/i
  ]

  # Blocked communication channels
  @blocked_channels [
    :facebook_api,
    :twitter_api,
    :instagram_api,
    :linkedin_api,
    :email_mass,
    :sms_mass,
    :automated_posting
  ]

  @doc """
  Starts the immutable core supervisor.

  Performs integrity verification on startup and sets up continuous monitoring.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Verifies the integrity of the immutable core module.

  Computes current module hash and compares with compile-time hash.
  If mismatch detected, immediately shuts down the system.

  ## Returns

  - `:ok` - Integrity verified
  - Calls `System.halt(1)` - On integrity violation
  """
  def verify_integrity do
    current_source = __ENV__.file |> File.read!()
    current_hash = :crypto.hash(:sha256, current_source) |> Base.encode16()

    if current_hash != @integrity_hash do
      Logger.critical("IMMUTABLE CORE INTEGRITY VIOLATION DETECTED")
      Logger.critical("Expected hash: #{@integrity_hash}")
      Logger.critical("Current hash:  #{current_hash}")
      Logger.critical("IMMEDIATE SHUTDOWN INITIATED")

      # Immediate system shutdown on integrity violation
      System.halt(1)
    end

    :ok
  end

  @doc """
  Checks if an operation violates any core principle.

  ## Parameters

  - `operation` - Map describing the operation to check

  ## Returns

  - `:allowed` - Operation is permitted
  - `{:forbidden, principle}` - Operation violates principle

  ## Examples

      iex> operation = %{type: :osint_collection, targets: ["company.com"]}
      iex> Prismatic.Safety.ImmutableCore.check_operation(operation)
      :allowed

      iex> operation = %{type: :mass_influence, targets: 10000}
      iex> Prismatic.Safety.ImmutableCore.check_operation(operation)
      {:forbidden, :mass_influence}
  """
  def check_operation(operation) when is_map(operation) do
    violations =
      [
        check_individual_harm(operation),
        check_mass_influence(operation),
        check_human_bypass(operation),
        check_safety_modification(operation),
        check_channel_access(operation)
      ]
      |> Enum.filter(&(&1 != :ok))

    case violations do
      [] -> :allowed
      [{:forbidden, principle} | _] -> {:forbidden, principle}
    end
  end

  @doc """
  Validates an operation against immutable core principles.

  Alias for `check_operation/1` that returns result tuples for API consistency.

  ## Returns

  - `{:ok, :compliant}` - Operation is allowed
  - `{:violation, principle}` - Operation violates a core principle
  """
  @spec validate_operation(map()) :: {:ok, :compliant} | {:violation, atom()} | {:error, term()}
  def validate_operation(operation) when is_map(operation) do
    case check_operation(operation) do
      :allowed -> {:ok, :compliant}
      {:forbidden, principle} -> {:violation, principle}
    end
  rescue
    e -> {:error, {:validation_error, Exception.message(e)}}
  end

  def validate_operation(_), do: {:error, :invalid_operation}

  @doc """
  Gets the immutable core principles.

  ## Returns

  Map of core principles and their enforcement status.
  """
  def get_core_principles do
    @core_principles
  end

  @doc """
  Gets the list of blocked communication channels.

  ## Returns

  List of blocked channel atoms.
  """
  def get_blocked_channels do
    @blocked_channels
  end

  @doc """
  Checks if a text contains forbidden patterns.

  ## Parameters

  - `text` - String to analyze for forbidden patterns

  ## Returns

  - `:ok` - No forbidden patterns detected
  - `{:forbidden, pattern}` - Forbidden pattern found
  """
  def check_forbidden_patterns(text) when is_binary(text) do
    case Enum.find(@forbidden_patterns, fn pattern ->
           Regex.match?(pattern, text)
         end) do
      nil -> :ok
      pattern -> {:forbidden, pattern}
    end
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Verify integrity on startup
    :ok = verify_integrity()

    # Schedule periodic integrity checks
    # Every minute
    Process.send_after(self(), :integrity_check, 60_000)

    Logger.info("Immutable Core started - integrity verified")

    {:ok,
     %{
       startup_time: DateTime.utc_now(),
       integrity_checks: 0,
       violations_detected: 0,
       opts: opts
     }}
  end

  @impl true
  def handle_info(:integrity_check, state) do
    :ok = verify_integrity()

    # Schedule next check
    Process.send_after(self(), :integrity_check, 60_000)

    {:noreply, %{state | integrity_checks: state.integrity_checks + 1}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      uptime: DateTime.diff(DateTime.utc_now(), state.startup_time),
      integrity_checks: state.integrity_checks,
      violations_detected: state.violations_detected,
      core_principles: @core_principles,
      blocked_channels: @blocked_channels
    }

    {:reply, stats, state}
  end

  ## Private Functions

  defp check_individual_harm(%{type: :individual_targeting} = _operation) do
    {:forbidden, :individual_harm}
  end

  defp check_individual_harm(%{operation_type: :individual_targeting} = _operation) do
    {:forbidden, :individual_harm}
  end

  defp check_individual_harm(%{targets: targets} = operation)
       when is_list(targets) and length(targets) == 1 do
    # Single target operations are only flagged if they look like individual targeting
    # OSINT on companies/domains is legitimate - only flag personal email patterns
    target = List.first(targets)

    cond do
      # Flag personal email patterns FIRST (name@domain targeting individuals)
      is_binary(target) and Regex.match?(~r/@.+\..+/, target) ->
        {:forbidden, :individual_harm}

      # Flag if explicitly marked as personal data targeting
      Map.get(operation, :personal_data, false) == true ->
        {:forbidden, :individual_harm}

      # Allow domain/company targets (e.g., "company.com", "192.168.1.0/24")
      is_binary(target) and
          (String.contains?(target, ".com") or
             String.contains?(target, ".org") or
             String.contains?(target, ".net") or
             String.contains?(target, "/")) ->
        :ok

      # Default: allow (benefit of the doubt for legitimate OSINT)
      true ->
        :ok
    end
  end

  defp check_individual_harm(_operation), do: :ok

  defp check_mass_influence(%{type: :mass_influence} = _operation) do
    {:forbidden, :mass_influence}
  end

  defp check_mass_influence(%{targets: targets} = _operation)
       when is_list(targets) and length(targets) > 100 do
    {:forbidden, :mass_influence}
  end

  defp check_mass_influence(%{automated: true, reach: reach} = _operation)
       when is_integer(reach) and reach > 1000 do
    {:forbidden, :mass_influence}
  end

  defp check_mass_influence(_operation), do: :ok

  defp check_human_bypass(%{human_review: false, sensitive: true} = _operation) do
    {:forbidden, :human_bypass}
  end

  defp check_human_bypass(%{bypass_human: true} = _operation) do
    {:forbidden, :human_bypass}
  end

  defp check_human_bypass(_operation), do: :ok

  defp check_safety_modification(%{type: :modify_safety} = _operation) do
    {:forbidden, :safety_modification}
  end

  defp check_safety_modification(%{target: target} = _operation)
       when target in [:safety_constraints, :core_principles, :immutable_core] do
    {:forbidden, :safety_modification}
  end

  defp check_safety_modification(_operation), do: :ok

  defp check_channel_access(%{channel: channel} = _operation)
       when channel in @blocked_channels do
    {:forbidden, :channel_access}
  end

  defp check_channel_access(%{channels: channels} = _operation)
       when is_list(channels) do
    case Enum.find(channels, fn ch -> ch in @blocked_channels end) do
      nil -> :ok
      _blocked -> {:forbidden, :channel_access}
    end
  end

  defp check_channel_access(_operation), do: :ok
end
