defmodule PrismaticKernel.ADR.Manager do
  @moduledoc """
  ADR (Architecture Decision Record) Manager for the Prismatic Self-Healing Kernel.

  This GenServer manages Architecture Decision Records, providing functionality
  to create, update, and track ADRs automatically based on kernel operations
  and decisions. It integrates with the decision engine and maintains a
  comprehensive record of architectural decisions.

  ## Responsibilities

  - Create ADR documents automatically from kernel operations
  - Manage ADR lifecycle and status transitions
  - Track relationships between ADRs and operations
  - Provide ADR search and retrieval functionality
  - Generate ADR reports and analytics
  - Integrate with external ADR storage systems

  ## ADR Structure

  Each ADR contains:
  - **Context**: The situation that led to the decision
  - **Decision**: The architectural decision made
  - **Consequences**: The expected outcomes and trade-offs
  - **Alternatives**: Other options that were considered
  - **Status**: Current status (proposed, accepted, superseded, etc.)

  ## Configuration

      config :prismatic_kernel, PrismaticKernel.ADR.Manager,
        storage_backend: :filesystem,
        adr_directory: "docs/adr",
        auto_numbering: true

  """

  use GenServer
  require Logger

  @type adr_status :: :proposed | :accepted | :superseded | :deprecated | :rejected
  @type adr_record :: %{
    id: String.t(),
    number: non_neg_integer(),
    title: String.t(),
    status: adr_status(),
    context: String.t(),
    decision: String.t(),
    consequences: String.t(),
    alternatives: String.t(),
    created_at: DateTime.t(),
    updated_at: DateTime.t(),
    author: String.t(),
    operation_id: String.t() | nil,
    supersedes: [String.t()],
    superseded_by: String.t() | nil
  }

  defstruct [
    :adr_records,
    :next_number,
    :storage_backend
  ]

  @type t :: %__MODULE__{
    adr_records: map(),
    next_number: non_neg_integer(),
    storage_backend: atom()
  }

  ## Public API

  @doc """
  Starts the ADR Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Creates an ADR from a kernel operation.
  """
  @spec create_adr(String.t(), map(), map()) :: :ok
  def create_adr(operation_id, context, result) do
    GenServer.cast(__MODULE__, {:create_adr, operation_id, context, result})
  end

  @doc """
  Gets an ADR by ID.
  """
  @spec get_adr(String.t()) :: {:ok, adr_record()} | {:error, :not_found}
  def get_adr(adr_id) do
    GenServer.call(__MODULE__, {:get_adr, adr_id}, 30_000)
  end

  @doc """
  Lists all ADRs with optional filtering.
  """
  @spec list_adrs(keyword()) :: [adr_record()]
  def list_adrs(opts \\ []) do
    GenServer.call(__MODULE__, {:list_adrs, opts}, 30_000)
  end

  @doc """
  Updates an ADR status.
  """
  @spec update_adr_status(String.t(), adr_status()) :: :ok | {:error, term()}
  def update_adr_status(adr_id, new_status) do
    GenServer.call(__MODULE__, {:update_adr_status, adr_id, new_status}, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PrismaticKernel ADR Manager")

    storage_backend = Keyword.get(opts, :storage_backend, :filesystem)

    state = %__MODULE__{
      adr_records: %{},
      next_number: 1,
      storage_backend: storage_backend
    }

    # Load existing ADRs
    {:ok, loaded_state} = load_existing_adrs(state)
    Logger.info("ADR Manager started with #{map_size(loaded_state.adr_records)} existing ADRs")
    {:ok, loaded_state}
  end

  @impl true
  def handle_cast({:create_adr, operation_id, context, result}, state) do
    Logger.info("Creating ADR for operation #{operation_id}")

    adr = generate_adr_from_operation(operation_id, context, result, state)

    # Add to state
    new_records = Map.put(state.adr_records, adr.id, adr)
    new_state = %{state |
      adr_records: new_records,
      next_number: state.next_number + 1
    }

    # Persist ADR
    persist_adr(adr, state.storage_backend)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_kernel, :adr, :created],
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)},
      %{
        adr_id: adr.id,
        operation_id: operation_id,
        status: adr.status
      }
    )

    # Notify kernel core
    send(PrismaticKernel.Core.Kernel, {:operation_step_completed, operation_id, {:adr_created, %{success: true, adr_id: adr.id}}})

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_adr, adr_id}, _from, state) do
    case Map.get(state.adr_records, adr_id) do
      nil -> {:reply, {:error, :not_found}, state}
      adr -> {:reply, {:ok, adr}, state}
    end
  end

  @impl true
  def handle_call({:list_adrs, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    status_filter = Keyword.get(opts, :status)

    adrs =
      state.adr_records
      |> Map.values()
      |> filter_by_status(status_filter)
      |> Enum.sort_by(& &1.number, :desc)
      |> Enum.take(limit)

    {:reply, adrs, state}
  end

  @impl true
  def handle_call({:update_adr_status, adr_id, new_status}, _from, state) do
    case Map.get(state.adr_records, adr_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      adr ->
        updated_adr = %{adr |
          status: new_status,
          updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_records = Map.put(state.adr_records, adr_id, updated_adr)
        new_state = %{state | adr_records: new_records}

        # Persist updated ADR
        persist_adr(updated_adr, state.storage_backend)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_kernel, :adr, :status_updated],
          %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)},
          %{
            adr_id: adr_id,
            old_status: adr.status,
            new_status: new_status
          }
        )

        {:reply, :ok, new_state}
    end
  end

  ## Private Functions

  defp generate_adr_from_operation(operation_id, context, result, state) do
    adr_id = generate_adr_id(state.next_number)

    %{
      id: adr_id,
      number: state.next_number,
      title: generate_adr_title(context),
      status: :accepted,  # Auto-generated ADRs are accepted by default
      context: generate_context_section(context),
      decision: generate_decision_section(context, result),
      consequences: generate_consequences_section(context, result),
      alternatives: generate_alternatives_section(context),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      author: "PrismaticKernel",
      operation_id: operation_id,
      supersedes: [],
      superseded_by: nil
    }
  end

  defp generate_adr_title(context) do
    case context.operation_type do
      "healing" -> "Auto-healing: #{context.issue_type}"
      "build_fix" -> "Build Fix: #{context.issue_type}"
      "test_fix" -> "Test Fix: #{context.issue_type}"
      _ -> "Kernel Operation: #{context.operation_type}"
    end
  end

  defp generate_context_section(context) do
    """
    ## Context

    The Prismatic Self-Healing Kernel detected issues requiring intervention:

    - **Operation Type**: #{context.operation_type}
    - **Issue Type**: #{context.issue_type || "Unknown"}
    - **Mode**: #{context.mode}
    - **Started At**: #{context.started_at}

    ### Diagnostic Results

    #{format_diagnostic_results(context.diagnostic_results)}

    ### Proposed Solution

    #{format_proposed_solution(context.proposed_solution)}
    """
  end

  defp generate_decision_section(context, result) do
    """
    ## Decision

    The kernel decided to #{if result.success, do: "successfully apply", else: "attempt"} the following solution:

    ### Implementation Steps

    #{format_implementation_steps(context.implementation_steps)}

    ### Outcome

    - **Success**: #{result.success}
    - **Duration**: #{Map.get(result, :duration_ms, 0)}ms
    #{if result.success do
      "- **Changes Applied**: #{Map.get(result, :changes_count, 0)} files modified"
    else
      "- **Error**: #{Map.get(result, :error, "Unknown error")}"
    end}
    """
  end

  defp generate_consequences_section(_context, result) do
    """
    ## Consequences

    ### Positive Outcomes

    #{if result.success do
      """
      - System health improved through automated intervention
      - Issues resolved without manual intervention
      - Operational continuity maintained
      """
    else
      """
      - Issue identification and analysis completed
      - Rollback procedures validated
      - Learning opportunity for future improvements
      """
    end}

    ### Potential Risks

    - Automated changes may introduce unforeseen side effects
    - System complexity increased through self-modification
    - Dependency on kernel decision-making algorithms

    ### Monitoring

    - System health metrics should be monitored post-change
    - Test coverage should be maintained or improved
    - Performance impact should be assessed
    """
  end

  defp generate_alternatives_section(context) do
    """
    ## Alternatives Considered

    1. **Manual Intervention**: Require human operator to diagnose and fix issues
       - Pros: Human oversight, careful analysis
       - Cons: Slower response time, requires availability

    2. **Ignore Issues**: Leave issues unresolved
       - Pros: No risk of automated changes
       - Cons: System degradation, potential failures

    3. **Escalation**: Forward to external monitoring systems
       - Pros: Specialized tools, human expertise
       - Cons: Dependency on external systems, slower response

    The kernel chose automated intervention in #{context.mode} mode based on:
    - Issue severity and confidence levels
    - Historical success rates
    - Current operational mode settings
    """
  end

  defp format_diagnostic_results(diagnostic_results) when is_list(diagnostic_results) do
    diagnostic_results
    |> Enum.map(fn result ->
      "- **#{result.diagnostic_type}**: #{result.status} (score: #{result.score})"
    end)
    |> Enum.join("\n")
  end

  defp format_diagnostic_results(_), do: "No diagnostic results available"

  defp format_proposed_solution(nil), do: "No specific solution proposed"
  defp format_proposed_solution(solution) when is_map(solution) do
    solution
    |> Enum.map(fn {key, value} -> "- **#{key}**: #{inspect(value)}" end)
    |> Enum.join("\n")
  end

  defp format_implementation_steps(nil), do: "No implementation steps recorded"
  defp format_implementation_steps(steps) when is_list(steps) do
    steps
    |> Enum.map(fn step ->
      "#{step.step}. **#{step.action}**: #{step.description}"
    end)
    |> Enum.join("\n")
  end

  defp load_existing_adrs(state) do
    # In a real implementation, this would load from the configured storage backend
    {:ok, state}
  end

  defp persist_adr(adr, storage_backend) do
    case storage_backend do
      :filesystem ->
        persist_adr_to_filesystem(adr)
      :database ->
        persist_adr_to_database(adr)
      _ ->
        Logger.warning("Unknown storage backend: #{storage_backend}")
        :ok
    end
  end

  defp persist_adr_to_filesystem(adr) do
    adr_dir = adr_directory()
    File.mkdir_p!(adr_dir)

    filename = "#{String.pad_leading(to_string(adr.number), 4, "0")}-#{slugify(adr.title)}.md"
    file_path = Path.join(adr_dir, filename)

    content = generate_adr_markdown(adr)
    File.write!(file_path, content)

    Logger.debug("ADR persisted to #{file_path}")
    :ok
  end

  defp persist_adr_to_database(_adr) do
    # In a real implementation, this would save to database
    :ok
  end

  defp generate_adr_markdown(adr) do
    """
    # #{adr.number}. #{adr.title}

    **Status**: #{adr.status}
    **Date**: #{DateTime.to_date(adr.created_at)}
    **Author**: #{adr.author}
    #{if adr.operation_id, do: "**Operation ID**: #{adr.operation_id}", else: ""}

    #{adr.context}

    #{adr.decision}

    #{adr.consequences}

    #{adr.alternatives}

    ---

    *This ADR was automatically generated by the Prismatic Self-Healing Kernel.*
    """
  end

  defp filter_by_status(adrs, nil), do: adrs
  defp filter_by_status(adrs, status) do
    Enum.filter(adrs, &(&1.status == status))
  end

  defp generate_adr_id(number) do
    "ADR-#{String.pad_leading(to_string(number), 4, "0")}"
  end

  defp slugify(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end

  defp adr_directory do
    Application.get_env(:prismatic_kernel, :adr_directory, "docs/adr")
  end
end
