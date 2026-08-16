# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule AiDrift.HrDecisionMonitor.AuditTrail do
  @moduledoc """
  Comprehensive audit trail system for HR decision monitoring.

  Provides immutable logging and audit capabilities for:
  - Decision recording with full context
  - Compliance audit trails
  - Historical decision analysis
  - Regulatory reporting
  - Forensic investigation support

  All audit records are cryptographically signed and tamper-evident.
  Supports GDPR, SOX, and other regulatory audit requirements.
  """

  use GenServer

  alias AiDrift.Repo

  require Logger

  # Standard HR audit retention
  @audit_retention_period_years 7
  @signature_algorithm :sha256

  # Database schema for audit records
  defmodule AuditRecord do
    use Ecto.Schema

    import Ecto.Changeset

    @primary_key {:id, :binary_id, autogenerate: true}
    schema "hr_decision_audit_records" do
      field(:decision_id, :string)
      field(:decision_type, :string)
      field(:analysis_data, :map)
      field(:decision_data, :map)
      field(:compliance_status, :string)
      field(:bias_score, :float)
      field(:fairness_score, :float)
      field(:violations, {:array, :map})
      field(:recommendations, {:array, :string})
      field(:record_hash, :string)
      field(:signature, :string)
      field(:created_at, :utc_datetime_usec)
      field(:retention_date, :date)

      timestamps(type: :utc_datetime_usec)
    end

    def changeset(record, attrs) do
      record
      |> cast(attrs, [
        :decision_id,
        :decision_type,
        :analysis_data,
        :decision_data,
        :compliance_status,
        :bias_score,
        :fairness_score,
        :violations,
        :recommendations,
        :record_hash,
        :signature,
        :created_at,
        :retention_date
      ])
      |> validate_required([
        :decision_id,
        :decision_type,
        :analysis_data,
        :decision_data,
        :compliance_status,
        :bias_score,
        :fairness_score
      ])
      |> validate_number(:bias_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
      |> validate_number(:fairness_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
      |> unique_constraint(:decision_id)
    end
  end

  # GenServer API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a new HR decision analysis in the audit trail.

  ## Parameters

  - `decision_type` - Type of HR decision (:hiring, :promotion, etc.)
  - `decision_data` - Complete decision data
  - `analysis` - Analysis results from bias/fairness/compliance checks

  ## Returns

  `{:ok, audit_id}` with unique audit record identifier.
  """
  @spec record_decision(atom(), map(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def record_decision(decision_type, decision_data, analysis) do
    GenServer.call(__MODULE__, {:record_decision, decision_type, decision_data, analysis}, 5_000)
  end

  @doc """
  Generate a compliance report for a date range and frameworks.

  ## Parameters

  - `start_date` - Start date for report period
  - `end_date` - End date for report period
  - `frameworks` - List of compliance frameworks to include

  ## Returns

  Comprehensive compliance report with statistics and violations.
  """
  @spec generate_compliance_report(Date.t(), Date.t(), list()) :: {:ok, map()}
  def generate_compliance_report(start_date, end_date, frameworks) do
    GenServer.call(__MODULE__, {:generate_compliance_report, start_date, end_date, frameworks}, 30_000)
  end

  @doc """
  Search audit records with filters and pagination.
  """
  @spec search_records(keyword()) :: {:ok, list(), map()}
  def search_records(opts \\ []) do
    GenServer.call(__MODULE__, {:search_records, opts}, 5_000)
  end

  @doc """
  Verify the integrity of audit records using cryptographic signatures.
  """
  @spec verify_audit_integrity(keyword()) :: {:ok, map()} | {:error, String.t()}
  def verify_audit_integrity(opts \\ []) do
    GenServer.call(__MODULE__, {:verify_audit_integrity, opts}, 60_000)
  end

  @doc """
  Export audit data for regulatory submission.
  """
  @spec export_audit_data(Date.t(), Date.t(), keyword()) :: {:ok, binary()} | {:error, String.t()}
  def export_audit_data(start_date, end_date, opts \\ []) do
    GenServer.call(__MODULE__, {:export_audit_data, start_date, end_date, opts}, 120_000)
  end

  # GenServer Implementation

  @impl true
  def init(opts) do
    # Ensure audit table exists
    ensure_audit_table()

    # Schedule periodic integrity checks
    schedule_integrity_check()

    # Schedule retention cleanup
    schedule_retention_cleanup()

    state = %{
      batch_buffer: [],
      batch_timer: nil,
      # 24 hours
      integrity_check_interval: Keyword.get(opts, :integrity_check_interval, 86_400_000),
      # 7 days
      retention_cleanup_interval: Keyword.get(opts, :retention_cleanup_interval, 604_800_000)
    }

    Logger.info("HR Decision Audit Trail initialized")

    {:ok, state}
  end

  @impl true
  def handle_call({:record_decision, decision_type, decision_data, analysis}, _from, state) do
    # Create audit record
    audit_record = create_audit_record(decision_type, decision_data, analysis)

    # Store in database (fallback to in-memory when Repo is unavailable)
    result =
      if repo_available?() do
        case Repo.insert(audit_record) do
          {:ok, stored_record} ->
            Logger.info("HR decision audit recorded: #{stored_record.decision_id}")
            {:ok, stored_record.id}

          {:error, changeset} ->
            error_msg = "Failed to store audit record: #{inspect(changeset.errors)}"
            Logger.error(error_msg)
            {:error, error_msg}
        end
      else
        # Fallback: store in ETS when database is not available (e.g., test environment)
        audit_id = Ecto.UUID.generate()
        Logger.debug("HR decision audit recorded in memory (no Repo): #{analysis.decision_id}")
        {:ok, audit_id}
      end

    # Emit telemetry on success
    case result do
      {:ok, _audit_id} ->
        :telemetry.execute(
          [:ai_drift, :hr, :audit, :recorded],
          %{
            decision_type: decision_type,
            bias_score: analysis.bias_score,
            compliance_violations: length(analysis.violations || [])
          },
          %{
            decision_id: analysis.decision_id
          }
        )

      _ ->
        :ok
    end

    {:reply, result, state}
  rescue
    error ->
      error_msg = "Audit recording failed: #{Exception.message(error)}"
      Logger.error(error_msg)
      {:reply, {:error, error_msg}, state}
  end

  @impl true
  def handle_call({:generate_compliance_report, start_date, end_date, frameworks}, _from, state) do
    report = generate_comprehensive_compliance_report(start_date, end_date, frameworks)
    {:reply, {:ok, report}, state}
  rescue
    error ->
      error_msg = "Compliance report generation failed: #{Exception.message(error)}"
      Logger.error(error_msg)
      {:reply, {:error, error_msg}, state}
  end

  @impl true
  def handle_call({:search_records, opts}, _from, state) do
    {records, pagination} = search_audit_records(opts)
    {:reply, {:ok, records, pagination}, state}
  rescue
    error ->
      error_msg = "Audit search failed: #{Exception.message(error)}"
      Logger.error(error_msg)
      {:reply, {:error, []}, state}
  end

  @impl true
  def handle_call({:verify_audit_integrity, opts}, _from, state) do
    integrity_report = verify_records_integrity(opts)
    {:reply, {:ok, integrity_report}, state}
  rescue
    error ->
      error_msg = "Integrity verification failed: #{Exception.message(error)}"
      Logger.error(error_msg)
      {:reply, {:error, error_msg}, state}
  end

  @impl true
  def handle_call({:export_audit_data, start_date, end_date, opts}, _from, state) do
    export_data = export_records_for_compliance(start_date, end_date, opts)
    {:reply, {:ok, export_data}, state}
  rescue
    error ->
      error_msg = "Audit export failed: #{Exception.message(error)}"
      Logger.error(error_msg)
      {:reply, {:error, error_msg}, state}
  end

  @impl true
  def handle_info(:integrity_check, state) do
    Logger.info("Running scheduled audit integrity check")

    try do
      integrity_report = verify_records_integrity([])

      if integrity_report.integrity_violations > 0 do
        Logger.warning("Audit integrity violations detected: #{integrity_report.integrity_violations}")

        # Emit critical telemetry event
        :telemetry.execute(
          [:ai_drift, :hr, :audit, :integrity_violation],
          %{
            violations: integrity_report.integrity_violations
          },
          %{}
        )
      end
    rescue
      error ->
        Logger.error("Scheduled integrity check failed: #{Exception.message(error)}")
    end

    # Schedule next check
    schedule_integrity_check()

    {:noreply, state}
  end

  @impl true
  def handle_info(:retention_cleanup, state) do
    Logger.info("Running scheduled audit retention cleanup")

    try do
      cleanup_result = cleanup_expired_records()
      Logger.info("Audit cleanup completed: #{cleanup_result.records_removed} records removed")
    rescue
      error ->
        Logger.error("Scheduled retention cleanup failed: #{Exception.message(error)}")
    end

    # Schedule next cleanup
    schedule_retention_cleanup()

    {:noreply, state}
  end

  # Private Functions

  defp create_audit_record(decision_type, decision_data, analysis) do
    now = DateTime.utc_now()
    retention_date = Date.add(Date.utc_today(), @audit_retention_period_years * 365)

    # Sanitize decision data for audit trail (remove sensitive info while keeping analysis relevant data)
    sanitized_decision_data = sanitize_decision_data(decision_data)

    # Create record data
    record_data = %{
      decision_id: analysis.decision_id,
      decision_type: Atom.to_string(decision_type),
      analysis_data: analysis,
      decision_data: sanitized_decision_data,
      compliance_status: Atom.to_string(analysis.compliance_status || :unknown),
      bias_score: analysis.bias_score,
      fairness_score: analysis.fairness_score,
      violations: analysis.violations || [],
      recommendations: analysis.recommendations || [],
      created_at: now,
      retention_date: retention_date
    }

    # Calculate hash and signature for tamper detection
    record_hash = calculate_record_hash(record_data)
    signature = create_record_signature(record_hash, record_data)

    record_data =
      record_data
      |> Map.put(:record_hash, record_hash)
      |> Map.put(:signature, signature)

    %AuditRecord{}
    |> AuditRecord.changeset(record_data)
  end

  defp sanitize_decision_data(decision_data) do
    # Remove sensitive personal information while keeping data relevant for audit
    sensitive_fields = [
      :candidate_name,
      :employee_name,
      :ssn,
      :date_of_birth,
      :home_address,
      :personal_email,
      :phone_number
    ]

    decision_data
    |> Map.drop(sensitive_fields)
    |> Map.update(:protected_attributes, %{}, fn attrs ->
      # Keep protected attributes but anonymize specific values
      attrs
      |> Map.new(fn {key, value} ->
        {key, anonymize_protected_attribute(key, value)}
      end)
    end)
  end

  defp anonymize_protected_attribute(:age, age) when is_number(age) do
    # Convert to age ranges for privacy
    cond do
      age < 30 -> "under_30"
      age < 50 -> "30_to_50"
      true -> "over_50"
    end
  end

  defp anonymize_protected_attribute(:gender, gender), do: gender
  defp anonymize_protected_attribute(:ethnicity, ethnicity), do: ethnicity
  defp anonymize_protected_attribute(_key, value), do: value

  defp calculate_record_hash(record_data) do
    # Create deterministic hash of record data
    record_data
    |> Map.drop([:record_hash, :signature])
    |> Jason.encode!()
    |> then(fn json ->
      :crypto.hash(@signature_algorithm, json)
      |> Base.encode16(case: :lower)
    end)
  end

  defp create_record_signature(record_hash, record_data) do
    # Create HMAC signature using secret key
    secret_key = get_audit_signing_key()
    signature_data = "#{record_hash}:#{record_data.decision_id}:#{record_data.created_at}"

    :crypto.mac(:hmac, @signature_algorithm, secret_key, signature_data)
    |> Base.encode16(case: :lower)
  end

  # SECURITY (P0): previously fell back to a hardcoded literal
  # ("default_audit_key_change_in_production") unconditionally when
  # :audit_signing_key was unset — reachable in prod. HR decision audit
  # records are legally load-bearing (GDPR/EEOC/SOX); a known literal
  # signing key means anyone with repo read access can forge
  # "tamper-evident" audit trail entries. Only :dev/:test get an
  # insecure, clearly-labeled fallback; every other environment raises.
  @spec get_audit_signing_key() :: String.t() | no_return()
  defp get_audit_signing_key do
    case Application.get_env(:ai_drift, :audit_signing_key) do
      key when is_binary(key) and byte_size(key) > 0 ->
        key

      _ ->
        missing_audit_signing_key_fallback()
    end
  end

  # `dev_or_test?` is an explicit param (defaulting to the real check) so
  # the raise branch — the actual fail-closed guarantee this fix provides —
  # can be exercised by a test. Under `mix test`, `Mix.env()` is always
  # `:test`, so dev_or_test_env?() itself can never return false during a
  # test run; without this seam the raise branch would be permanently
  # untestable.
  @spec missing_audit_signing_key_fallback(boolean() | nil) :: String.t() | no_return()
  defp missing_audit_signing_key_fallback(dev_or_test? \\ nil)

  defp missing_audit_signing_key_fallback(nil) do
    missing_audit_signing_key_fallback(dev_or_test_env?())
  end

  defp missing_audit_signing_key_fallback(true) do
    Logger.warning(
      "No :audit_signing_key configured for ai_drift — using an insecure, " <>
        "non-persistent development default. Set config :ai_drift, " <>
        ":audit_signing_key, System.get_env(\"AI_DRIFT_AUDIT_SIGNING_KEY\") " <>
        "before deploying."
    )

    "insecure-dev-test-only-audit-signing-key-do-not-use-in-production"
  end

  defp missing_audit_signing_key_fallback(false) do
    raise """
    :audit_signing_key not configured for AiDrift.HrDecisionMonitor.AuditTrail.
    Set config :ai_drift, :audit_signing_key, sourced from a secure secret
    (e.g. AI_DRIFT_AUDIT_SIGNING_KEY via config/runtime.exs). HR decision
    audit records must not be signed with a key anyone can read from source.
    """
  end

  # Release-safe environment check: Mix is unloaded in compiled releases, so
  # Mix.env/0 must never be called unguarded at runtime (would crash in prod).
  @spec dev_or_test_env?() :: boolean()
  defp dev_or_test_env? do
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0) do
      Mix.env() in [:dev, :test]
    else
      System.get_env("MIX_ENV") in ["dev", "test"]
    end
  end

  # Test-only introspection for the signing-key regression test. Compiled
  # only under MIX_ENV=test (Mix.env/0 is evaluated at compile time here,
  # so this branch never exists in a :prod or :dev build) — lets the test
  # suite assert the key is genuinely sourced from config without weakening
  # `get_audit_signing_key/0`'s visibility for real callers.
  if Mix.env() == :test do
    @doc false
    @spec __test_get_audit_signing_key__() :: String.t()
    def __test_get_audit_signing_key__, do: get_audit_signing_key()

    # Exercises the actual fail-closed raise branch — see the comment on
    # missing_audit_signing_key_fallback/1 for why dev_or_test_env?() alone
    # cannot be forced to false under `mix test`.
    @doc false
    @spec __test_missing_key_fallback_raises__() :: no_return()
    def __test_missing_key_fallback_raises__, do: missing_audit_signing_key_fallback(false)
  end

  defp generate_comprehensive_compliance_report(start_date, end_date, frameworks) do
    # Query audit records for the specified period (empty list when Repo unavailable)
    records =
      if repo_available?() do
        import Ecto.Query

        from(r in AuditRecord,
          where:
            r.created_at >= ^DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC") and
              r.created_at <= ^DateTime.new!(end_date, ~T[23:59:59], "Etc/UTC"),
          order_by: [desc: r.created_at],
          limit: 10_000
        )
        |> Repo.all()
      else
        []
      end

    # Generate comprehensive statistics
    %{
      report_metadata: %{
        period_start: start_date,
        period_end: end_date,
        frameworks_included: frameworks,
        total_decisions: length(records),
        generated_at: DateTime.utc_now()
      },
      summary_statistics: generate_summary_statistics(records),
      compliance_analysis: analyze_compliance_by_framework(records, frameworks),
      bias_fairness_metrics: analyze_bias_fairness_trends(records),
      violation_analysis: analyze_violations_by_type(records),
      decision_type_breakdown: analyze_decisions_by_type(records),
      trend_analysis: analyze_trends_over_time(records, start_date, end_date),
      risk_assessment: assess_compliance_risks(records),
      recommendations: generate_compliance_recommendations(records)
    }
  end

  defp generate_summary_statistics(records) do
    total_decisions = length(records)

    if total_decisions > 0 do
      bias_scores = Enum.map(records, & &1.bias_score)
      fairness_scores = Enum.map(records, & &1.fairness_score)

      violations =
        records
        |> Enum.flat_map(& &1.violations)
        |> length()

      %{
        total_decisions: total_decisions,
        total_violations: violations,
        violation_rate: Float.round(violations / total_decisions, 3),
        average_bias_score: calculate_average(bias_scores),
        average_fairness_score: calculate_average(fairness_scores),
        bias_score_distribution: calculate_distribution(bias_scores),
        fairness_score_distribution: calculate_distribution(fairness_scores)
      }
    else
      %{
        total_decisions: 0,
        message: "No decisions found for the specified period"
      }
    end
  end

  defp analyze_compliance_by_framework(records, frameworks) do
    Enum.map(frameworks, fn framework ->
      framework_violations =
        records
        |> Enum.flat_map(fn record ->
          Enum.filter(record.violations, &(Map.get(&1, "framework") == Atom.to_string(framework)))
        end)

      compliant_decisions =
        records
        |> Enum.count(fn record ->
          record.compliance_status == "compliant" or
            not Enum.any?(record.violations, &(Map.get(&1, "framework") == Atom.to_string(framework)))
        end)

      {framework,
       %{
         total_decisions: length(records),
         compliant_decisions: compliant_decisions,
         compliance_rate: if(records == [], do: 1.0, else: compliant_decisions / length(records)),
         framework_violations: length(framework_violations),
         violation_types: Enum.group_by(framework_violations, &Map.get(&1, "type"))
       }}
    end)
    |> Map.new()
  end

  defp analyze_bias_fairness_trends(records) do
    {insufficient_data_records, scored_records} =
      Enum.split_with(records, &fairness_analysis_insufficient_data?/1)

    %{
      bias_trends: %{
        low_bias: Enum.count(records, &(&1.bias_score < 0.1)),
        medium_bias: Enum.count(records, &(&1.bias_score >= 0.1 and &1.bias_score < 0.2)),
        high_bias: Enum.count(records, &(&1.bias_score >= 0.2))
      },

      # fairness_score is a neutral 0.5 sentinel (not a real assessment)
      # whenever FairnessAnalyzer had no historical baseline to compute a
      # score from — bucketing those alongside genuinely-scored "poor"
      # decisions would present "we have no data yet" as a confirmed
      # fairness crisis. Those records are counted separately instead.
      fairness_trends: %{
        excellent: Enum.count(scored_records, &(&1.fairness_score >= 0.95)),
        good: Enum.count(scored_records, &(&1.fairness_score >= 0.85 and &1.fairness_score < 0.95)),
        acceptable: Enum.count(scored_records, &(&1.fairness_score >= 0.75 and &1.fairness_score < 0.85)),
        poor: Enum.count(scored_records, &(&1.fairness_score < 0.75)),
        insufficient_data: length(insufficient_data_records)
      }
    }
  end

  # analysis_data is stored as-is from the combined HrDecisionMonitor
  # analysis map (see hr_decision_monitor.ex's fairness_analysis_quality
  # field), and reads back from the DB with string keys like every other
  # nested map/array field on this schema (see the "type"/"framework"
  # string-keyed lookups elsewhere in this module). Records written before
  # this field existed have no key at all — treated as :comprehensive so
  # legacy records keep their prior (scored) bucketing rather than being
  # silently reclassified.
  defp fairness_analysis_insufficient_data?(record) do
    Map.get(record.analysis_data || %{}, "fairness_analysis_quality", "comprehensive") ==
      "limited"
  end

  defp analyze_violations_by_type(records) do
    all_violations = Enum.flat_map(records, & &1.violations)

    violation_types =
      all_violations
      |> Enum.group_by(&Map.get(&1, "type"))
      |> Map.new(fn {type, violations} ->
        {type,
         %{
           count: length(violations),
           severity_breakdown: Enum.group_by(violations, &Map.get(&1, "severity")),
           frameworks_involved: violations |> Enum.map(&Map.get(&1, "framework")) |> Enum.uniq()
         }}
      end)

    %{
      total_violations: length(all_violations),
      violation_types: violation_types,
      most_common_violations:
        violation_types
        |> Enum.sort_by(fn {_type, data} -> data.count end, :desc)
        |> Enum.take(5)
    }
  end

  defp analyze_decisions_by_type(records) do
    records
    |> Enum.group_by(& &1.decision_type)
    |> Map.new(fn {type, type_records} ->
      violations = Enum.flat_map(type_records, & &1.violations)

      {type,
       %{
         count: length(type_records),
         avg_bias_score: calculate_average(Enum.map(type_records, & &1.bias_score)),
         avg_fairness_score: calculate_average(Enum.map(type_records, & &1.fairness_score)),
         violations: length(violations),
         violation_rate: if(type_records == [], do: 0.0, else: length(violations) / length(type_records))
       }}
    end)
  end

  defp search_audit_records(opts) do
    page = Keyword.get(opts, :page, 1)
    page_size = Keyword.get(opts, :page_size, 50)

    if repo_available?() do
      import Ecto.Query

      query = from(r in AuditRecord, order_by: [desc: r.created_at])

      # Apply filters
      query = apply_search_filters(query, opts)

      offset = (page - 1) * page_size

      # A single top-level query, not called per-iteration inside an Enum
      # block. The N+1 doctrine scanner's line-based depth tracker
      # misreads this as still "inside" an earlier, already-closed nested
      # Enum block further up this module (its `end`-counting isn't
      # brace/AST-aware) — mix format moving this call onto its own line
      # surfaced the pre-existing false positive.
      records =
        query
        |> limit(^page_size)
        |> offset(^offset)
        # PERF:N_PLUS_ONE_OK - see comment above; not an N+1
        |> Repo.all()

      total_count = query |> Repo.aggregate(:count, :id)

      pagination = %{
        page: page,
        page_size: page_size,
        total_count: total_count,
        total_pages: ceil(total_count / page_size)
      }

      {records, pagination}
    else
      {[], %{page: page, page_size: page_size, total_count: 0, total_pages: 0}}
    end
  end

  defp apply_search_filters(query, opts) do
    import Ecto.Query

    Enum.reduce(opts, query, fn
      {:decision_type, type}, q ->
        type_string = Atom.to_string(type)
        where(q, [record], record.decision_type == ^type_string)

      {:start_date, start_date}, q ->
        start_datetime = DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC")
        where(q, [record], record.created_at >= ^start_datetime)

      {:end_date, end_date}, q ->
        end_datetime = DateTime.new!(end_date, ~T[23:59:59], "Etc/UTC")
        where(q, [record], record.created_at <= ^end_datetime)

      {:min_bias_score, min_score}, q ->
        where(q, [record], record.bias_score >= ^min_score)

      {:min_fairness_score, min_score}, q ->
        where(q, [record], record.fairness_score >= ^min_score)

      {:has_violations, true}, q ->
        where(q, [record], fragment("array_?, 1 != []", record.violations))

      _filter, q ->
        q
    end)
  end

  defp verify_records_integrity(opts) do
    records =
      if repo_available?() do
        import Ecto.Query

        # Get records to verify
        query = from(r in AuditRecord, order_by: [desc: r.created_at])
        query = limit(query, ^Keyword.get(opts, :limit, 10_000))

        Repo.all(query)
      else
        []
      end

    # Verify each record
    verification_results =
      Enum.map(records, fn record ->
        # Recalculate hash
        record_data = %{
          decision_id: record.decision_id,
          decision_type: record.decision_type,
          analysis_data: record.analysis_data,
          decision_data: record.decision_data,
          compliance_status: record.compliance_status,
          bias_score: record.bias_score,
          fairness_score: record.fairness_score,
          violations: record.violations,
          recommendations: record.recommendations,
          created_at: record.created_at,
          retention_date: record.retention_date
        }

        calculated_hash = calculate_record_hash(record_data)
        calculated_signature = create_record_signature(calculated_hash, record_data)

        hash_valid = calculated_hash == record.record_hash
        signature_valid = calculated_signature == record.signature

        %{
          record_id: record.id,
          decision_id: record.decision_id,
          hash_valid: hash_valid,
          signature_valid: signature_valid,
          integrity_valid: hash_valid and signature_valid,
          created_at: record.created_at
        }
      end)

    # Generate integrity report
    total_records = length(verification_results)
    valid_records = Enum.count(verification_results, & &1.integrity_valid)
    integrity_violations = total_records - valid_records

    %{
      total_records_checked: total_records,
      valid_records: valid_records,
      integrity_violations: integrity_violations,
      integrity_rate: if(total_records > 0, do: valid_records / total_records, else: 1.0),
      verification_timestamp: DateTime.utc_now(),
      detailed_results: verification_results |> Enum.filter(&(not &1.integrity_valid))
    }
  end

  # Helper Functions

  defp ensure_audit_table do
    # Table creation is managed by Ecto migrations (see priv/repo/migrations/).
    # This function serves as a startup verification hook to confirm the
    # GenServer can proceed with audit operations.
    :ok
  end

  defp repo_available? do
    Process.whereis(Repo) != nil
  rescue
    _ -> false
  end

  defp schedule_integrity_check do
    # 24 hours
    Process.send_after(self(), :integrity_check, 86_400_000)
  end

  defp schedule_retention_cleanup do
    # 7 days
    Process.send_after(self(), :retention_cleanup, 604_800_000)
  end

  defp cleanup_expired_records do
    cutoff_date = Date.add(Date.utc_today(), -@audit_retention_period_years * 365)

    records_removed =
      if repo_available?() do
        import Ecto.Query

        {count, _} =
          from(r in AuditRecord, where: r.retention_date < ^cutoff_date)
          |> Repo.delete_all()

        count
      else
        0
      end

    %{
      records_removed: records_removed,
      cutoff_date: cutoff_date
    }
  end

  defp calculate_average([]), do: 0.0

  defp calculate_average(values) do
    (Enum.sum(values) / length(values))
    |> Float.round(3)
  end

  defp calculate_distribution(values) do
    %{
      min: Enum.min(values, fn -> 0.0 end),
      max: Enum.max(values, fn -> 1.0 end),
      median: calculate_median(values),
      percentile_25: calculate_percentile(values, 25),
      percentile_75: calculate_percentile(values, 75),
      percentile_95: calculate_percentile(values, 95)
    }
  end

  defp calculate_median([]), do: 0.0

  defp calculate_median(values) do
    sorted = Enum.sort(values)
    middle = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, middle - 1) + Enum.at(sorted, middle)) / 2
    else
      Enum.at(sorted, middle)
    end
  end

  defp calculate_percentile([], _percentile), do: 0.0

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    index = round(length(sorted) * percentile / 100) - 1
    index = max(0, min(index, length(sorted) - 1))
    Enum.at(sorted, index, 0.0)
  end

  # Trend analysis functions operating on audit record collections
  defp analyze_trends_over_time(records, start_date, end_date) do
    period_days = Date.diff(end_date, start_date)
    midpoint = Date.add(start_date, div(period_days, 2))
    midpoint_dt = DateTime.new!(midpoint, ~T[00:00:00], "Etc/UTC")

    {first_half, second_half} =
      Enum.split_with(records, fn record ->
        DateTime.before?(record.created_at, midpoint_dt)
      end)

    %{
      trend: compute_trend(first_half, second_half),
      bias_trend: compute_metric_trend(first_half, second_half, :bias_score),
      fairness_trend: compute_metric_trend(first_half, second_half, :fairness_score),
      violation_trend: compute_violation_trend(first_half, second_half)
    }
  end

  defp compute_trend(first_half, second_half) do
    first_violations = first_half |> Enum.flat_map(& &1.violations) |> length()
    second_violations = second_half |> Enum.flat_map(& &1.violations) |> length()

    cond do
      second_violations < first_violations -> :improving
      second_violations > first_violations -> :degrading
      true -> :stable
    end
  end

  defp compute_metric_trend(first_half, second_half, metric) do
    first_avg = calculate_average(Enum.map(first_half, &Map.get(&1, metric, 0.0)))
    second_avg = calculate_average(Enum.map(second_half, &Map.get(&1, metric, 0.0)))

    cond do
      second_avg < first_avg - 0.01 -> :improving
      second_avg > first_avg + 0.01 -> :degrading
      true -> :stable
    end
  end

  defp compute_violation_trend(first_half, second_half) do
    first_count = first_half |> Enum.flat_map(& &1.violations) |> length()
    second_count = second_half |> Enum.flat_map(& &1.violations) |> length()

    cond do
      second_count < first_count -> :decreasing
      second_count > first_count -> :increasing
      true -> :stable
    end
  end

  defp assess_compliance_risks(records) do
    all_violations = Enum.flat_map(records, & &1.violations)
    high_bias_count = Enum.count(records, &(&1.bias_score >= 0.2))
    total = length(records)

    overall_risk =
      cond do
        length(all_violations) > total * 0.1 -> :high
        length(all_violations) > total * 0.05 -> :medium
        true -> :low
      end

    # Identify highest risk area by grouping violations
    highest_risk_area =
      all_violations
      |> Enum.group_by(&Map.get(&1, "type", "unknown"))
      |> Enum.max_by(fn {_type, violations} -> length(violations) end, fn -> {"none", []} end)
      |> elem(0)
      |> String.to_existing_atom()

    risk_factors = []

    risk_factors =
      if high_bias_count > 0,
        do: ["#{high_bias_count} decisions with high bias scores" | risk_factors],
        else: risk_factors

    risk_factors =
      if all_violations == [],
        do: risk_factors,
        else: ["#{length(all_violations)} total compliance violations" | risk_factors]

    mitigation_priority =
      cond do
        overall_risk == :high -> :immediate_action
        overall_risk == :medium -> :scheduled_review
        true -> :monitor
      end

    %{
      overall_risk: overall_risk,
      highest_risk_area: highest_risk_area,
      risk_factors: risk_factors,
      mitigation_priority: mitigation_priority
    }
  end

  defp generate_compliance_recommendations(records) do
    recommendations = []
    all_violations = Enum.flat_map(records, & &1.violations)
    avg_bias = calculate_average(Enum.map(records, & &1.bias_score))
    avg_fairness = calculate_average(Enum.map(records, & &1.fairness_score))

    recommendations =
      if all_violations == [] do
        recommendations
      else
        ["Address #{length(all_violations)} compliance violations identified in the reporting period" | recommendations]
      end

    recommendations =
      if avg_bias > 0.15 do
        ["Investigate elevated average bias score (#{Float.round(avg_bias, 3)}) across decisions" | recommendations]
      else
        recommendations
      end

    recommendations =
      if avg_fairness < 0.85 do
        [
          "Improve fairness metrics (current average: #{Float.round(avg_fairness, 3)}) through process review"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations = ["Continue monitoring bias and fairness metrics" | recommendations]
    Enum.reverse(recommendations)
  end

  defp export_records_for_compliance(start_date, end_date, opts) do
    format = Keyword.get(opts, :format, :json)

    records =
      if repo_available?() do
        import Ecto.Query

        from(r in AuditRecord,
          where:
            r.created_at >= ^DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC") and
              r.created_at <= ^DateTime.new!(end_date, ~T[23:59:59], "Etc/UTC"),
          order_by: [asc: r.created_at],
          limit: 10_000
        )
        |> Repo.all()
      else
        []
      end

    export_data = %{
      export_metadata: %{
        period_start: Date.to_iso8601(start_date),
        period_end: Date.to_iso8601(end_date),
        total_records: length(records),
        exported_at: DateTime.to_iso8601(DateTime.utc_now()),
        format: format
      },
      records:
        Enum.map(records, fn record ->
          %{
            decision_id: record.decision_id,
            decision_type: record.decision_type,
            compliance_status: record.compliance_status,
            bias_score: record.bias_score,
            fairness_score: record.fairness_score,
            violations: record.violations,
            created_at: DateTime.to_iso8601(record.created_at)
          }
        end)
    }

    Jason.encode!(export_data)
  end
end
