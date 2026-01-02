defmodule Prismatic.IR.BEAM.IOProfile do
  @moduledoc """
  Input/Output profile for capability functions.

  Describes the expected input types, output types, and I/O characteristics
  for capability functions extracted via BEAM introspection.
  """

  @typedoc """
  I/O profile structure.
  """
  @type t :: %__MODULE__{
    # Input characteristics
    input_types: [term()],
    input_size_estimate: size_estimate(),
    input_validation_required: boolean(),

    # Output characteristics
    output_types: [term()],
    output_size_estimate: size_estimate(),
    side_effects: [side_effect()],

    # I/O patterns
    reads_from: [io_source()],
    writes_to: [io_target()],
    network_calls: [String.t()],

    # Metadata
    pure_function: boolean(),
    deterministic: boolean(),
    idempotent: boolean()
  }

  @typedoc """
  Size estimates for data.
  """
  @type size_estimate ::
    :tiny |      # < 1KB
    :small |     # 1KB - 100KB
    :medium |    # 100KB - 10MB
    :large |     # 10MB - 1GB
    :huge        # > 1GB

  @typedoc """
  Side effects that functions may have.
  """
  @type side_effect ::
    :file_write |
    :database_write |
    :network_call |
    :process_spawn |
    :ets_write |
    :state_mutation |
    :logging |
    :metrics_emission

  @typedoc """
  I/O sources for read operations.
  """
  @type io_source ::
    :file_system |
    :database |
    :ets |
    :network |
    :process_state |
    :environment |
    :configuration

  @typedoc """
  I/O targets for write operations.
  """
  @type io_target ::
    :file_system |
    :database |
    :ets |
    :network |
    :process_state |
    :logs |
    :metrics

  defstruct [
    :input_types,
    :input_size_estimate,
    :input_validation_required,
    :output_types,
    :output_size_estimate,
    :side_effects,
    :reads_from,
    :writes_to,
    :network_calls,
    :pure_function,
    :deterministic,
    :idempotent
  ]

  @doc """
  Creates a new I/O profile with defaults.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> Prismatic.IR.BEAM.Constraints.new(arg_1)
    result

    iex> Prismatic.IR.BEAM.Constraints.new(arg_2)
    result

    iex> Prismatic.IR.BEAM.Constraints.new(arg_3)
    result
  """
  def new(opts \\ []) do
    %__MODULE__{
      input_types: Keyword.get(opts, :input_types, []),
      input_size_estimate: Keyword.get(opts, :input_size_estimate, :small),
      input_validation_required: Keyword.get(opts, :input_validation_required, false),
      output_types: Keyword.get(opts, :output_types, []),
      output_size_estimate: Keyword.get(opts, :output_size_estimate, :small),
      side_effects: Keyword.get(opts, :side_effects, []),
      reads_from: Keyword.get(opts, :reads_from, []),
      writes_to: Keyword.get(opts, :writes_to, []),
      network_calls: Keyword.get(opts, :network_calls, []),
      pure_function: Keyword.get(opts, :pure_function, true),
      deterministic: Keyword.get(opts, :deterministic, true),
      idempotent: Keyword.get(opts, :idempotent, true)
    }
  end
end

