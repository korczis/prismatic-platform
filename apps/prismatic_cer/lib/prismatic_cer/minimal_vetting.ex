defmodule PrismaticCer.MinimalVetting do
  @moduledoc """
  Minimal CER-compliant person vetting module.

  Implements ONLY the legally mandated requirements of Law 266/2025 Sb.:
  - Section 15: Employee vetting (identity, criminal, insolvency)
  - Section 18: Supplier due diligence (basic company checks)

  This module strips away all non-mandatory OSINT features to provide
  fast, cost-effective compliance checking.

  ## Performance Targets
  - Processing time: 2-5 seconds (vs 30s for comprehensive)
  - API calls: 10-20 (vs 500+ for comprehensive)
  - Data points: 20-50 (vs 2000+ for comprehensive)

  ## Usage

      # Employee vetting (Section 15)
      {:ok, result} = MinimalVetting.check_employee("Jan Novak", ~D[1985-03-15])
      result.compliant  # => true/false

      # Supplier vetting (Section 18)
      {:ok, result} = MinimalVetting.check_supplier("12345678")
      result.compliant  # => true/false

  ## Sources that could not be read (GitLab #2105)

  `PrismaticOsintSources.Adapters.Czech.CourtCases` answers `{:error, :not_implemented}`
  (Infosoud has no party-name search). A court lookup that errors is `:error`, never
  `:clean` or `:none`, so the result is `:review_required` with `compliant: false`, and the
  issues list says which records were not checked.
  """

  alias PrismaticCer.Cache
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CourtCases, Isir}

  require Logger

  @type compliance_status :: :compliant | :non_compliant | :review_required

  @type employee_result :: %{
          name: String.t(),
          birth_date: Date.t() | nil,
          compliant: boolean(),
          status: compliance_status(),
          checks: %{
            identity: :verified | :unverified | :error,
            criminal: :clean | :found | :error,
            insolvency: :clean | :active | :error
          },
          issues: [String.t()],
          checked_at: DateTime.t()
        }

  @type supplier_result :: %{
          ico: String.t(),
          company_name: String.t() | nil,
          compliant: boolean(),
          status: compliance_status(),
          checks: %{
            registration: :active | :inactive | :liquidation | :error,
            insolvency: :clean | :active | :error,
            legal_issues: :none | :minor | :major | :error
          },
          issues: [String.t()],
          checked_at: DateTime.t()
        }

  # ============================================================================
  # Public API - Employee Vetting (Law 266/2025 Sb. Section 15)
  # ============================================================================

  @doc """
  Performs minimal CER-compliant employee vetting.

  Only checks legally mandated requirements:
  1. Identity verification (if ICO provided)
  2. Criminal court cases
  3. Active insolvency proceedings

  ## Parameters
  - `name` - Employee full name
  - `birth_date` - Date of birth (for disambiguation)
  - `opts` - Options:
    - `:ico` - Employer's ICO for identity verification
    - `:force_refresh` - Bypass cache (default: false)

  ## Returns
  - `{:ok, result}` - Compliance check result
  - `{:error, reason}` - Error
  """
  @spec check_employee(String.t(), Date.t() | nil, keyword()) ::
          {:ok, employee_result()} | {:error, term()}
  def check_employee(name, birth_date \\ nil, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    ico = Keyword.get(opts, :ico)
    force_refresh = Keyword.get(opts, :force_refresh, false)

    # Check cache first
    cache_key = "minimal:employee:#{name}:#{birth_date}"

    cached_result =
      if !force_refresh do
        case Cache.get(:cer_screening, cache_key) do
          {:ok, cached} ->
            Logger.debug("Minimal vetting cache hit for #{name}")
            cached

          :miss ->
            nil
        end
      end

    result = cached_result || perform_employee_checks(name, birth_date, ico)

    # Cache for 1 hour
    Cache.put(:cer_screening, cache_key, result, ttl: to_timeout(hour: 1))

    duration = System.monotonic_time(:millisecond) - start_time
    Logger.info("Minimal employee vetting completed in #{duration}ms: #{name} => #{result.status}")

    {:ok, result}
  rescue
    e ->
      Logger.error("Minimal employee vetting failed: #{inspect(e)}")
      {:error, :vetting_failed}
  end

  @doc """
  Batch check multiple employees.
  """
  @spec batch_check_employees([{String.t(), Date.t() | nil}], keyword()) ::
          {:ok, [employee_result()]}
  def batch_check_employees(employees, opts \\ []) do
    results =
      Enum.map(employees, fn {name, birth_date} ->
        case check_employee(name, birth_date, opts) do
          {:ok, result} -> result
          {:error, _} -> nil
        end
      end)

    {:ok, Enum.reject(results, &is_nil/1)}
  end

  # ============================================================================
  # Public API - Supplier Vetting (Law 266/2025 Sb. Section 18)
  # ============================================================================

  @doc """
  Performs minimal CER-compliant supplier vetting.

  Only checks legally mandated requirements:
  1. Company registration status
  2. Active insolvency proceedings
  3. Major legal issues (executions, criminal cases)

  Note: Full beneficial ownership analysis available in comprehensive vetting.

  ## Parameters
  - `ico` - Company identification number
  - `opts` - Options:
    - `:force_refresh` - Bypass cache (default: false)

  ## Returns
  - `{:ok, result}` - Compliance check result
  - `{:error, reason}` - Error
  """
  @spec check_supplier(String.t(), keyword()) ::
          {:ok, supplier_result()} | {:error, term()}
  def check_supplier(ico, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    force_refresh = Keyword.get(opts, :force_refresh, false)

    # Validate ICO
    case validate_ico(ico) do
      {:ok, sanitized_ico} ->
        # Check cache first
        cache_key = "minimal:supplier:#{sanitized_ico}"

        cached_result =
          if !force_refresh do
            case Cache.get(:cer_vetting, cache_key) do
              {:ok, cached} ->
                Logger.debug("Minimal supplier cache hit for #{sanitized_ico}")
                cached

              :miss ->
                nil
            end
          end

        result = cached_result || perform_supplier_checks(sanitized_ico)

        # Cache for 6 hours
        Cache.put(:cer_vetting, cache_key, result, ttl: to_timeout(hour: 6))

        duration = System.monotonic_time(:millisecond) - start_time
        Logger.info("Minimal supplier vetting completed in #{duration}ms: #{sanitized_ico} => #{result.status}")

        {:ok, result}

      {:error, :invalid_ico} = error ->
        error
    end
  rescue
    e ->
      Logger.error("Minimal supplier vetting failed: #{inspect(e)}")
      {:error, :vetting_failed}
  end

  @doc """
  Batch check multiple suppliers.
  """
  @spec batch_check_suppliers([String.t()], keyword()) ::
          {:ok, [supplier_result()]}
  def batch_check_suppliers(icos, opts \\ []) do
    results =
      Enum.map(icos, fn ico ->
        case check_supplier(ico, opts) do
          {:ok, result} -> result
          {:error, _} -> nil
        end
      end)

    {:ok, Enum.reject(results, &is_nil/1)}
  end

  # ============================================================================
  # Private Functions - Employee Checks
  # ============================================================================

  defp perform_employee_checks(name, birth_date, ico) do
    checks = %{
      identity: check_identity(name, ico),
      criminal: check_criminal_background(name),
      insolvency: check_personal_insolvency(name, birth_date)
    }

    issues = build_employee_issues(checks)
    status = determine_employee_status(checks)
    compliant = status == :compliant

    %{
      name: name,
      birth_date: birth_date,
      compliant: compliant,
      status: status,
      checks: checks,
      issues: issues,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_identity(_name, nil), do: :unverified

  defp check_identity(_name, ico) do
    case Ares.get_by_ico(ico) do
      {:ok, company} ->
        # Just verify company exists and is active
        if company_active?(company) do
          :verified
        else
          :unverified
        end

      {:error, _} ->
        :error
    end
  end

  defp check_criminal_background(name) do
    name
    |> CourtCases.search(case_type: :criminal)
    |> criminal_background_from_result()
  end

  @doc false
  # Classifies a criminal court search. An adapter error is `:error` (not checked, review
  # required), never `:clean` (GitLab #2105). Public for offline tests.
  @spec criminal_background_from_result({:ok, list()} | {:error, term()}) ::
          :clean | :found | :error
  def criminal_background_from_result(result) do
    case result do
      {:ok, []} ->
        :clean

      {:ok, cases} when is_list(cases) ->
        # Only flag if there are actual criminal cases
        if Enum.any?(cases, &criminal_case?/1) do
          :found
        else
          :clean
        end

      {:error, _} ->
        :error
    end
  end

  defp check_personal_insolvency(name, _birth_date) do
    case Isir.search_by_name(name) do
      {:ok, []} ->
        :clean

      {:ok, proceedings} ->
        # Only flag ACTIVE insolvency
        if Enum.any?(proceedings, &active_insolvency?/1) do
          :active
        else
          :clean
        end

      {:error, _} ->
        :error
    end
  end

  defp criminal_case?(case_data) do
    case_type = get_in(case_data, [:data, :case_type]) || "unknown"
    String.downcase(case_type) in ["criminal", "trestní", "trestni"]
  end

  defp active_insolvency?(proceeding) do
    status = get_in(proceeding, [:data, :status]) || "unknown"
    String.downcase(to_string(status)) in ["active", "aktivní", "aktivni"]
  end

  @doc false
  # Public for offline tests (GitLab #2105): unread criminal records are named as an issue.
  @spec build_employee_issues(map()) :: [String.t()]
  def build_employee_issues(checks) do
    issues = []

    issues =
      if checks.criminal == :found do
        ["Criminal court proceedings found" | issues]
      else
        issues
      end

    issues =
      if checks.insolvency == :active do
        ["Active insolvency proceedings" | issues]
      else
        issues
      end

    issues =
      if checks.identity == :unverified do
        ["Identity not verified" | issues]
      else
        issues
      end

    issues =
      if checks.criminal == :error do
        ["Criminal court records not checked: source unavailable" | issues]
      else
        issues
      end

    Enum.reverse(issues)
  end

  @doc false
  # Public for offline tests (GitLab #2105): unread criminal records or ISIR make the verdict
  # `:review_required`, so `compliant` (`status == :compliant`) is false.
  @spec determine_employee_status(map()) :: compliance_status()
  def determine_employee_status(checks) do
    cond do
      # Major issues = non-compliant
      checks.criminal == :found -> :non_compliant
      checks.insolvency == :active -> :non_compliant
      # Errors require manual review
      checks.criminal == :error -> :review_required
      checks.insolvency == :error -> :review_required
      # Clean = compliant
      true -> :compliant
    end
  end

  # ============================================================================
  # Private Functions - Supplier Checks
  # ============================================================================

  defp perform_supplier_checks(ico) do
    checks = %{
      registration: check_company_registration(ico),
      insolvency: check_company_insolvency(ico),
      legal_issues: check_legal_issues(ico)
    }

    issues = build_supplier_issues(checks)
    status = determine_supplier_status(checks)
    compliant = status == :compliant

    # Get company name if possible
    company_name = get_company_name(ico)

    %{
      ico: ico,
      company_name: company_name,
      compliant: compliant,
      status: status,
      checks: checks,
      issues: issues,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_company_registration(ico) do
    case Ares.get_by_ico(ico) do
      {:ok, company} ->
        cond do
          in_liquidation?(company) -> :liquidation
          company_active?(company) -> :active
          true -> :inactive
        end

      {:error, _} ->
        :error
    end
  end

  defp check_company_insolvency(ico) do
    case Isir.search_by_ico(ico) do
      {:ok, []} ->
        :clean

      {:ok, proceedings} ->
        if Enum.any?(proceedings, &active_insolvency?/1) do
          :active
        else
          :clean
        end

      {:error, _} ->
        :error
    end
  end

  defp check_legal_issues(ico) do
    # For minimal compliance, we only need to know if there are
    # significant legal issues, not the full details

    # Get company name for court case search
    company_name = get_company_name(ico)

    if company_name do
      company_name
      |> CourtCases.search()
      |> legal_issues_from_court_result()
    else
      :error
    end
  end

  @doc false
  # Classifies a court-cases adapter answer (GitLab #2105). An adapter error is a source that
  # was not checked, so it is `:error` (review required), never `:none`: the old mapping of an
  # error to zero cases rendered as `[✓] Legal Issues: NONE`. Public for offline tests.
  @spec legal_issues_from_court_result({:ok, list()} | {:error, term()}) ::
          :none | :minor | :major | :error
  def legal_issues_from_court_result({:ok, cases}) when is_list(cases) do
    cond do
      length(cases) > 5 -> :major
      cases != [] -> :minor
      true -> :none
    end
  end

  def legal_issues_from_court_result({:error, reason}) do
    Logger.warning("Minimal supplier vetting: court cases not checked: #{inspect(reason)}")
    :error
  end

  defp get_company_name(ico) do
    case Ares.get_by_ico(ico) do
      {:ok, company} ->
        Map.get(company, :name) || Map.get(company, :title)

      {:error, _} ->
        nil
    end
  end

  defp company_active?(company) do
    status = Map.get(company, :status, "")
    String.downcase(to_string(status)) in ["active", "aktivní", "aktivni"]
  end

  defp in_liquidation?(company) do
    name = Map.get(company, :name, "") || ""
    status = Map.get(company, :status, "") || ""

    String.contains?(String.downcase(name), "v likvidaci") or
      String.contains?(String.downcase(status), "likvidac")
  end

  defp build_supplier_issues(checks) do
    issues = []

    issues =
      case checks.registration do
        :liquidation -> ["Company in liquidation" | issues]
        :inactive -> ["Company inactive" | issues]
        _ -> issues
      end

    issues =
      if checks.insolvency == :active do
        ["Active insolvency proceedings" | issues]
      else
        issues
      end

    issues =
      case checks.legal_issues do
        :major -> ["Major legal issues found" | issues]
        :minor -> ["Minor legal issues found" | issues]
        :error -> ["Court cases not checked: source unavailable" | issues]
        _ -> issues
      end

    Enum.reverse(issues)
  end

  @doc false
  # Public for offline tests (GitLab #2105).
  @spec determine_supplier_status(map()) :: compliance_status()
  def determine_supplier_status(checks) do
    cond do
      # Major issues = non-compliant
      checks.registration == :liquidation -> :non_compliant
      checks.registration == :inactive -> :non_compliant
      checks.insolvency == :active -> :non_compliant
      checks.legal_issues == :major -> :non_compliant
      # Minor issues = review required
      checks.legal_issues == :minor -> :review_required
      # Errors require manual review
      checks.registration == :error -> :review_required
      checks.insolvency == :error -> :review_required
      checks.legal_issues == :error -> :review_required
      # Clean = compliant
      true -> :compliant
    end
  end

  defp validate_ico(ico) when is_binary(ico) do
    sanitized = String.replace(ico, ~r/\D/, "")

    if String.length(sanitized) == 8 do
      {:ok, sanitized}
    else
      {:error, :invalid_ico}
    end
  end

  defp validate_ico(_), do: {:error, :invalid_ico}

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Generates a simple compliance report.
  """
  @spec generate_report(employee_result() | supplier_result()) :: String.t()
  def generate_report(%{_compliant: _compliant} = result) do
    type = if Map.has_key?(result, :ico), do: "SUPPLIER", else: "EMPLOYEE"

    """
    CER COMPLIANCE CHECK - #{type}
    =====================================
    Date: #{result.checked_at}

    Subject: #{result[:name] || result[:company_name] || result[:ico]}
    #{if result[:birth_date], do: "Birth Date: #{result.birth_date}", else: ""}

    CHECKS PERFORMED:
    #{format_checks(result.checks)}

    ISSUES FOUND:
    #{if Enum.empty?(result.issues), do: "None", else: Enum.join(result.issues, "\n")}

    DECISION: #{String.upcase(to_string(result.status))}
    Compliant: #{if result.compliant, do: "YES", else: "NO"}

    =====================================
    Generated by PrismaticCer Minimal Compliance System
    Law 266/2025 Sb. Compliant
    """
  end

  defp format_checks(checks) do
    checks
    |> Enum.map_join("\n", fn {check, result} ->
      icon =
        case result do
          :verified -> "[✓]"
          :clean -> "[✓]"
          :active -> "[✓]"
          :none -> "[✓]"
          :unverified -> "[?]"
          :minor -> "[!]"
          :found -> "[✗]"
          :major -> "[✗]"
          :inactive -> "[✗]"
          :liquidation -> "[✗]"
          :error -> "[E]"
          _ -> "[ ]"
        end

      "#{icon} #{format_check_name(check)}: #{format_result(result)}"
    end)
  end

  defp format_check_name(check) do
    check
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_result(result) do
    result
    |> to_string()
    |> String.replace("_", " ")
    |> String.upcase()
  end
end
