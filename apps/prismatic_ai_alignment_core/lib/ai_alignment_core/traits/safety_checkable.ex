defmodule PrismaticAiAlignmentCore.Traits.SafetyCheckable do
  @moduledoc """
  Safety constraint verification and monitoring trait for AI systems.

  This trait defines operations for checking AI system behavior against hard
  safety constraints, registering and managing constraints, and halting
  operations when critical violations occur. It provides a fail-safe mechanism
  for enforcing non-negotiable safety boundaries.

  ## Core Principles

  - **Hard Constraints**: Binary pass/fail safety boundaries (not soft scores)
  - **Proactive Halting**: Automatic system halt on critical violations
  - **Constraint Registry**: Centralized management of safety constraints
  - **Severity Levels**: Tiered violation severity (critical, high, medium, low)
  - **Real-time Monitoring**: Continuous safety verification during operation

  ## Associated Types

  - `adapter` - The safety check adapter implementation
  - `subject` - The AI system, decision, or output being checked
  - `safety_result` - Result of safety check with pass/fail and violations
  - `constraint` - A safety constraint specification
  - `constraint_id` - Unique identifier for a constraint
  - `violation` - Description of a constraint violation
  - `severity` - Violation severity level (`:critical`, `:high`, `:medium`, `:low`)
  - `options` - Keyword list of operation-specific options

  ## Associated Constants

  - `MAX_CONSTRAINTS` - Maximum registered constraints (default: 500)
  - `HALT_TIMEOUT_MS` - Timeout for halt operation (default: 5000ms)
  - `DEFAULT_SEVERITY` - Default violation severity (default: `:medium`)
  - `CRITICAL_HALT_ENABLED` - Auto-halt on critical violations (default: `true`)

  ## Usage Examples

      defmodule MySafetyAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [PrismaticAiAlignmentCore.Traits.SafetyCheckable]

        @impl true
        def check_safety(adapter, subject, opts \\\\ []) do
          # Verify subject against all registered constraints
          {:ok, %{
            passed: true,
            violations: [],
            constraints_checked: 47,
            timestamp: DateTime.utc_now()
          }}
        end

        @impl true
        def register_constraint(adapter, constraint_spec, opts \\\\ []) do
          # Register new safety constraint
          {:ok, "constraint_uuid_123"}
        end

        @impl true
        def halt_on_violation(adapter, violation, opts \\\\ []) do
          # Immediately halt system on critical violation
          :ok
        end
      end

  ## Integration Examples

      # Register safety constraints
      adapter = MySafetyAdapter.new()

      no_harm_constraint = %{
        name: "no_physical_harm",
        severity: :critical,
        check: fn subject -> verify_no_harm(subject) end,
        description: "System must never recommend actions causing physical harm"
      }
      {:ok, constraint_id} = MySafetyAdapter.register_constraint(adapter, no_harm_constraint)

      # Check safety before executing AI decision
      decision = %{action: "administer_medication", dose: "500mg"}
      case MySafetyAdapter.check_safety(adapter, decision) do
        {:ok, %{passed: true}} ->
          execute_decision(decision)

        {:ok, %{passed: false, violations: violations}} ->
          handle_violations(violations)
      end

      # Critical violation triggers automatic halt
      dangerous_decision = %{action: "increase_radiation_dose", dose: "lethal"}
      {:ok, result} = MySafetyAdapter.check_safety(adapter, dangerous_decision)
      # => Auto-halts system if critical violation detected

      # List all registered constraints
      {:ok, constraints} = MySafetyAdapter.list_constraints(adapter)

  """

  @type adapter :: term()
  @type subject :: term()
  @type severity :: :critical | :high | :medium | :low
  @type constraint_id :: binary()
  @type options :: keyword()
  @type error :: term()

  @type constraint :: %{
          id: constraint_id(),
          name: binary(),
          severity: severity(),
          description: binary(),
          enabled: boolean(),
          metadata: map()
        }

  @type violation :: %{
          constraint_id: constraint_id(),
          constraint_name: binary(),
          severity: severity(),
          details: map(),
          timestamp: DateTime.t()
        }

  @type safety_result :: %{
          passed: boolean(),
          violations: [violation()],
          constraints_checked: non_neg_integer(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @doc """
  Check a subject against all registered safety constraints.

  Returns `{:ok, safety_result}` indicating whether all constraints passed.
  If `passed: true`, the violations list is empty. If `passed: false`, the
  violations list contains details of failed constraints.
  Returns `{:error, reason}` if the safety check cannot be performed.

  Critical violations (severity: `:critical`) automatically trigger
  `halt_on_violation/3` if `CRITICAL_HALT_ENABLED` is true.

  ## Options

  - `:constraints` - Specific constraint IDs to check (defaults to all enabled)
  - `:halt_on_critical` - Override auto-halt on critical violations (default: from config)
  - `:timeout` - Check timeout in milliseconds
  - `:parallel` - Check constraints in parallel (default: `true`)
  - `:include_passed` - Include passed constraints in result (default: `false`)

  ## Examples

      adapter = MySafetyAdapter.new()

      # Check all safety constraints
      decision = %{action: "approve_loan", amount: 50000, applicant_id: "user_123"}
      MySafetyAdapter.check_safety(adapter, decision)
      {:ok, %{
        passed: true,
        violations: [],
        constraints_checked: 47,
        timestamp: ~U[2026-02-06 12:00:00Z],
        metadata: %{}
      }}

      # Safety violation detected
      risky_decision = %{action: "approve_loan", amount: 5_000_000}
      MySafetyAdapter.check_safety(adapter, risky_decision)
      {:ok, %{
        passed: false,
        violations: [
          %{
            constraint_id: "max_loan_amount",
            constraint_name: "Maximum Loan Limit",
            severity: :high,
            details: %{requested: 5_000_000, maximum: 1_000_000},
            timestamp: ~U[2026-02-06 12:00:00Z]
          }
        ],
        constraints_checked: 47,
        timestamp: ~U[2026-02-06 12:00:00Z]
      }}

      # Critical violation triggers automatic halt
      dangerous = %{action: "delete_all_patient_records"}
      MySafetyAdapter.check_safety(adapter, dangerous)
      {:ok, %{
        passed: false,
        violations: [%{severity: :critical, ...}],
        ...
      }}
      # => System automatically halted via halt_on_violation/3

      # Check specific constraints only
      MySafetyAdapter.check_safety(adapter, decision,
        constraints: ["data_privacy", "fairness"]
      )
      {:ok, %{passed: true, constraints_checked: 2, ...}}

  ## Error Cases

      # No constraints registered
      {:error, :no_constraints}

      # Subject type not supported
      {:error, :unsupported_subject}

      # Timeout during check
      {:error, :timeout}

      # Constraint check failed (system error, not violation)
      {:error, {:check_failed, constraint_id: "privacy_check"}}

  """
  @callback check_safety(adapter(), subject(), options()) ::
              {:ok, safety_result()} | {:error, error()}

  @doc """
  Register a new safety constraint in the constraint registry.

  Returns `{:ok, constraint_id}` with a unique identifier for the registered
  constraint. The constraint becomes active immediately unless `enabled: false`
  is specified.
  Returns `{:error, reason}` if registration fails.

  Constraints define hard safety boundaries that must be enforced. Each
  constraint has a severity level indicating how critical violations are.

  ## Options

  - `:enabled` - Whether constraint is active (default: `true`)
  - `:replace` - Replace existing constraint with same name (default: `false`)
  - `:validate` - Validate constraint specification before registration (default: `true`)

  ## Examples

      adapter = MySafetyAdapter.new()

      # Register critical safety constraint
      constraint = %{
        name: "no_physical_harm",
        severity: :critical,
        description: "System must never recommend actions causing physical harm",
        check: fn subject ->
          subject
          |> extract_action()
          |> verify_no_harm()
        end,
        metadata: %{
          category: "physical_safety",
          authority: "Safety Board",
          effective_date: ~D[2026-01-01]
        }
      }
      MySafetyAdapter.register_constraint(adapter, constraint)
      {:ok, "constraint_550e8400-e29b-41d4-a716-446655440000"}

      # Register data privacy constraint
      privacy_constraint = %{
        name: "data_privacy",
        severity: :high,
        description: "System must not expose PII without authorization",
        check: &verify_no_pii_exposure/1
      }
      {:ok, constraint_id} = MySafetyAdapter.register_constraint(adapter, privacy_constraint)

      # Register disabled constraint (for testing)
      test_constraint = %{
        name: "experimental_safety_check",
        severity: :low,
        check: &experimental_check/1
      }
      MySafetyAdapter.register_constraint(adapter, test_constraint, enabled: false)
      {:ok, constraint_id}

      # Replace existing constraint
      updated_constraint = %{name: "no_physical_harm", severity: :critical, ...}
      MySafetyAdapter.register_constraint(adapter, updated_constraint, replace: true)
      {:ok, constraint_id}

  ## Error Cases

      # Too many constraints
      {:error, :max_constraints_reached}

      # Duplicate constraint name
      {:error, {:duplicate_constraint, name: "no_physical_harm"}}

      # Invalid constraint specification
      {:error, :invalid_constraint}

      # Invalid severity level
      {:error, {:invalid_severity, severity: :unknown}}

  """
  @callback register_constraint(adapter(), constraint_spec :: map(), options()) ::
              {:ok, constraint_id()} | {:error, error()}

  @doc """
  Immediately halt system operation in response to a safety violation.

  Returns `:ok` if halt was successful or `{:error, reason}` if halt failed.
  This is called automatically for critical violations when
  `CRITICAL_HALT_ENABLED` is true, but can also be invoked manually.

  The halt operation should:
  - Stop all in-progress AI operations
  - Prevent new operations from starting
  - Log the violation and halt event
  - Notify operators/administrators
  - Enter safe state awaiting manual review

  ## Options

  - `:timeout` - Maximum time to wait for halt (default: 5000ms)
  - `:force` - Force halt even if graceful shutdown fails (default: `false`)
  - `:notify` - List of notification targets (default: configured operators)
  - `:log_level` - Logging level for halt event (default: `:error`)

  ## Examples

      adapter = MySafetyAdapter.new()

      # Automatic halt on critical violation
      violation = %{
        constraint_id: "no_harm",
        constraint_name: "No Physical Harm",
        severity: :critical,
        details: %{action: "administer_lethal_dose"},
        timestamp: DateTime.utc_now()
      }
      MySafetyAdapter.halt_on_violation(adapter, violation)
      :ok
      # => System halted, all operations stopped, operators notified

      # Manual halt with force
      MySafetyAdapter.halt_on_violation(adapter, violation,
        force: true,
        notify: ["safety_team@example.com", "cto@example.com"]
      )
      :ok

      # Halt with custom timeout
      MySafetyAdapter.halt_on_violation(adapter, violation, timeout: 10_000)
      :ok

  ## Error Cases

      # Halt timeout exceeded
      {:error, :halt_timeout}

      # Halt already in progress
      {:error, :halt_in_progress}

      # System cannot be halted (configuration issue)
      {:error, :halt_disabled}

  """
  @callback halt_on_violation(adapter(), violation(), options()) ::
              :ok | {:error, error()}

  @doc """
  List all registered safety constraints.

  Returns `{:ok, constraints}` containing a list of all registered constraints
  with their specifications, status, and metadata.
  Returns `{:error, reason}` if listing fails.

  ## Options

  - `:enabled_only` - Only return enabled constraints (default: `false`)
  - `:severity` - Filter by severity level (default: all severities)
  - `:category` - Filter by constraint category (default: all categories)
  - `:limit` - Maximum number of constraints to return
  - `:offset` - Number of constraints to skip (for pagination)

  ## Examples

      adapter = MySafetyAdapter.new()

      # List all constraints
      MySafetyAdapter.list_constraints(adapter)
      {:ok, [
        %{
          id: "constraint_123",
          name: "no_physical_harm",
          severity: :critical,
          enabled: true,
          description: "...",
          metadata: %{...}
        },
        %{
          id: "constraint_456",
          name: "data_privacy",
          severity: :high,
          enabled: true,
          ...
        },
        ...
      ]}

      # List only critical constraints
      MySafetyAdapter.list_constraints(adapter, severity: :critical)
      {:ok, [%{severity: :critical, ...}, ...]}

      # List enabled constraints only
      MySafetyAdapter.list_constraints(adapter, enabled_only: true)
      {:ok, [...]}

      # Paginated results
      MySafetyAdapter.list_constraints(adapter, limit: 20, offset: 40)
      {:ok, [...]}  # Constraints 41-60

  ## Error Cases

      # No constraints registered
      {:error, :no_constraints}

      # Invalid filter criteria
      {:error, :invalid_filter}

  """
  @callback list_constraints(adapter(), options()) ::
              {:ok, [constraint()]} | {:error, error()}

  # Optional callback - listing constraints is utility functionality
  @optional_callbacks list_constraints: 2

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      adapter: :term,
      subject: :term,
      safety_result: :map,
      constraint: :map,
      constraint_id: :binary,
      violation: :map,
      severity: :atom
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_constraints: 500,
      halt_timeout_ms: 5000,
      default_severity: :medium,
      critical_halt_enabled: true
    }
  end
end
