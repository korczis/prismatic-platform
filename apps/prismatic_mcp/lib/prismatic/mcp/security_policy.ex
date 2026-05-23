defmodule Prismatic.MCP.SecurityPolicy do
  @moduledoc """
  Enhanced security policy for MCP tool taxonomy.

  Provides comprehensive security controls including:
  - Environment-based access control
  - Tool risk classification
  - Graduated authorization scopes
  - Audit requirements by tool class

  ## Security Scopes

  ### Foundation Compatibility
  - `mcp:read` - Read-only operations (Foundation compatibility)
  - `mcp:exec` - Execution operations (Foundation compatibility)

  ### Taxonomy Scopes
  - `mcp:observe` - Monitoring, introspection, health checks
  - `mcp:search` - Discovery, querying, pattern matching
  - `mcp:memory` - State management, persistence operations
  - `mcp:verify` - Validation, testing, quality assurance
  - `mcp:operate` - Coordination, orchestration, workflow management
  - `mcp:reason` - Analysis, inference, decision making

  ### Administrative Scopes
  - `mcp:admin` - Administrative operations, system control
  - `mcp:dangerous` - High-risk operations requiring explicit approval

  ## Environment Controls

  Tools are subject to environment-based restrictions:

  ### Development Environment
  - All scopes available by default
  - Dangerous operations require explicit flag

  ### Test Environment
  - All scopes available for testing
  - Dangerous operations allowed with flag

  ### Production Environment
  - Only read-only operations by default
  - All mutations require explicit environment approval
  - Dangerous operations blocked completely

  ## Risk Classification

  ### READ_ONLY (Low Risk)
  - No state mutations
  - No file system writes
  - No external command execution
  - Examples: platform.describe, runtime.health

  ### MUTATION (Medium Risk)
  - State modifications allowed
  - File system writes with validation
  - Audited operations
  - Examples: file.write, blackboard.write

  ### DANGEROUS (High Risk)
  - System-level operations
  - Deployment capabilities
  - Network modifications
  - Examples: deploy, system configuration

  ### ADMINISTRATIVE (Critical Risk)
  - User management
  - Permission changes
  - System shutdown/restart
  - Reserved for administrative tools
  """

  alias Prismatic.MCP.ToolSpec

  require Logger

  @type risk_level :: :read_only | :mutation | :dangerous | :administrative
  @type authorization_result :: :allowed | {:denied, String.t()}
  @type security_context :: %{
          auth_token: String.t(),
          scopes: [String.t()],
          environment: atom(),
          caller_ip: String.t() | nil,
          session_id: String.t() | nil
        }

  @scopes %{
    # Foundation compatibility scopes
    "mcp:read" => [
      :platform_info,
      :runtime_health,
      :file_read,
      :search_operations,
      :session_read,
      :blackboard_read,
      :agent_discovery
    ],
    "mcp:exec" => [
      :file_write,
      :file_edit,
      :blackboard_write,
      :compile_operations,
      :test_execution,
      :credo_analysis
    ],

    # Taxonomy-specific scopes
    "mcp:observe" => [
      :runtime_monitor,
      :log_stream,
      :metrics_collect,
      :process_inspect,
      :network_status,
      :dependency_scan
    ],
    "mcp:search" => [
      :code_search,
      :ast_analysis,
      :pattern_find,
      :index_query,
      :git_history,
      :documentation_search
    ],
    "mcp:memory" => [
      :context_store,
      :state_persist,
      :cache_manage,
      :session_checkpoint,
      :vector_storage,
      :blackboard_advanced
    ],
    "mcp:verify" => [
      :test_execute,
      :lint_check,
      :validate_schema,
      :security_scan,
      :performance_benchmark,
      :compliance_check
    ],
    "mcp:operate" => [
      :agent_coordinate,
      :workflow_orchestrate,
      :service_manage,
      :cluster_operations,
      :task_distribution
    ],
    "mcp:reason" => [
      :analyze_code,
      :infer_types,
      :suggest_refactor,
      :optimize_performance,
      :explain_code,
      :predict_impact
    ],

    # Administrative scopes
    "mcp:admin" => [
      :user_management,
      :permission_control,
      :system_configuration,
      :service_control,
      :audit_management
    ],
    "mcp:dangerous" => [
      :deployment_operations,
      :system_restart,
      :data_migration,
      :network_configuration,
      :security_override
    ]
  }

  @environment_policies %{
    dev: %{
      max_risk_level: :dangerous,
      allowed_scopes: :all,
      requires_dangerous_flag: true,
      audit_threshold: :warning
    },
    test: %{
      max_risk_level: :dangerous,
      allowed_scopes: :all,
      # Allow dangerous in test
      requires_dangerous_flag: false,
      audit_threshold: :info
    },
    prod: %{
      max_risk_level: :mutation,
      allowed_scopes: [
        "mcp:read",
        "mcp:observe",
        "mcp:search",
        "mcp:verify",
        "mcp:reason"
      ],
      # Dangerous operations blocked completely
      requires_dangerous_flag: false,
      audit_threshold: :warning
    }
  }

  @doc """
  Authorize tool execution based on security context.
  """
  @spec authorize_tool(ToolSpec.t(), security_context()) :: authorization_result()
  def authorize_tool(%ToolSpec{} = spec, context) do
    with :ok <- check_environment_policy(spec, context),
         :ok <- check_scope_authorization(spec, context),
         :ok <- check_risk_level(spec, context),
         :ok <- check_environment_flags(spec, context) do
      log_authorization_success(spec, context)
      :allowed
    else
      {:error, reason} ->
        log_authorization_failure(spec, context, reason)
        {:denied, reason}
    end
  end

  @doc """
  Classify tool by risk level based on characteristics.
  """
  @spec classify_risk_level(ToolSpec.t()) :: risk_level()
  def classify_risk_level(%ToolSpec{auth_scope: "mcp:admin"}), do: :administrative
  def classify_risk_level(%ToolSpec{dangerous?: true}), do: :dangerous
  def classify_risk_level(%ToolSpec{read_only?: true}), do: :read_only

  def classify_risk_level(%ToolSpec{} = spec) do
    # Check for mutation characteristics
    if spec.read_only? == false or String.contains?(spec.auth_scope, "exec") do
      :mutation
    else
      :read_only
    end
  end

  @doc """
  Check if mutations are allowed in current environment.
  """
  @spec mutations_allowed?(atom()) :: boolean()
  def mutations_allowed?(environment) do
    case environment do
      :dev -> true
      :test -> true
      :prod -> check_env_flag("PRISMATIC_MCP_ALLOW_MUTATIONS")
      _ -> check_env_flag("PRISMATIC_MCP_ALLOW_MUTATIONS")
    end
  end

  @doc """
  Check if dangerous operations are allowed in current environment.
  """
  @spec dangerous_allowed?(atom()) :: boolean()
  def dangerous_allowed?(environment) do
    case environment do
      :dev -> check_env_flag("PRISMATIC_MCP_ALLOW_DANGEROUS")
      # Allow dangerous operations in test
      :test -> true
      # Never allow dangerous in production
      :prod -> false
      _ -> false
    end
  end

  @doc """
  Get environment policy for given environment.
  """
  @spec environment_policy(atom()) :: map() | nil
  def environment_policy(environment) do
    Map.get(@environment_policies, environment)
  end

  @doc """
  Validate security scope and get allowed operations.
  """
  @spec validate_scope(String.t()) :: {:ok, [atom()]} | {:error, String.t()}
  def validate_scope(scope) do
    case Map.get(@scopes, scope) do
      nil -> {:error, "Unknown scope: #{scope}"}
      operations -> {:ok, operations}
    end
  end

  @doc """
  Get all available security scopes.
  """
  @spec available_scopes() :: [String.t()]
  def available_scopes, do: Map.keys(@scopes)

  @doc """
  Calculate security risk score for an operation.
  """
  @spec calculate_risk_score(ToolSpec.t(), map(), security_context()) :: integer()
  def calculate_risk_score(spec, params, context) do
    base_score = risk_level_score(classify_risk_level(spec))

    base_score
    |> adjust_for_environment(context.environment)
    |> adjust_for_parameters(params)
    |> Kernel.+(time_of_day_adjustment())
    |> max(0)
    |> min(100)
  end

  # Private implementation

  defp check_environment_policy(spec, context) do
    policy = environment_policy(context.environment)
    risk_level = classify_risk_level(spec)

    cond do
      policy == nil ->
        {:error, "Unknown environment: #{context.environment}"}

      !risk_level_allowed?(risk_level, policy.max_risk_level) ->
        {:error, "Risk level #{risk_level} not allowed in #{context.environment}"}

      policy.allowed_scopes != :all and spec.auth_scope not in policy.allowed_scopes ->
        {:error, "Scope #{spec.auth_scope} not allowed in #{context.environment}"}

      true ->
        :ok
    end
  end

  defp check_scope_authorization(spec, context) do
    required_scope = spec.auth_scope

    if required_scope in context.scopes do
      :ok
    else
      {:error, "Missing required scope: #{required_scope}"}
    end
  end

  defp check_risk_level(spec, context) do
    risk_level = classify_risk_level(spec)
    environment = context.environment

    case risk_level do
      :read_only ->
        :ok

      :mutation ->
        if mutations_allowed?(environment) do
          :ok
        else
          {:error, "Mutation operations disabled. Set PRISMATIC_MCP_ALLOW_MUTATIONS=true"}
        end

      :dangerous ->
        if dangerous_allowed?(environment) do
          :ok
        else
          {:error, "Dangerous operations disabled or blocked in #{environment}"}
        end

      :administrative ->
        if "mcp:admin" in context.scopes do
          :ok
        else
          {:error, "Administrative scope required for this operation"}
        end
    end
  end

  defp check_environment_flags(_spec, _context) do
    # Additional environment-specific checks can be added here
    # For now, pass through
    :ok
  end

  defp risk_level_allowed?(current, max) do
    levels = [:read_only, :mutation, :dangerous, :administrative]
    current_index = Enum.find_index(levels, &(&1 == current))
    max_index = Enum.find_index(levels, &(&1 == max))

    current_index <= max_index
  end

  defp risk_level_score(:read_only), do: 10
  defp risk_level_score(:mutation), do: 40
  defp risk_level_score(:dangerous), do: 70
  defp risk_level_score(:administrative), do: 90

  defp adjust_for_environment(score, :prod), do: score + 20
  defp adjust_for_environment(score, :test), do: score - 10
  defp adjust_for_environment(score, _), do: score

  defp adjust_for_parameters(score, params) do
    # Adjust based on parameter characteristics
    param_count = map_size(params)
    if param_count > 10, do: score + 5, else: score
  end

  defp time_of_day_adjustment do
    # Slightly higher risk during off-hours
    hour = DateTime.utc_now().hour
    if hour < 6 or hour > 22, do: 5, else: 0
  end

  defp check_env_flag(env_var) do
    case System.get_env(env_var) do
      value when value in ["true", "1", "yes", "on"] -> true
      _ -> false
    end
  end

  defp log_authorization_success(spec, context) do
    Logger.info("MCP tool authorized",
      tool: spec.name,
      scope: spec.auth_scope,
      environment: context.environment,
      risk_level: classify_risk_level(spec)
    )
  end

  defp log_authorization_failure(spec, context, reason) do
    Logger.warning("MCP tool authorization failed",
      tool: spec.name,
      scope: spec.auth_scope,
      environment: context.environment,
      risk_level: classify_risk_level(spec),
      reason: reason,
      caller_ip: context.caller_ip
    )
  end
end
