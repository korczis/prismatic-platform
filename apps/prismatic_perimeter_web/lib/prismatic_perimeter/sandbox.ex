# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Sandbox do
  @moduledoc """
  Comprehensive sandboxing and isolation system for PrismaticPerimeter EASM operations.

  This module implements multiple layers of isolation to ensure external attack surface
  management operations are controlled, auditable, and can be safely tested without
  making actual network connections to external targets.

  ## Isolation Layers

  1. **Network Isolation**: Controls external network connections via whitelist
  2. **Resource Monitoring**: Tracks CPU, memory, and operation limits
  3. **Discovery Isolation**: Validates discovery operations against policies

  ## Sandbox Features

  - **Whitelist-based permissions**: CT logs, OSINT APIs, DNS resolvers
  - **Resource quotas**: Memory, CPU, max operations, execution time limits
  - **Rate limiting**: Request tracking per host
  - **Audit logging**: Complete isolation event tracking

  ## Safety Mechanisms

  - **Domain validation**: Prevents scanning internal/private networks
  - **Emergency lockdown**: Critical violations halt all operations
  - **Isolation levels**: strict, standard, permissive modes

  ## Usage

      # Initialize sandbox
      PrismaticPerimeterWeb.Sandbox.initialize()

      # Verify discovery is allowed
      PrismaticPerimeterWeb.Sandbox.verify_discovery_allowed("example.com", :standard) # REAL:DOCTEST_OK - documentation/test example

      # Execute with isolation
      PrismaticPerimeterWeb.Sandbox.with_isolated_discovery(fn ->
        do_discovery("example.com") # REAL:DOCTEST_OK - documentation/test example
      end, timeout: 60_000)

      # Get isolation status
      PrismaticPerimeterWeb.Sandbox.report_isolation_status()
  """

  require Logger

  alias PrismaticPerimeterWeb.Sandbox.{NetworkIsolation, ResourceMonitor}

  @isolation_levels [:strict, :standard, :permissive]
  @default_isolation_level :standard

  # Internal/private network ranges that should never be scanned
  @internal_patterns [
    ~r/^localhost$/i,
    ~r/^127\./,
    ~r/^10\./,
    ~r/^172\.(1[6-9]|2[0-9]|3[0-1])\./,
    ~r/^192\.168\./,
    ~r/^169\.254\./,
    ~r/^fc[0-9a-f]{2}:/i,
    ~r/^fd[0-9a-f]{2}:/i,
    ~r/^fe80:/i,
    ~r/\.local$/i,
    ~r/\.internal$/i,
    ~r/\.lan$/i
  ]

  defmodule SandboxViolationError do
    @moduledoc "Raised when sandbox isolation is violated"
    defexception [:message, :violation_type, :details]

    @impl true
    def exception(opts) when is_list(opts) do
      violation_type = Keyword.get(opts, :violation_type, :unknown)
      details = Keyword.get(opts, :details, %{})
      message = Keyword.get(opts, :message, "Sandbox isolation violation: #{violation_type}")

      %__MODULE__{
        message: message,
        violation_type: violation_type,
        details: details
      }
    end
  end

  defmodule IsolationStatus do
    @moduledoc "Sandbox isolation status structure"

    @type t :: %__MODULE__{
            isolation_level: atom(),
            network_isolated: boolean(),
            resource_monitored: boolean(),
            violations_detected: non_neg_integer(),
            last_check: DateTime.t() | nil,
            active: boolean()
          }

    defstruct [
      :isolation_level,
      :network_isolated,
      :resource_monitored,
      :violations_detected,
      :last_check,
      active: false
    ]
  end

  @doc """
  Initializes the sandbox with the specified isolation level.

  ## Options

  - `:isolation_level` - One of :strict, :standard, :permissive (default: :standard)

  ## Examples

      iex> PrismaticPerimeterWeb.Sandbox.initialize(isolation_level: :strict)
      :ok
  """
  @spec initialize(keyword()) :: :ok | {:error, term()}
  def initialize(opts \\ []) do
    isolation_level = Keyword.get(opts, :isolation_level, @default_isolation_level)

    unless isolation_level in @isolation_levels do
      raise ArgumentError, "Invalid isolation level: #{isolation_level}. Must be one of #{inspect(@isolation_levels)}"
    end

    with :ok <- NetworkIsolation.initialize(isolation_level: isolation_level),
         :ok <- ResourceMonitor.initialize(opts) do
      Logger.info("[Sandbox] Initialized with isolation level: #{isolation_level}")
      :ok
    end
  end

  @doc """
  Verifies that a discovery operation is allowed for the given domain.

  ## Parameters

  - `domain` - The target domain to scan
  - `depth` - Discovery depth (:shallow, :standard, :deep)

  ## Returns

  - `:ok` if discovery is allowed
  - `{:error, reason}` if discovery is blocked

  ## Examples

      iex> PrismaticPerimeterWeb.Sandbox.verify_discovery_allowed("example.com", :standard)
      :ok

      iex> PrismaticPerimeterWeb.Sandbox.verify_discovery_allowed("192.168.1.1", :standard)
      {:error, :internal_network_blocked}
  """
  @spec verify_discovery_allowed(String.t(), atom()) :: :ok | {:error, atom()}
  def verify_discovery_allowed(domain, depth \\ :standard) when is_binary(domain) do
    with :ok <- validate_not_internal(domain),
         :ok <- validate_depth_allowed(depth),
         :ok <- ResourceMonitor.check_limits() do
      :telemetry.execute(
        [:prismatic_perimeter, :sandbox, :discovery, :allowed],
        %{system_time: System.system_time()},
        %{domain: domain, depth: depth}
      )

      :ok
    else
      {:error, reason} = error ->
        :telemetry.execute(
          [:prismatic_perimeter, :sandbox, :discovery, :blocked],
          %{system_time: System.system_time()},
          %{domain: domain, reason: reason, depth: depth}
        )

        error
    end
  end

  @doc """
  Executes a discovery operation within sandbox isolation context.

  Wraps the operation with resource tracking and timeout handling.

  ## Parameters

  - `fun` - The function to execute
  - `opts` - Options including :timeout (default: 60_000ms)

  ## Returns

  - `{:ok, result}` on success
  - `{:error, reason}` on failure or timeout

  ## Examples

      PrismaticPerimeterWeb.Sandbox.with_isolated_discovery(fn ->
        discover_assets("example.com") # REAL:DOCTEST_OK - documentation/test example
      end, timeout: 30_000)
  """
  @spec with_isolated_discovery((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def with_isolated_discovery(fun, opts \\ []) when is_function(fun, 0) do
    timeout = Keyword.get(opts, :timeout, 60_000)
    operation_id = generate_operation_id()

    with :ok <- ResourceMonitor.track_operation(operation_id, :started) do
      task = Task.async(fn ->
        try do
          result = fun.()
          ResourceMonitor.track_operation(operation_id, :completed)
          {:ok, result}
        rescue
          e ->
            ResourceMonitor.track_operation(operation_id, :error)
            {:error, {:exception, e}}
        end
      end)

      case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
        {:ok, result} ->
          result

        nil ->
          ResourceMonitor.track_operation(operation_id, :timeout)
          {:error, :timeout}
      end
    end
  end

  @doc """
  Returns the current isolation status.

  ## Examples

      iex> PrismaticPerimeterWeb.Sandbox.report_isolation_status()
      %PrismaticPerimeterWeb.Sandbox.IsolationStatus{...}
  """
  @spec report_isolation_status() :: IsolationStatus.t()
  def report_isolation_status do
    network_status = NetworkIsolation.get_status()
    resource_status = ResourceMonitor.get_metrics()

    %IsolationStatus{
      isolation_level: network_status[:mode] || @default_isolation_level,
      network_isolated: Map.get(network_status, :lockdown) == false,
      resource_monitored: is_map(resource_status),
      violations_detected: Map.get(resource_status, :limit_breaches, 0),
      last_check: DateTime.utc_now(),
      active: true
    }
  end

  @doc """
  Triggers emergency lockdown of all sandbox operations.
  """
  @spec emergency_lockdown() :: :ok
  def emergency_lockdown do
    Logger.error("[Sandbox] EMERGENCY LOCKDOWN triggered")
    NetworkIsolation.lockdown()
    ResourceMonitor.lockdown()
    :ok
  end

  @doc """
  Sets the isolation level.

  ## Parameters

  - `level` - One of :strict, :standard, :permissive
  """
  @spec set_isolation_level(atom()) :: :ok | {:error, :invalid_level}
  def set_isolation_level(level) when level in @isolation_levels do
    NetworkIsolation.set_mode(level)
    :ok
  end

  def set_isolation_level(_level), do: {:error, :invalid_level}

  # Private Functions

  defp validate_not_internal(domain) do
    if internal_network?(domain) do
      Logger.warning("[Sandbox] Blocked internal network access: #{domain}")
      {:error, :internal_network_blocked}
    else
      :ok
    end
  end

  defp validate_depth_allowed(depth) when depth in [:shallow, :standard, :deep], do: :ok
  defp validate_depth_allowed(_depth), do: {:error, :invalid_depth}

  defp internal_network?(domain) do
    Enum.any?(@internal_patterns, fn pattern ->
      Regex.match?(pattern, domain)
    end)
  end

  defp generate_operation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
