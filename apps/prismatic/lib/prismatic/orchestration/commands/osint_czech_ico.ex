defmodule Prismatic.Orchestration.Commands.OSINTCzechICO do
  @moduledoc """
  Czech IČO network investigation command.

  Orchestrates multi-agent OSINT investigation for Czech business entities
  via IČO (Identification Number).

  ## Command Flow

  1. Validate IČO parameter
  2. Create investigation case
  3. Initialize epistemic run
  4. Coordinate via MCP blackboard
  5. Execute agent society:
     - czech-business-intelligence-specialist (OSINT collection)
     - risk-intelligence-commander (Risk analysis)
     - identity-intelligence-commander (Identity verification)
  6. Collect IRResults as artifacts
  7. Synthesize final EpistemicReport

  ## Usage

      {:ok, result} = OSINTCzechICO.execute(%{
        ico: "12345678",
        depth: 2,
        priority: :high
      })

  ## Agents Used

  - `czech-business-intelligence-specialist` - Business registry, court cases, executors
  - `risk-intelligence-commander` - Risk assessment and scoring
  - `identity-intelligence-commander` - Identity correlation
  """

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator

  require Logger

  @doc """
  Execute Czech IČO network investigation.

  Returns `{:ok, job_details}` with job_id for status tracking.
  """
  @spec execute(term()) :: term()
  def execute(params) do
    with {:ok, validated_params} <- validate_params(params),
         {:ok, case_record} <- create_investigation_case(validated_params),
         {:ok, run} <- start_epistemic_run(case_record),
         {:ok, _coordinator_pid} <- start_run_coordinator(run, validated_params) do
      {:ok,
       %{
         job_id: run.id,
         session_id: case_record.id,
         status: "pending",
         command: "osint_czech_ico_network",
         parameters: validated_params
       }}
    end
  end

  @spec validate_params(term()) :: :ok | {:error, term()}
  def validate_params(params) do
    ico = params[:ico] || params["ico"]
    depth = params[:depth] || params["depth"] || 1
    priority = params[:priority] || params["priority"] || :normal

    cond do
      is_nil(ico) ->
        {:error, :missing_ico}

      not valid_ico?(ico) ->
        {:error, :invalid_ico}

      depth < 1 or depth > 5 ->
        {:error, :invalid_depth}

      true ->
        {:ok,
         %{
           ico: String.trim(to_string(ico)),
           depth: depth,
           priority: priority
         }}
    end
  end

  ## Private Functions

  # Validate Czech IČO format (8 digits)
  defp valid_ico?(ico) when is_binary(ico) do
    String.match?(ico, ~r/^\d{8}$/)
  end

  defp valid_ico?(ico) when is_integer(ico) do
    ico >= 10_000_000 and ico <= 99_999_999
  end

  defp valid_ico?(_), do: false

  # Create investigation case for IČO
  defp create_investigation_case(params) do
    case_params = %{
      identifier: params.ico,
      identifier_type: :ico,
      priority: params.priority,
      metadata: %{
        command: "osint_czech_ico_network",
        depth: params.depth,
        api_version: "v1"
      },
      tags: ["osint", "czech-business", "ico-network"]
    }

    Logger.info("[OSINTCzechICO] Creating investigation case for IČO: #{params.ico}")

    Investigations.create_case(case_params)
  end

  # Start epistemic run for investigation
  defp start_epistemic_run(case_record) do
    Logger.info("[OSINTCzechICO] Starting epistemic run for case: #{case_record.id}")

    Investigations.start_epistemic_run(case_record)
  end

  # Start RunCoordinator GenServer for orchestration
  defp start_run_coordinator(run, params) do
    coordinator_opts = [
      run_id: run.id,
      command: "osint_czech_ico_network",
      agents: select_agents(params),
      mcp_enabled: true,
      blackboard_key: "epistemic_run:#{run.id}",
      execution_strategy: :parallel_with_dependencies
    ]

    Logger.info("[OSINTCzechICO] Starting RunCoordinator for run: #{run.id}")

    # RunCoordinator will handle full orchestration via MCP
    case RunCoordinator.start_link(coordinator_opts) do
      {:ok, pid} ->
        Logger.info("[OSINTCzechICO] RunCoordinator started: #{inspect(pid)}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.warning("[OSINTCzechICO] RunCoordinator already running: #{inspect(pid)}")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[OSINTCzechICO] Failed to start RunCoordinator: #{inspect(reason)}")
        error
    end
  end

  # Select agents based on investigation parameters
  defp select_agents(params) do
    base_agents = [
      %{
        agent_id: "czech-business-intelligence-specialist",
        phase: :osint_collection,
        priority: :high,
        config: %{
          ico: params.ico,
          sources: [:ares, :justice, :isir, :court_cases, :executors],
          depth: params.depth
        }
      }
    ]

    analysis_agents = [
      %{
        agent_id: "risk-intelligence-commander",
        phase: :ir_analysis,
        priority: :high,
        config: %{
          assessment_type: :business_risk,
          factors: [:financial, :legal, :operational]
        }
      },
      %{
        agent_id: "identity-intelligence-commander",
        phase: :ir_analysis,
        priority: :medium,
        config: %{
          correlation_type: :business_network,
          graph_depth: params.depth
        }
      }
    ]

    base_agents ++ analysis_agents
  end
end