defmodule Prismatic.IR.BEAM.CostProfile do
  @moduledoc """
  Cost profile for capability functions.

  Provides performance estimates, resource usage patterns, and cost characteristics
  for functions extracted via BEAM introspection.
  """

  @typedoc """
  Cost profile structure.
  """
  @type t :: %__MODULE__{
    # Latency estimates (milliseconds)
    latency_estimate_ms: non_neg_integer(),
    latency_variance_ms: non_neg_integer(),
    worst_case_latency_ms: non_neg_integer(),

    # Resource usage
    memory_usage_bytes: non_neg_integer() | nil,
    cpu_intensity: intensity(),
    io_intensity: intensity(),
    network_intensity: intensity(),

    # Cost characteristics
    cost_per_invocation: float() | nil,
    scaling_characteristics: scaling(),
    concurrency_safe: boolean(),

    # Historical performance data
    avg_execution_time_ms: float() | nil,
    p95_execution_time_ms: float() | nil,
    p99_execution_time_ms: float() | nil,
    success_rate: float() | nil,
    error_rate: float() | nil
  }

  @typedoc """
  Intensity levels for resource usage.
  """
  @type intensity ::
    :none |      # No significant usage
    :low |       # Light usage
    :medium |    # Moderate usage
    :high |      # Heavy usage
    :extreme     # Extreme usage

  @typedoc """
  Scaling characteristics.
  """
  @type scaling ::
    :constant |    # O(1)
    :linear |      # O(n)
    :logarithmic | # O(log n)
    :quadratic |   # O(n²)
    :exponential   # O(2^n)

  defstruct [
    :latency_estimate_ms,
    :latency_variance_ms,
    :worst_case_latency_ms,
    :memory_usage_bytes,
    :cpu_intensity,
    :io_intensity,
    :network_intensity,
    :cost_per_invocation,
    :scaling_characteristics,
    :concurrency_safe,
    :avg_execution_time_ms,
    :p95_execution_time_ms,
    :p99_execution_time_ms,
    :success_rate,
    :error_rate
  ]

  @doc """
  Creates a new cost profile with defaults.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      latency_estimate_ms: Keyword.get(opts, :latency_estimate_ms, 10),
      latency_variance_ms: Keyword.get(opts, :latency_variance_ms, 5),
      worst_case_latency_ms: Keyword.get(opts, :worst_case_latency_ms, 50),
      memory_usage_bytes: Keyword.get(opts, :memory_usage_bytes, nil),
      cpu_intensity: Keyword.get(opts, :cpu_intensity, :medium),
      io_intensity: Keyword.get(opts, :io_intensity, :low),
      network_intensity: Keyword.get(opts, :network_intensity, :none),
      cost_per_invocation: Keyword.get(opts, :cost_per_invocation, nil),
      scaling_characteristics: Keyword.get(opts, :scaling_characteristics, :constant),
      concurrency_safe: Keyword.get(opts, :concurrency_safe, true),
      avg_execution_time_ms: Keyword.get(opts, :avg_execution_time_ms, nil),
      p95_execution_time_ms: Keyword.get(opts, :p95_execution_time_ms, nil),
      p99_execution_time_ms: Keyword.get(opts, :p99_execution_time_ms, nil),
      success_rate: Keyword.get(opts, :success_rate, nil),
      error_rate: Keyword.get(opts, :error_rate, nil)
    }
  end

  @doc """
  Updates performance metrics from telemetry data.
  """
  @spec update_metrics(t(), keyword()) :: t()
  @doc """
  Updates metrics given metrics.

    iex> Prismatic.IR.BEAM.Constraints.update_metrics(match_1, arg_1)
    {:ok, updated}

    iex> Prismatic.IR.BEAM.Constraints.update_metrics(match_2, arg_2)
    {:ok, updated}

    iex> Prismatic.IR.BEAM.Constraints.update_metrics(match_3, arg_3)
    {:ok, updated}
  """
  def update_metrics(%__MODULE__{} = profile, metrics) do
    %{profile |
      avg_execution_time_ms: Keyword.get(metrics, :avg_execution_time_ms, profile.avg_execution_time_ms),
      p95_execution_time_ms: Keyword.get(metrics, :p95_execution_time_ms, profile.p95_execution_time_ms),
      p99_execution_time_ms: Keyword.get(metrics, :p99_execution_time_ms, profile.p99_execution_time_ms),
      success_rate: Keyword.get(metrics, :success_rate, profile.success_rate),
      error_rate: Keyword.get(metrics, :error_rate, profile.error_rate)
    }
  end
end

defmodule Prismatic.IR.BEAM.Constraints do
  @moduledoc """
  Runtime constraints for capability functions.

  Describes runtime requirements, limitations, and safety constraints
  for functions extracted via BEAM introspection.
  """

  @typedoc """
  Constraints structure.
  """
  @type t :: %__MODULE__{
    # Network requirements
    requires_network?: boolean(),
    network_timeout_ms: non_neg_integer() | nil,
    allowed_hosts: [String.t()] | nil,

    # Authentication/Authorization
    requires_auth?: boolean(),
    auth_scopes: [String.t()],
    privilege_level: privilege_level(),

    # Safety constraints
    dangerous?: boolean(),
    destructive?: boolean(),
    reversible?: boolean(),

    # Resource constraints
    max_memory_mb: non_neg_integer() | nil,
    max_execution_time_ms: non_neg_integer() | nil,
    max_concurrent_calls: non_neg_integer() | nil,

    # Dependencies
    required_services: [String.t()],
    required_config: [String.t()],
    required_env_vars: [String.t()],

    # Execution context
    supervisor_required?: boolean(),
    transaction_required?: boolean(),
    atomic_operation?: boolean()
  }

  @typedoc """
  Privilege levels for operations.
  """
  @type privilege_level ::
    :public |        # No special privileges required
    :authenticated | # Requires authentication
    :admin |         # Requires admin privileges
    :system |        # System-level operation
    :dangerous       # Dangerous operation requiring special approval

  defstruct [
    :requires_network?,
    :network_timeout_ms,
    :allowed_hosts,
    :requires_auth?,
    :auth_scopes,
    :privilege_level,
    :dangerous?,
    :destructive?,
    :reversible?,
    :max_memory_mb,
    :max_execution_time_ms,
    :max_concurrent_calls,
    :required_services,
    :required_config,
    :required_env_vars,
    :supervisor_required?,
    :transaction_required?,
    :atomic_operation?
  ]

  @doc """
  Creates new constraints with defaults.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      requires_network?: Keyword.get(opts, :requires_network?, false),
      network_timeout_ms: Keyword.get(opts, :network_timeout_ms, nil),
      allowed_hosts: Keyword.get(opts, :allowed_hosts, nil),
      requires_auth?: Keyword.get(opts, :requires_auth?, false),
      auth_scopes: Keyword.get(opts, :auth_scopes, []),
      privilege_level: Keyword.get(opts, :privilege_level, :public),
      dangerous?: Keyword.get(opts, :dangerous?, false),
      destructive?: Keyword.get(opts, :destructive?, false),
      reversible?: Keyword.get(opts, :reversible?, true),
      max_memory_mb: Keyword.get(opts, :max_memory_mb, nil),
      max_execution_time_ms: Keyword.get(opts, :max_execution_time_ms, nil),
      max_concurrent_calls: Keyword.get(opts, :max_concurrent_calls, nil),
      required_services: Keyword.get(opts, :required_services, []),
      required_config: Keyword.get(opts, :required_config, []),
      required_env_vars: Keyword.get(opts, :required_env_vars, []),
      supervisor_required?: Keyword.get(opts, :supervisor_required?, false),
      transaction_required?: Keyword.get(opts, :transaction_required?, false),
      atomic_operation?: Keyword.get(opts, :atomic_operation?, false)
    }
  end

  @doc """
  Checks if constraints allow execution in current context.
  """
  @spec allows_execution?(t(), keyword()) :: boolean()
  def allows_execution?(%__MODULE__{} = constraints, context \\ []) do
    network_ok?(constraints, context) and
    auth_ok?(constraints, context) and
    resources_ok?(constraints, context) and
    dependencies_ok?(constraints, context)
  end

  # Private constraint checking functions

  defp network_ok?(%{requires_network?: false}, _), do: true
  defp network_ok?(%{requires_network?: true}, context) do
    Keyword.get(context, :network_available, false)
  end

  defp auth_ok?(%{requires_auth?: false}, _), do: true
  defp auth_ok?(%{requires_auth?: true, privilege_level: level}, context) do
    user_level = Keyword.get(context, :privilege_level, :public)
    privilege_sufficient?(user_level, level)
  end

  defp resources_ok?(%{max_memory_mb: nil, max_execution_time_ms: nil}, _), do: true
  defp resources_ok?(constraints, context) do
    memory_ok?(constraints, context) and timeout_ok?(constraints, context)
  end

  defp dependencies_ok?(%{required_services: []}, _), do: true
  defp dependencies_ok?(%{required_services: services}, context) do
    available_services = Keyword.get(context, :available_services, [])
    Enum.all?(services, &(&1 in available_services))
  end

  defp memory_ok?(%{max_memory_mb: nil}, _), do: true
  defp memory_ok?(%{max_memory_mb: max_mb}, context) do
    available_mb = Keyword.get(context, :available_memory_mb, 0)
    available_mb >= max_mb
  end

  defp timeout_ok?(%{max_execution_time_ms: nil}, _), do: true
  defp timeout_ok?(%{max_execution_time_ms: max_ms}, context) do
    allowed_ms = Keyword.get(context, :max_allowed_time_ms, :infinity)
    allowed_ms == :infinity or allowed_ms >= max_ms
  end

  defp privilege_sufficient?(:dangerous, :dangerous), do: true
  defp privilege_sufficient?(:system, level) when level in [:system, :admin, :authenticated, :public], do: true
  defp privilege_sufficient?(:admin, level) when level in [:admin, :authenticated, :public], do: true
  defp privilege_sufficient?(:authenticated, level) when level in [:authenticated, :public], do: true
  defp privilege_sufficient?(:public, :public), do: true
  defp privilege_sufficient?(_, _), do: false
end
