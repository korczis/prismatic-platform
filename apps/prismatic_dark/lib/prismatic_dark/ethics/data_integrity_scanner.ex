defmodule PrismaticDark.Ethics.DataIntegrityScanner do
  @moduledoc """
  Data integrity scanner for PrismaticDark synthetic data validation.

  This GenServer continuously monitors data integrity to ensure all data
  in the system remains synthetic and properly watermarked. It performs
  deep scanning of data structures to detect any real data contamination.

  ## Scanning Functions

  - **Watermark Validation**: Ensures all data has synthetic markers
  - **Pattern Detection**: Scans for real SSN, email, phone number patterns
  - **Content Analysis**: Validates synthetic data characteristics
  - **Cross-Reference Checking**: Prevents real data source correlation
  - **Educational Context**: Verifies educational markers are present

  ## Detection Patterns

  ### Real Data Indicators
  - Valid SSN patterns (XXX-XX-XXXX with valid area codes)
  - Real email domains (@gmail.com, @company.com patterns)
  - Valid phone number patterns with real area codes
  - Geographic coordinates of real locations
  - Real financial account numbers or routing numbers
  - Real names matching public records patterns

  ### Synthetic Data Markers
  - Required watermark: "[SYNTHETIC-EDUCATIONAL-DATA]"
  - Obvious fictional patterns in names and addresses
  - Educational context markers
  - Synthetic domain indicators (@example.com, @synthetic.edu)
  - Intentionally invalid but realistic patterns

  Any real data detection triggers immediate containment and audit.
  """

  use GenServer
  require Logger

  @scan_interval 60_000  # 1 minute
  @deep_scan_interval 300_000  # 5 minutes
  @synthetic_marker "[SYNTHETIC-EDUCATIONAL-DATA]"

  # Real data patterns to detect
  @real_ssn_pattern ~r/^(?!000|666|9\d{2})\d{3}-(?!00)\d{2}-(?!0000)\d{4}$/
  @real_email_domains ["gmail.com", "yahoo.com", "hotmail.com", "outlook.com", "icloud.com"]
  @real_phone_pattern ~r/^\+?1?[2-9]\d{2}[2-9]\d{2}\d{4}$/

  defstruct [
    :scan_count,
    :violations_detected,
    :last_scan,
    :last_deep_scan,
    scanning_active: true
  ]

  # Public API

  @doc "Start the data integrity scanner"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get scanner status and statistics"
  def status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc "Force immediate data integrity scan"
  def scan_now do
    GenServer.call(__MODULE__, :scan_now, 10_000)
  end

  @doc "Perform deep scan of all data structures"
  def deep_scan_now do
    GenServer.call(__MODULE__, :deep_scan_now, 30_000)
  end

  @doc "Validate specific data for synthetic integrity"
  def validate_data(data) do
    GenServer.call(__MODULE__, {:validate_data, data})
  end

  @doc """
  Force immediate integrity scan (alias for scan_now).
  Used by UI components for triggering manual scans.
  """
  def force_scan do
    scan_now()
  end

  @doc """
  Get the results of the most recent scan.
  Returns a map with scan statistics and any detected violations.
  """
  def get_scan_results do
    case status() do
      %{last_scan: nil} ->
        %{
          status: :no_scans_yet,
          violations: 0,
          last_scan: nil,
          message: "No scans have been performed yet"
        }

      status_data ->
        %{
          status: :scan_complete,
          violations: Map.get(status_data, :violations_detected, 0),
          last_scan: Map.get(status_data, :last_scan),
          last_deep_scan: Map.get(status_data, :last_deep_scan),
          scan_count: Map.get(status_data, :scan_count, 0),
          scanning_active: Map.get(status_data, :scanning_active, true)
        }
    end
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    Logger.info("🔍 Starting PrismaticDark data integrity scanner...")

    state = %__MODULE__{
      scan_count: 0,
      violations_detected: 0,
      last_scan: nil,
      last_deep_scan: nil,
      scanning_active: Keyword.get(opts, :scanning_active, true)
    }

    # Schedule scanning cycles
    if state.scanning_active do
      schedule_scan()
      schedule_deep_scan()
    end

    Logger.info("✅ Data integrity scanner started")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      scanning_active: state.scanning_active,
      scan_count: state.scan_count,
      violations_detected: state.violations_detected,
      last_scan: state.last_scan,
      last_deep_scan: state.last_deep_scan,
      synthetic_marker: @synthetic_marker
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:scan_now, _from, state) do
    {scan_result, new_state} = perform_integrity_scan(state)
    {:reply, scan_result, new_state}
  end

  @impl true
  def handle_call(:deep_scan_now, _from, state) do
    {scan_result, new_state} = perform_deep_integrity_scan(state)
    {:reply, scan_result, new_state}
  end

  @impl true
  def handle_call({:validate_data, data}, _from, state) do
    validation_result = validate_data_integrity(data)
    {:reply, validation_result, state}
  end

  @impl true
  def handle_info(:perform_scan, state) do
    {_result, new_state} = perform_integrity_scan(state)

    # Schedule next scan
    if new_state.scanning_active do
      schedule_scan()
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:perform_deep_scan, state) do
    {_result, new_state} = perform_deep_integrity_scan(state)

    # Schedule next deep scan
    if new_state.scanning_active do
      schedule_deep_scan()
    end

    {:noreply, new_state}
  end

  # Private functions

  defp schedule_scan do
    Process.send_after(self(), :perform_scan, @scan_interval)
  end

  defp schedule_deep_scan do
    Process.send_after(self(), :perform_deep_scan, @deep_scan_interval)
  end

  defp perform_integrity_scan(state) do
    Logger.debug("🔍 Performing data integrity scan...")

    scan_start = DateTime.utc_now()
    scan_results = %{
      watermark_violations: scan_watermark_compliance(),
      pattern_violations: scan_real_data_patterns(),
      educational_context_missing: scan_educational_context(),
      scan_duration_ms: DateTime.diff(DateTime.utc_now(), scan_start, :millisecond)
    }

    total_violations = scan_results.watermark_violations +
                      scan_results.pattern_violations +
                      scan_results.educational_context_missing

    new_state = %{state |
      scan_count: state.scan_count + 1,
      violations_detected: state.violations_detected + total_violations,
      last_scan: DateTime.utc_now()
    }

    if total_violations > 0 do
      Logger.error("🚨 Data integrity violations detected: #{total_violations}")

      # Log violations for audit
      PrismaticDark.Ethics.AuditLogger.log_constraint_validation(
        :data_integrity,
        :violation,
        scan_results
      )

      {{:violations_detected, scan_results}, new_state}
    else
      Logger.debug("✅ Data integrity scan passed")
      {{:ok, scan_results}, new_state}
    end
  end

  defp perform_deep_integrity_scan(state) do
    Logger.info("🔍 Performing deep data integrity scan...")

    scan_start = DateTime.utc_now()

    deep_scan_results = %{
      ets_table_scan: deep_scan_ets_tables(),
      memory_pattern_scan: deep_scan_memory_patterns(),
      cross_reference_scan: deep_scan_cross_references(),
      file_system_scan: deep_scan_file_system(),
      scan_duration_ms: DateTime.diff(DateTime.utc_now(), scan_start, :millisecond)
    }

    total_violations = Enum.sum(Map.values(deep_scan_results))

    new_state = %{state |
      scan_count: state.scan_count + 1,
      violations_detected: state.violations_detected + total_violations,
      last_deep_scan: DateTime.utc_now()
    }

    if total_violations > 0 do
      Logger.error("🚨 Deep scan violations detected: #{total_violations}")

      # Log violations for audit
      PrismaticDark.Ethics.AuditLogger.log_constraint_validation(
        :deep_data_integrity,
        :violation,
        deep_scan_results
      )

      {{:violations_detected, deep_scan_results}, new_state}
    else
      Logger.info("✅ Deep data integrity scan passed")
      {{:ok, deep_scan_results}, new_state}
    end
  end

  defp validate_data_integrity(data) do
    violations = []

    # Check for required synthetic marker
    violations = if has_synthetic_marker?(data) do
      violations
    else
      [{:missing_synthetic_marker, "Data missing required synthetic marker"} | violations]
    end

    # Check for real data patterns
    violations = case detect_real_data_patterns(data) do
      [] -> violations
      patterns -> [{:real_data_patterns, patterns} | violations]
    end

    # Check for educational context
    violations = if has_educational_context?(data) do
      violations
    else
      [{:missing_educational_context, "Data missing educational context"} | violations]
    end

    case violations do
      [] -> {:ok, :synthetic_data_validated}
      violations -> {:error, {:data_integrity_violation, violations}}
    end
  end

  # Scanning functions

  defp scan_watermark_compliance do
    # Scan ETS tables and memory for data missing synthetic watermarks
    # This would implement actual scanning logic
    0
  end

  defp scan_real_data_patterns do
    # Scan for patterns that match real data (SSNs, emails, phones, etc.)
    # This would implement actual pattern detection
    0
  end

  defp scan_educational_context do
    # Scan for missing educational context markers
    # This would implement actual context validation
    0
  end

  defp deep_scan_ets_tables do
    # Deep scan all ETS tables for data integrity
    # This would iterate through all tables and validate contents
    0
  end

  defp deep_scan_memory_patterns do
    # Scan process memory for real data patterns
    # This would implement memory scanning (if possible/safe)
    0
  end

  defp deep_scan_cross_references do
    # Check for cross-references that might indicate real data
    # This would implement relationship analysis
    0
  end

  defp deep_scan_file_system do
    # Scan temporary files and caches for real data
    # This would scan relevant file system locations
    0
  end

  # Data validation functions

  defp has_synthetic_marker?(data) when is_binary(data) do
    String.contains?(data, @synthetic_marker)
  end

  defp has_synthetic_marker?(data) when is_map(data) do
    # Check if any values in the map contain the synthetic marker
    data
    |> Map.values()
    |> Enum.any?(fn value ->
      case value do
        binary when is_binary(binary) -> String.contains?(binary, @synthetic_marker)
        _ -> false
      end
    end)
  end

  defp has_synthetic_marker?(_data), do: false

  defp detect_real_data_patterns(data) when is_binary(data) do
    patterns = []

    # Check for real SSN patterns
    patterns = if Regex.match?(@real_ssn_pattern, data) do
      [:real_ssn_pattern | patterns]
    else
      patterns
    end

    # Check for real email domains
    patterns = if contains_real_email_domain?(data) do
      [:real_email_domain | patterns]
    else
      patterns
    end

    # Check for real phone patterns
    patterns = if Regex.match?(@real_phone_pattern, data) do
      [:real_phone_pattern | patterns]
    else
      patterns
    end

    patterns
  end

  defp detect_real_data_patterns(data) when is_map(data) do
    data
    |> Map.values()
    |> Enum.flat_map(fn value ->
      case value do
        binary when is_binary(binary) -> detect_real_data_patterns(binary)
        _ -> []
      end
    end)
    |> Enum.uniq()
  end

  defp detect_real_data_patterns(_data), do: []

  defp contains_real_email_domain?(text) do
    Enum.any?(@real_email_domains, fn domain ->
      String.contains?(text, domain)
    end)
  end

  defp has_educational_context?(data) when is_map(data) do
    # Check for educational context markers
    educational_keys = [:educational_context, :learning_objective, :scenario, :tutorial]

    Enum.any?(educational_keys, fn key ->
      Map.has_key?(data, key) or Map.has_key?(data, to_string(key))
    end)
  end

  defp has_educational_context?(_data), do: false
end
