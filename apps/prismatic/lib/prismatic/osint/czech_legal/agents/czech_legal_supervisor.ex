defmodule Prismatic.OSINT.CzechLegal.Supervisor do
  @moduledoc """
  Supervisor for Czech legal OSINT agents.

  Manages lifecycle of specialized Czech Republic legal intelligence agents,
  providing fault-tolerant orchestration of legal data collection, processing,
  and risk assessment for the Prismatic OSINT platform.

  ## Supervised Agents

  - **ExecutorsAgent** - Enforcement proceedings (insolvency, debt collection)
  - **CourtCasesAgent** - Court case searches (justice.cz integration)
  - **AggregatorAgent** - Data normalization and legal risk scoring

  ## Supervision Strategy

  Strategy: `:one_for_one` (isolated failures)

  Each agent runs independently and failures are isolated. If one agent crashes,
  the supervisor restarts only that agent without affecting the others.

  ## Usage

      # Start the supervisor
      {:ok, pid} = Prismatic.OSINT.CzechLegal.Supervisor.start_link([])

      # Check agent health
      Prismatic.OSINT.CzechLegal.Supervisor.health_check()

  ## Supervision Tree

  ```
  CzechLegalSupervisor (one_for_one)
  ├── ExecutorsAgent (GenServer)
  ├── CourtCasesAgent (GenServer)
  └── AggregatorAgent (GenServer)
  ```

  ## Examples

      iex> # Czech legal intelligence domain taxonomy
      iex> czech_legal_domains = %{
      iex>   enforcement: %{
      iex>     description: "Enforcement proceedings and debt collection",
      iex>     sources: ["isir.justice.cz", "executors.cz", "enforcement-databases"],
      iex>     data_types: ["proceedings", "debtors", "assets", "restrictions"],
      iex>     agent: "ExecutorsAgent",
      iex>     typical_queries: ["IČO lookups", "debtor searches", "asset discovery"]
      iex>   },
      iex>   court_cases: %{
      iex>     description: "Court case proceedings and judgments",
      iex>     sources: ["justice.cz", "court-registers", "public-hearings"],
      iex>     data_types: ["civil_cases", "commercial_cases", "criminal_cases", "administrative"],
      iex>     agent: "CourtCasesAgent",
      iex>     typical_queries: ["company litigation", "criminal records", "bankruptcy filings"]
      iex>   },
      iex>   business_registry: %{
      iex>     description: "Business registration and corporate records",
      iex>     sources: ["or.justice.cz", "ares.gov.cz", "rzp.cz"],
      iex>     data_types: ["company_data", "ownership", "financial_statements", "changes"],
      iex>     agent: "AggregatorAgent",
      iex>     typical_queries: ["ownership chains", "financial health", "regulatory compliance"]
      iex>   }
      iex> }
      iex> czech_legal_domains.enforcement.agent
      "ExecutorsAgent"

      iex> # Supervision strategy patterns
      iex> supervision_strategies = %{
      iex>   one_for_one: %{
      iex>     description: "Restart only failed child",
      iex>     use_case: "Independent agents with isolated responsibilities",
      iex>     failure_isolation: "excellent",
      iex>     resource_efficiency: "high",
      iex>     complexity: "low"
      iex>   },
      iex>   one_for_all: %{
      iex>     description: "Restart all children when one fails",
      iex>     use_case: "Highly coupled dependent agents",
      iex>     failure_isolation: "poor",
      iex>     resource_efficiency: "low",
      iex>     complexity: "medium"
      iex>   },
      iex>   rest_for_one: %{
      iex>     description: "Restart failed child and all children started after it",
      iex>     use_case: "Chain of dependent agents",
      iex>     failure_isolation: "moderate",
      iex>     resource_efficiency: "medium",
      iex>     complexity: "high"
      iex>   }
      iex> }
      iex> supervision_strategies.one_for_one.failure_isolation
      "excellent"

      iex> # Agent health monitoring patterns
      iex> health_monitoring = %{
      iex>   health_check_frequency: "on_demand",
      iex>   health_indicators: %{
      iex>     process_status: ["alive", "responsive", "memory_usage"],
      iex>     functional_status: ["api_connectivity", "data_freshness", "error_rate"],
      iex>     performance_metrics: ["response_time", "throughput", "queue_depth"]
      iex>   },
      iex>   status_levels: %{
      iex>     healthy: %{description: "All systems operational", color: "green"},
      iex>     degraded: %{description: "Partial functionality", color: "yellow"},
      iex>     unhealthy: %{description: "Major issues detected", color: "red"},
      iex>     critical: %{description: "Complete failure", color: "black"}
      iex>   }
      iex> }
      iex> health_monitoring.status_levels.healthy.color
      "green"

      iex> # Agent restart policy configuration
      iex> restart_policies = %{
      iex>   restart_intensity: %{
      iex>     max_restarts: 3,
      iex>     max_seconds: 5,
      iex>     description: "Maximum 3 restarts within 5 seconds before giving up"
      iex>   },
      iex>   restart_types: %{
      iex>     permanent: %{
      iex>       description: "Always restart on termination",
      iex>       use_case: "Critical services that must never stop",
      iex>       example: "ExecutorsAgent, CourtCasesAgent"
      iex>     },
      iex>     temporary: %{
      iex>       description: "Never restart",
      iex>       use_case: "One-time tasks or optional services",
      iex>       example: "Data migration tasks"
      iex>     },
      iex>     transient: %{
      iex>       description: "Restart only on abnormal termination",
      iex>       use_case: "Workers that may complete normally",
      iex>       example: "Batch processing jobs"
      iex>     }
      iex>   }
      iex> }
      iex> restart_policies.restart_intensity.max_restarts
      3

      iex> # Czech legal data source integration
      iex> data_source_integration = %{
      iex>   isir_justice: %{
      iex>     full_name: "Insolvenční rejstřík",
      iex>     description: "Czech Republic insolvency register",
      iex>     url: "https://isir.justice.cz",
      iex>     data_types: ["insolvency_proceedings", "trustees", "creditors"],
      iex>     access_method: "web_scraping",
      iex>     rate_limits: "strict",
      iex>     agent_handler: "ExecutorsAgent"
      iex>   },
      iex>   or_justice: %{
      iex>     full_name: "Obchodní rejstřík",
      iex>     description: "Czech Republic commercial register",
      iex>     url: "https://or.justice.cz",
      iex>     data_types: ["company_records", "ownership", "financial_statements"],
      iex>     access_method: "structured_search",
      iex>     rate_limits: "moderate",
      iex>     agent_handler: "AggregatorAgent"
      iex>   },
      iex>   justice_cz: %{
      iex>     full_name: "Ministerstvo spravedlnosti",
      iex>     description: "Czech Republic Ministry of Justice portal",
      iex>     url: "https://justice.cz",
      iex>     data_types: ["court_decisions", "proceedings", "legal_notices"],
      iex>     access_method: "api_and_scraping",
      iex>     rate_limits: "variable",
      iex>     agent_handler: "CourtCasesAgent"
      iex>   }
      iex> }
      iex> data_source_integration.isir_justice.agent_handler
      "ExecutorsAgent"

      iex> # Agent error handling patterns
      iex> error_handling = %{
      iex>   timeout_handling: %{
      iex>     api_timeout_ms: 30000,
      iex>     scraping_timeout_ms: 60000,
      iex>     health_check_timeout_ms: 5000,
      iex>     retry_strategy: "exponential_backoff"
      iex>   },
      iex>   circuit_breaker: %{
      iex>     failure_threshold: 5,
      iex>     reset_timeout_ms: 300000,  # 5 minutes
      iex>     half_open_max_calls: 3
      iex>   },
      iex>   error_categories: %{
      iex>     network_errors: ["timeout", "connection_refused", "dns_resolution"],
      iex>     api_errors: ["rate_limit", "authentication", "invalid_request"],
      iex>     data_errors: ["parsing_failed", "validation_failed", "empty_response"]
      iex>   }
      iex> }
      iex> error_handling.circuit_breaker.failure_threshold
      5

      iex> # Legal intelligence use cases
      iex> intelligence_use_cases = %{
      iex>   due_diligence: %{
      iex>     description: "Pre-transaction risk assessment",
      iex>     required_agents: ["ExecutorsAgent", "CourtCasesAgent", "AggregatorAgent"],
      iex>     typical_queries: ["litigation_history", "insolvency_risk", "ownership_verification"],
      iex>     priority: "high",
      iex>     sla_minutes: 30
      iex>   },
      iex>   compliance_monitoring: %{
      iex>     description: "Ongoing regulatory compliance tracking",
      iex>     required_agents: ["CourtCasesAgent", "AggregatorAgent"],
      iex>     typical_queries: ["regulatory_violations", "license_status", "sanctions_screening"],
      iex>     priority: "medium",
      iex>     sla_minutes: 120
      iex>   },
      iex>   debt_collection: %{
      iex>     description: "Debtor asset discovery and enforcement",
      iex>     required_agents: ["ExecutorsAgent"],
      iex>     typical_queries: ["asset_discovery", "enforcement_history", "payment_capacity"],
      iex>     priority: "high",
      iex>     sla_minutes: 15
      iex>   }
      iex> }
      iex> intelligence_use_cases.due_diligence.sla_minutes
      30

      iex> # Performance metrics and SLA monitoring
      iex> performance_monitoring = %{
      iex>   response_times: %{
      iex>     executors_agent: %{p50: 2500, p95: 8000, p99: 15000},   # milliseconds
      iex>     court_cases_agent: %{p50: 3500, p95: 12000, p99: 25000},
      iex>     aggregator_agent: %{p50: 1500, p95: 5000, p99: 10000}
      iex>   },
      iex>   throughput: %{
      iex>     queries_per_minute: 45,
      iex>     successful_queries_rate: 0.94,
      iex>     error_rate: 0.06
      iex>   },
      iex>   resource_utilization: %{
      iex>     cpu_percentage: 25,
      iex>     memory_mb: 180,
      iex>     network_mbps: 12
      iex>   }
      iex> }
      iex> performance_monitoring.throughput.successful_queries_rate
      0.94

      iex> # Data quality and enrichment patterns
      iex> data_quality = %{
      iex>   enrichment_pipeline: %{
      iex>     stages: ["collection", "normalization", "validation", "scoring", "correlation"],
      iex>     quality_gates: ["completeness_check", "accuracy_validation", "freshness_verification"],
      iex>     output_formats: ["structured_json", "risk_scores", "confidence_metrics"]
      iex>   },
      iex>   confidence_scoring: %{
      iex>     data_source_weights: %{
      iex>       "official_registry" => 1.0,
      iex>       "government_database" => 0.95,
      iex>       "commercial_provider" => 0.8,
      iex>       "web_scraping" => 0.6
      iex>     }
      iex>   },
      iex>   data_freshness: %{
      iex>     real_time: "< 1 hour",
      iex>     fresh: "< 24 hours",
      iex>     recent: "< 7 days",
      iex>     stale: "> 7 days"
      iex>   }
      iex> }
      iex> data_quality.confidence_scoring.data_source_weights["official_registry"]
      1.0
  """

  use Supervisor
  require Logger

  alias Prismatic.OSINT.CzechLegal.Agents.{
    ExecutorsAgent,
    CourtCasesAgent,
    AggregatorAgent
  }

  @doc """
  Start the Czech legal OSINT agents supervisor.

  ## Options

  - Standard Supervisor options

  ## Examples

      {:ok, pid} = Prismatic.OSINT.CzechLegal.Supervisor.start_link([])
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check health of all supervised agents.

  ## Returns

  - `{:ok, health_status}` - Map of agent health statuses
  - `{:error, reason}` - Health check failed

  ## Example

      alias Prismatic.OSINT.CzechLegal.Supervisor
      Supervisor.health_check()
      # => {:ok, %{overall_status: :healthy, agents: %{executors: ..., court_cases: ...}}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    health_checks = %{
      executors: safe_health_check(ExecutorsAgent),
      court_cases: safe_health_check(CourtCasesAgent),
      aggregator: safe_health_check(AggregatorAgent)
    }

    overall_healthy =
      health_checks
      |> Map.values()
      |> Enum.all?(fn
        {:ok, %{status: :healthy}} -> true
        _ -> false
      end)

    status = %{
      overall_status: if(overall_healthy, do: :healthy, else: :degraded),
      agents: health_checks,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, status}
  end

  @doc """
  List all supervised agent processes.

  ## Returns

  - List of {module, pid, type, modules} tuples

  ## Example

      alias Prismatic.OSINT.CzechLegal.Supervisor
      Supervisor.list_agents()
      # => [{ExecutorsAgent, #PID<0.123.0>, :worker, [ExecutorsAgent]}, ...]
  """
  @spec list_agents() :: list()
  def list_agents do
    Supervisor.which_children(__MODULE__)
  end

  @doc """
  Count running agents.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Supervisor
      Supervisor.count_agents()
      # => 3
  """
  @spec count_agents() :: non_neg_integer()
  def count_agents do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  # Supervisor Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Czech Legal OSINT Supervisor")

    children = [
      # Executors Agent - enforcement proceedings
      {ExecutorsAgent, [name: ExecutorsAgent]},

      # Court Cases Agent - justice.cz searches
      {CourtCasesAgent, [name: CourtCasesAgent]},

      # Aggregator Agent - data normalization and risk scoring
      {AggregatorAgent, [name: AggregatorAgent]}
    ]

    # one_for_one strategy: if a child process terminates, only that process is restarted
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  # Private Functions

  defp safe_health_check(agent_module) do
    try do
      agent_module.health_check()
    catch
      :exit, reason ->
        {:error, {:agent_not_responding, reason}}

      kind, reason ->
        {:error, {kind, reason}}
    end
  end
end
