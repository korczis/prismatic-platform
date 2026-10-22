defmodule PrismaticCer.OSINT.SupplierRisk do
  @moduledoc """
  Supplier Risk Assessment for CER Employee Screening.

  Analyzes employee connections to supplier companies and assesses
  risks related to:
  - **Dodavatelské riziko** - Supplier risk assessment
  - **Přidružení k firmám** - Company affiliation analysis
  - **Prověřenost firmy** - Company verification status
  - **Riziko personálního outsourcingu** - Personnel outsourcing risk

  ## CER Compliance

  Supports Law 266/2025 Sb. section 15 requirements for comprehensive
  employee vetting including:
  - Identification of business relationships
  - Assessment of connected company health
  - Detection of high-risk outsourcing patterns
  - Supplier-related integrity risks

  ## Risk Factors

  1. **Company Affiliation Risk** - Employee connections to risky companies
  2. **Supplier Verification Risk** - Unverified or problematic supplier relationships
  3. **Personnel Outsourcing Risk** - Patterns suggesting indirect employment
  4. **Cross-Entity Risk Propagation** - Risk inheritance from connected entities

  ## Example

      {:ok, risk_profile} = SupplierRisk.analyze("Jan Novak", %{
        ico: "12345678",
        include_deep_analysis: true
      })

      risk_profile.company_affiliations
      # => [%{company_name: "ABC s.r.o.", ico: "87654321", role: "jednatel", risk_level: :low}]

      risk_profile.outsourcing_risks
      # => [%{pattern: :contractor_pattern, confidence: 0.75, description: "..."}]
  """

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CommercialRegister, CourtCases, Isir}

  require Logger

  # The lookups `verify_single_company/2` runs for each affiliated company.
  @company_lookup_sources [:isir, :court_cases, :ares]

  # Cache TTLs of a profile, in seconds (`PrismaticCer.Cache.put/4` takes seconds): 4 hours
  # when every source was read, one minute when one was not (`cache_ttl_seconds/1`).
  @cache_ttl_seconds 4 * 60 * 60
  @unread_cache_ttl_seconds 60

  @profile_sources [:ares, :commercial_register, :isir, :court_cases]

  @type company_affiliation :: %{
          company_name: String.t(),
          ico: String.t(),
          role: String.t(),
          role_type: atom(),
          company_status: atom(),
          company_risk_level: atom(),
          risk_factors: [map()],
          verification_status: atom(),
          start_date: Date.t() | nil,
          end_date: Date.t() | nil
        }

  @type outsourcing_risk :: %{
          pattern_type: atom(),
          confidence: float(),
          description: String.t(),
          indicators: [String.t()],
          severity: atom()
        }

  @type supplier_verification :: %{
          ico: String.t(),
          company_name: String.t(),
          verification_status: atom(),
          not_checked: [atom()],
          verification_checks: [map()],
          overall_health: atom(),
          financial_indicators: map(),
          legal_status: map()
        }

  @type supplier_risk_profile :: %{
          person_name: String.t(),
          analyzed_at: DateTime.t(),
          company_affiliations: [company_affiliation()],
          outsourcing_risks: [outsourcing_risk()],
          supplier_verifications: [supplier_verification()],
          risk_score: float(),
          risk_level: atom(),
          confidence_level: float(),
          review_required: boolean(),
          sources_checked: [atom()],
          sources_not_checked: [atom()],
          metadata: map()
        }

  # Role types and their risk implications
  @high_risk_roles [:jednatel, :prokurista, :statutory_board, :beneficial_owner]
  @medium_risk_roles [:board_member, :authorized_signatory, :manager]
  @low_risk_roles [:employee, :contractor, :consultant]

  # Outsourcing pattern indicators - used in outsourcing_indicator?/1
  @outsourcing_indicators [
    :multiple_active_affiliations,
    :frequent_company_changes,
    :self_employment_pattern,
    :high_risk_company_connection,
    :agency_employment_pattern
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyzes supplier-related risks for an employee.

  Performs:
  - Company affiliation discovery via ARES and Commercial Register
  - Company health assessment for each affiliation
  - Outsourcing pattern detection
  - Cross-entity risk propagation

  ## Parameters

  - `person_name` - Full name of the person to analyze
  - `params` - Analysis parameters:
    - `:ico` - Employer ICO (optional, for context)
    - `:birth_date` - Birth date for better matching
    - `:include_deep_analysis` - Deep company analysis (default: true)
    - `:timeout` - Analysis timeout in ms (default: 45_000)

  ## Returns

  `{:ok, supplier_risk_profile}` or `{:error, reason}`
  """
  @spec analyze(String.t(), map()) :: {:ok, supplier_risk_profile()} | {:error, term()}
  def analyze(person_name, params \\ %{})

  def analyze(nil, _params), do: {:error, :name_required}
  def analyze("", _params), do: {:error, :name_required}

  def analyze(person_name, params) when is_binary(person_name) do
    start_time = System.monotonic_time(:millisecond)
    normalized_name = normalize_name(person_name)

    Telemetry.emit_osint_start(%{source: :supplier_risk, name: normalized_name})

    with {:ok, affiliations, discovery_not_checked} <-
           discover_company_affiliations(normalized_name, params),
         {:ok, verified_affiliations} <- verify_company_health(affiliations, params),
         {:ok, outsourcing_risks} <- detect_outsourcing_patterns(verified_affiliations, params),
         {:ok, risk_assessment} <- calculate_supplier_risk(verified_affiliations, outsourcing_risks) do
      profile =
        build_risk_profile(
          normalized_name,
          verified_affiliations,
          outsourcing_risks,
          risk_assessment,
          params,
          discovery_not_checked
        )

      cache_key = build_cache_key(normalized_name, Map.get(params, :birth_date))
      :ok = cache_profile(cache_key, profile)

      duration = System.monotonic_time(:millisecond) - start_time
      Telemetry.emit_osint_stop(duration, %{source: :supplier_risk, risk_level: profile.risk_level})

      Logger.info(
        "Supplier risk analysis complete for #{normalized_name}: " <>
          "affiliations=#{length(verified_affiliations)}, risk_level=#{profile.risk_level}"
      )

      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.warning("Supplier risk analysis failed for #{person_name}: #{inspect(reason)}")
        error
    end

    # ZERO:BARE_RESCUE_OK - internal task boundaries (discover/verify) already rescue their own bodies
  rescue
    e ->
      Logger.error("Supplier risk analysis exception: #{inspect(e)}")
      {:error, {:analysis_failed, e}}
  end

  @doc false
  # The cache TTL of `profile`, in seconds (GitLab #2122, the rule of #2142 item 6). Only a
  # profile in which every source was read is kept for 4 hours. One with a source in
  # `sources_not_checked` was kept for 4 hours too, so a transient outage was served as "not
  # checked" until it expired; it is now kept for one minute. While the court-cases adapter
  # answers `:not_implemented`, that is every profile with an assessed company. Public for
  # offline tests.
  @spec cache_ttl_seconds(map()) :: pos_integer()
  def cache_ttl_seconds(%{sources_not_checked: []}), do: @cache_ttl_seconds
  def cache_ttl_seconds(_profile), do: @unread_cache_ttl_seconds

  @doc false
  # Puts `profile` into the `:cer_supplier_risk` cache for `cache_ttl_seconds/1`. Public for
  # offline tests.
  @spec cache_profile(term(), map()) :: :ok
  def cache_profile(cache_key, profile) do
    Cache.put(:cer_supplier_risk, cache_key, profile, ttl: cache_ttl_seconds(profile))
  end

  @doc """
  Converts supplier risk profile to screening findings.

  ## Returns

  List of finding maps compatible with PrismaticCer.Screening
  """
  @spec to_findings(supplier_risk_profile()) :: [map()]
  def to_findings(%{} = profile) do
    affiliation_findings = Enum.flat_map(profile.company_affiliations, &affiliation_to_finding/1)
    outsourcing_findings = Enum.map(profile.outsourcing_risks, &outsourcing_to_finding/1)

    affiliation_findings ++ outsourcing_findings
  end

  @doc """
  Calculates the overall risk score for the supplier risk profile.
  """
  @spec calculate_risk_score(supplier_risk_profile()) :: float()
  def calculate_risk_score(%{} = profile) do
    profile.risk_score
  end

  # ============================================================================
  # Private Functions - Affiliation Discovery
  # ============================================================================

  defp discover_company_affiliations(name, params) do
    timeout = Map.get(params, :timeout) || 30_000

    results =
      run_lookups(
        [
          fn -> ares_affiliations(name) end,
          fn -> search_commercial_register(name, params) end
        ],
        timeout
      )

    discovery_result(results)
  end

  @doc false
  # Combines the two discovery searches, `[ares_result, register_result]`, into the
  # affiliations found and the sources that were not checked. Public for offline tests.
  @spec discovery_result([{:ok, [map()]} | {:error, term()}]) ::
          {:ok, [map()], [:ares | :commercial_register]}
  def discovery_result([ares_result, register_result] = results) do
    # A failed search is a source that was not checked, not "no affiliations" (GitLab #2105).
    not_checked =
      for {source, {:error, _reason}} <- [ares: ares_result, commercial_register: register_result],
          do: source

    affiliations =
      results
      |> Enum.flat_map(fn
        {:ok, affs} -> affs
        {:error, _} -> []
      end)
      |> deduplicate_affiliations()

    {:ok, affiliations, not_checked}
  end

  @doc false
  # ARES v3 has no search by an engaged person's name: `Ares.search_by_person/2` answers
  # `{:error, :not_publicly_searchable}` without a request (GitLab #2122), so ARES is a
  # source that was not checked, never "no affiliations". Statutory bodies of a known IČO
  # come from `CommercialRegister` below. Public for offline tests.
  @spec ares_affiliations(String.t()) :: {:error, term()}
  def ares_affiliations(name) do
    {:error, reason} = Ares.search_by_person(name)
    Logger.debug("ARES person search not available: #{inspect(reason)}")
    {:error, reason}
  end

  defp search_commercial_register(name, _params) do
    case CommercialRegister.search(name, search_type: :name) do
      {:ok, results} ->
        affiliations =
          results
          |> Enum.map(&parse_or_affiliation/1)
          |> Enum.reject(&is_nil/1)

        {:ok, affiliations}

      {:error, reason} ->
        Logger.debug("Commercial Register search failed: #{inspect(reason)}")
        {:error, reason}
    end

    # CommercialRegister scrapes HTML and parses dates/amounts via String.to_integer/to_float,
    # which raise ArgumentError on malformed registry data: a page that was not read.
  rescue
    e in [ArgumentError] -> {:error, {:malformed_register_data, e}}
  end

  defp parse_or_affiliation(result) do
    data = result.data || %{}

    %{
      company_name: Map.get(data, :company_name) || Map.get(data, :obchodni_firma) || "Unknown",
      ico: Map.get(data, :ico) || "",
      role: Map.get(data, :role) || Map.get(data, :funkce) || "associated",
      role_type: classify_role(Map.get(data, :role) || Map.get(data, :funkce)),
      company_status: parse_company_status(Map.get(data, :status) || Map.get(data, :stav)),
      company_risk_level: :unknown,
      risk_factors: [],
      verification_status: :pending,
      start_date: parse_date(Map.get(data, :start_date) || Map.get(data, :vznik_funkce)),
      end_date: parse_date(Map.get(data, :end_date) || Map.get(data, :zanik_funkce)),
      source: :commercial_register
    }

    # result.data field access raises KeyError when a Commercial Register result lacks :data
  rescue
    _e in [KeyError] -> nil
  end

  defp classify_role(nil), do: :employee

  defp classify_role(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["jednatel", "jednatele"]) -> :jednatel
      String.contains?(role_lower, ["prokurista"]) -> :prokurista
      String.contains?(role_lower, ["předseda", "místopředseda", "člen představenstva"]) -> :statutory_board
      String.contains?(role_lower, ["skutečný vlastník", "beneficial"]) -> :beneficial_owner
      String.contains?(role_lower, ["člen dozorčí"]) -> :board_member
      String.contains?(role_lower, ["zmocněnec", "zástupce"]) -> :authorized_signatory
      String.contains?(role_lower, ["ředitel", "manager", "vedoucí"]) -> :manager
      String.contains?(role_lower, ["zaměstnanec"]) -> :employee
      String.contains?(role_lower, ["dodavatel", "contractor"]) -> :contractor
      true -> :employee
    end
  end

  defp classify_role(_), do: :employee

  # The subject states of ARES v3 (`seznamRegistraci.stavZdroje*`, code list StavZdroje,
  # captured in apps/prismatic/test/fixtures/ares/ciselnik_stav_zdroje_com.json), plus
  # "NEAKTIVNI", which `Ares.format_record/1` answers for a record with `datumZaniku` and no
  # source state. A subject that ceased to exist is dissolved; LOGICKY_SMAZANY (a record
  # deleted from the source), NEEXISTUJICI (not in that source) and BUDOUCI (not yet in
  # force) state nothing about the company and stay `:unknown`.
  @ares_states %{
    "AKTIVNI" => :active,
    "ZANIKLY" => :dissolved,
    "HISTORICKY" => :dissolved,
    "NEAKTIVNI" => :dissolved,
    "POZASTAVENY" => :suspended,
    "LOGICKY_SMAZANY" => :unknown,
    "NEEXISTUJICI" => :unknown,
    "BUDOUCI" => :unknown
  }

  @doc false
  # A company status, from an ARES v3 subject state (`@ares_states`), the Commercial Register
  # extract states ("AKTIVNI", "V LIKVIDACI", "VYMAZAN") or Czech/English wording. Matching
  # ignores case and diacritics. The words were matched as written ("aktivní", "likvidace",
  # "zaniklá"), so every ARES v3 state and every register state read `:unknown`, and a
  # dissolved company was never flagged (GitLab #2122). "NEAKTIVNI" and "INACTIVE" are not
  # read as active. Public for offline tests.
  @spec parse_company_status(term()) ::
          :active | :in_liquidation | :insolvent | :dissolved | :suspended | :unknown
  def parse_company_status(status) when is_binary(status) do
    normalized = status |> String.trim() |> strip_diacritics() |> String.upcase()

    case Map.fetch(@ares_states, normalized) do
      {:ok, company_status} -> company_status
      :error -> worded_company_status(normalized)
    end
  end

  def parse_company_status(_status), do: :unknown

  defp worded_company_status(normalized) do
    cond do
      String.contains?(normalized, ["LIKVIDAC", "LIQUIDATION"]) -> :in_liquidation
      String.contains?(normalized, ["INSOLVEN", "UPADEK"]) -> :insolvent
      String.contains?(normalized, ["ZANIK", "VYMAZ", "DELETED", "DISSOLVED"]) -> :dissolved
      String.contains?(normalized, ["POZASTAVEN", "SUSPENDED"]) -> :suspended
      String.contains?(normalized, ["NEAKTIVN", "INACTIVE"]) -> :unknown
      String.contains?(normalized, ["AKTIVN", "ACTIVE", "ZAPSAN"]) -> :active
      true -> :unknown
    end
  end

  defp strip_diacritics(text) do
    case :unicode.characters_to_nfd_binary(text) do
      nfd when is_binary(nfd) -> String.replace(nfd, ~r/\p{Mn}/u, "")
      _invalid_utf8 -> text
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(%Date{} = date), do: date

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  defp deduplicate_affiliations(affiliations) do
    affiliations
    |> Enum.uniq_by(fn a -> {a.ico, a.role_type} end)
  end

  # ============================================================================
  # Private Functions - Company Verification
  # ============================================================================

  defp verify_company_health(affiliations, params) do
    include_deep = Map.get(params, :include_deep_analysis) != false
    timeout = Map.get(params, :timeout) || 30_000

    verified =
      affiliations
      |> Enum.map(fn aff ->
        if include_deep and aff.ico != "" do
          verify_single_company(aff, timeout)
        else
          # No company lookup ran: ISIR and court cases were not checked for it.
          Map.merge(aff, %{verification_status: :skipped, checked: [], not_checked: [:isir, :court_cases]})
        end
      end)

    {:ok, verified}
  end

  defp verify_single_company(affiliation, timeout) do
    [insolvency_result, court_result, details_result] =
      run_lookups(
        [
          fn -> check_company_insolvency(affiliation.ico) end,
          fn -> check_company_court_cases(affiliation.ico) end,
          fn -> get_company_details(affiliation.ico) end
        ],
        timeout
      )

    assess_company(affiliation, insolvency_result, court_result, details_result)
  end

  @doc false
  # Runs the company lookups concurrently under a `Task.Supervisor` started for this call,
  # unlinked from the caller, with one shared `timeout`, answers in order (GitLab #2105). A
  # lookup that raises or exits is `{:error, {:exit, reason}}` and one that has not answered is
  # shut down and is `{:error, :timeout}`, so `assess_company/4` lists it as not checked. Linked
  # `Task.async/1` + `Task.await_many/2` let one raising adapter crash the whole analysis.
  # Public for offline tests.
  @spec run_lookups([(-> term())], timeout()) :: [term()]
  def run_lookups(lookups, timeout) do
    {:ok, supervisor} = Task.Supervisor.start_link()

    try do
      lookups
      |> Enum.map(&Task.Supervisor.async_nolink(supervisor, &1))
      |> Task.yield_many(timeout)
      |> Enum.map(fn {task, answer} -> lookup_answer(answer || Task.shutdown(task, :brutal_kill)) end)
    after
      Supervisor.stop(supervisor)
    end
  end

  defp lookup_answer({:ok, answer}), do: answer
  defp lookup_answer({:exit, reason}), do: {:error, {:exit, reason}}
  defp lookup_answer(nil), do: {:error, :timeout}

  @doc false
  # Folds the three company lookups into the affiliation (GitLab #2105). A lookup that errors
  # (ISIR, court cases, ARES details) used to be ignored and the company still marked
  # `:verified`; it is now listed in the affiliation's `not_checked` (the rest in `checked`)
  # and the company is only `:partial`ly verified. Public for offline tests.
  @spec assess_company(map(), term(), term(), term()) :: map()
  def assess_company(affiliation, insolvency_result, court_result, details_result) do
    risk_factors = []
    company_risk_level = :minimal

    # Process insolvency
    {risk_factors, company_risk_level} =
      case insolvency_result do
        {:ok, []} ->
          {risk_factors, company_risk_level}

        {:ok, proceedings} ->
          active_count = Enum.count(proceedings, &(Map.get(&1.data, :status) in ["active", "pending", "aktivní"]))

          new_factors =
            if active_count > 0 do
              [%{type: :active_insolvency, count: active_count, severity: :critical}]
            else
              [%{type: :historical_insolvency, count: length(proceedings), severity: :warning}]
            end

          new_level = if active_count > 0, do: :critical, else: max_risk_level(company_risk_level, :medium)
          {risk_factors ++ new_factors, new_level}

        {:error, _} ->
          {risk_factors, company_risk_level}
      end

    # Process court cases
    {risk_factors, company_risk_level} =
      case court_result do
        {:ok, []} ->
          {risk_factors, company_risk_level}

        {:ok, [_ | _] = cases} ->
          active_count = Enum.count(cases, &(Map.get(&1.data, :status) in ["active", "pending", "probiha"]))

          new_factors = [
            %{
              type: :court_cases,
              total: length(cases),
              active: active_count,
              severity: severity_for_cases(active_count)
            }
          ]

          new_level = if active_count > 2, do: max_risk_level(company_risk_level, :high), else: company_risk_level
          {risk_factors ++ new_factors, new_level}

        {:error, reason} ->
          Logger.warning("Court cases not checked for #{affiliation.ico}: #{inspect(reason)}")
          {risk_factors, company_risk_level}
      end

    not_checked =
      for {source, {:error, _reason}} <- [
            isir: insolvency_result,
            court_cases: court_result,
            ares: details_result
          ],
          do: source

    # Process company details (status)
    {risk_factors, company_risk_level, company_status} =
      case details_result do
        {:ok, details} ->
          status = merged_status(Map.get(details, :status), affiliation.company_status)

          {new_factors, new_level} =
            case status do
              :in_liquidation ->
                {[%{type: :company_in_liquidation, severity: :critical}], max_risk_level(company_risk_level, :high)}

              :insolvent ->
                {[%{type: :company_insolvent, severity: :critical}], max_risk_level(company_risk_level, :critical)}

              :dissolved ->
                {[%{type: :company_dissolved, severity: :warning}], max_risk_level(company_risk_level, :medium)}

              _ ->
                {[], company_risk_level}
            end

          {risk_factors ++ new_factors, new_level, status}

        {:error, _} ->
          {risk_factors, company_risk_level, affiliation.company_status}
      end

    affiliation
    |> Map.merge(%{
      company_status: company_status,
      company_risk_level: company_risk_level,
      risk_factors: risk_factors,
      verification_status: if(not_checked == [], do: :verified, else: :partial),
      liquidation: liquidation(details_result, company_status)
    })
    |> Map.merge(%{checked: @company_lookup_sources -- not_checked, not_checked: not_checked})

    # insolvency/court result items are accessed via `.data` (e.g. Map.get(&1.data, :status));
    # a malformed record without :data raises KeyError.
  rescue
    e in [KeyError] ->
      Logger.warning("Company verification failed for #{affiliation.ico}: #{inspect(e)}")

      Map.merge(affiliation, %{
        verification_status: :failed,
        checked: [],
        not_checked: @company_lookup_sources
      })
  end

  # The ARES status of a company, unless the Commercial Register stated a finding that ARES
  # cannot: the ARES base record shows neither liquidation nor insolvency (a company in
  # liquidation is AKTIVNI there), so its :active or :unknown never clears a register's
  # :in_liquidation, :insolvent, :dissolved or :suspended (GitLab #2122).
  defp merged_status(nil, register_status), do: register_status

  defp merged_status(ares_status, register_status)
       when ares_status in [:active, :unknown] and
              register_status in [:in_liquidation, :insolvent, :dissolved, :suspended], do: register_status

  # An ARES :suspended does not show liquidation or insolvency either: the register's finding,
  # which carries a risk factor, stands (review of GitLab #2122).
  defp merged_status(:suspended, register_status) when register_status in [:in_liquidation, :insolvent, :dissolved],
    do: register_status

  defp merged_status(ares_status, _register_status), do: ares_status

  # Whether the company is in liquidation: stated by a status that says so, otherwise not
  # determined (the ARES base record does not carry it, `company_details/1`).
  defp liquidation(_details_result, :in_liquidation), do: :in_liquidation
  defp liquidation({:ok, %{liquidation: liquidation}}, _status), do: liquidation
  defp liquidation(_details_result, _status), do: :not_determined

  defp check_company_insolvency(ico), do: insolvency_lookup(fn -> Isir.search_by_ico(ico) end)

  @doc false
  # Runs an ISIR search. Isir scrapes HTML and parses dates/counts via String.to_integer, which
  # raises ArgumentError on malformed insolvency register data: a register that was not read,
  # never {:ok, []} (GitLab #2105). Public, with the search as an argument, so the rescue can
  # be driven offline (GitLab #2120).
  @spec insolvency_lookup((-> term())) :: term()
  def insolvency_lookup(search) when is_function(search, 0) do
    search.()
  rescue
    e in [ArgumentError] -> {:error, {:malformed_register_data, e}}
  end

  # The adapter parses nothing (it answers {:error, :not_implemented}); an error is a source
  # that was not checked, never {:ok, []} (GitLab #2105).
  defp check_company_court_cases(ico) do
    CourtCases.search(ico, search_type: :ico)
  end

  defp get_company_details(ico) do
    ico |> Ares.get_by_ico() |> company_details()
  end

  @doc false
  # The company details `assess_company/4` reads, from an `Ares.get_by_ico/1` answer (the
  # record `Ares.format_record/1` maps). The adapter returns the record itself, not wrapped in
  # `:data`; reading `company.data` raised KeyError for every company, which was rescued into
  # `{:error, :details_unavailable}` and would now mark every company's ARES lookup as not
  # checked (GitLab #2105).
  #
  # `status` is the ARES v3 subject state read by `parse_company_status/1`; a record with a
  # termination date (`datumZaniku`) is `:dissolved` whatever its state (GitLab #2122).
  # Liquidation is not in the ARES base record: a company in liquidation (Sberbank CZ, a.s. v
  # likvidaci, 25083325) is AKTIVNI there, with no termination date. `liquidation` is therefore
  # `:not_determined`, never a guess that the company is not in liquidation; the VR record
  # (`ekonomicke-subjekty-vr`) or the Commercial Register states it. Public for offline tests.
  @spec company_details({:ok, map()} | {:error, term()}) :: {:ok, map()} | {:error, term()}
  def company_details({:ok, company}) when is_map(company) do
    data = Map.get(company, :data) || company
    termination_date = Map.get(data, :termination_date)

    status =
      if termination_date,
        do: :dissolved,
        else: parse_company_status(Map.get(data, :status) || Map.get(data, :stav))

    {:ok,
     %{
       status: status,
       termination_date: termination_date,
       liquidation: :not_determined,
       legal_form: Map.get(data, :legal_form) || Map.get(data, :pravni_forma),
       capital: Map.get(data, :capital) || Map.get(data, :zakladni_kapital)
     }}
  end

  def company_details({:error, reason}), do: {:error, reason}

  defp severity_for_cases(active_count) when active_count > 3, do: :critical
  defp severity_for_cases(active_count) when active_count > 0, do: :warning
  defp severity_for_cases(_), do: :info

  defp max_risk_level(current, new) do
    levels = [:minimal, :low, :medium, :high, :critical]
    current_idx = Enum.find_index(levels, &(&1 == current)) || 0
    new_idx = Enum.find_index(levels, &(&1 == new)) || 0
    Enum.at(levels, max(current_idx, new_idx))
  end

  # ============================================================================
  # Private Functions - Outsourcing Detection
  # ============================================================================

  defp detect_outsourcing_patterns(affiliations, _params) do
    risks = []

    # Pattern 1: Multiple active roles (possible contractor pattern)
    active_roles = Enum.filter(affiliations, &is_nil(&1.end_date))

    risks =
      if length(active_roles) > 2 do
        [
          %{
            pattern_type: :multiple_active_affiliations,
            confidence: min(0.9, 0.5 + length(active_roles) * 0.1),
            description:
              "Osoba má #{length(active_roles)} aktivních firemních vazeb, což může naznačovat outsourcingový vzorec",
            indicators: Enum.map(active_roles, &"#{&1.company_name} (#{&1.role})"),
            severity: if(length(active_roles) > 4, do: :warning, else: :info)
          }
          | risks
        ]
      else
        risks
      end

    # Pattern 2: Recent company changes
    recent_changes =
      affiliations
      |> Enum.filter(fn a ->
        a.end_date != nil and
          Date.diff(Date.utc_today(), a.end_date) < 365
      end)

    risks =
      if length(recent_changes) >= 2 do
        [
          %{
            pattern_type: :frequent_company_changes,
            confidence: min(0.85, 0.4 + length(recent_changes) * 0.15),
            description: "#{length(recent_changes)} změn firemních vazeb za poslední rok",
            indicators: Enum.map(recent_changes, &"#{&1.company_name} (ukončeno #{&1.end_date})"),
            severity: if(length(recent_changes) > 3, do: :warning, else: :info)
          }
          | risks
        ]
      else
        risks
      end

    # Pattern 3: Self-employment indicator (jednatel role)
    self_employment_roles =
      Enum.filter(active_roles, &(&1.role_type in [:jednatel, :beneficial_owner]))

    risks =
      case {self_employment_roles, active_roles} do
        {[_ | _], [_, _ | _]} ->
          [
            %{
              pattern_type: :self_employment_pattern,
              confidence: 0.70,
              description: "Osoba je jednatelem/vlastnikem firmy a soucasne ma dalsi firemni vazby",
              indicators: Enum.map(self_employment_roles, &"#{&1.company_name} (#{&1.role})"),
              severity: :info
            }
            | risks
          ]

        _ ->
          risks
      end

    # Pattern 4: High-risk company connections
    high_risk_affiliations =
      Enum.filter(affiliations, &(&1.company_risk_level in [:high, :critical]))

    risks =
      case high_risk_affiliations do
        [_ | _] ->
          [
            %{
              pattern_type: :high_risk_company_connection,
              confidence: 0.90,
              description: "Vazby na #{length(high_risk_affiliations)} vysoce rizikovou(e) spolecnost(i)",
              indicators: Enum.map(high_risk_affiliations, &"#{&1.company_name} (riziko: #{&1.company_risk_level})"),
              severity: :critical
            }
            | risks
          ]

        [] ->
          risks
      end

    {:ok, risks}
  end

  @doc false
  def outsourcing_indicator?(pattern_type) do
    pattern_type in @outsourcing_indicators
  end

  # ============================================================================
  # Private Functions - Risk Calculation
  # ============================================================================

  @doc false
  # Every affiliation counts in the score whatever its `verification_status`; only
  # `confidence_level` reads the status. It is the share of companies whose lookups were all
  # read (`:verified`), so a `:partial` company (court cases unread while that adapter answers
  # `:not_implemented`, GitLab #2105) lowers the confidence without leaving the score. The other
  # status readers: `build_supplier_verifications/1` keeps `:verified` and `:partial`;
  # `affiliation_to_finding/1` keys on `company_risk_level` (and adds a finding for `:failed`).
  # Public for offline tests.
  @spec calculate_supplier_risk([map()], [map()]) :: {:ok, map()}
  def calculate_supplier_risk(affiliations, outsourcing_risks) do
    # Base score from affiliations
    affiliation_score =
      affiliations
      |> Enum.map(&affiliation_risk_score/1)
      |> Enum.sum()
      |> safe_float()

    # Score from outsourcing patterns
    outsourcing_score =
      outsourcing_risks
      |> Enum.map(&outsourcing_risk_score/1)
      |> Enum.sum()
      |> safe_float()

    # Combined score (capped at 1.0)
    total_score = min(1.0, affiliation_score + outsourcing_score)

    # Confidence based on data completeness
    verified_count = Enum.count(affiliations, &(&1.verification_status == :verified))

    confidence =
      case affiliations do
        [] -> 1.0
        [_ | _] -> verified_count / length(affiliations)
      end

    risk_level = score_to_risk_level(total_score)

    {:ok,
     %{
       risk_score: Float.round(total_score / 1.0, 3),
       risk_level: risk_level,
       confidence_level: Float.round(confidence / 1.0, 3)
     }}
  end

  defp safe_float(nil), do: 0.0
  defp safe_float(value) when is_integer(value), do: value / 1.0
  defp safe_float(value) when is_float(value), do: value
  defp safe_float(_), do: 0.0

  defp affiliation_risk_score(affiliation) do
    # Role-based risk
    role_risk =
      cond do
        affiliation.role_type in @high_risk_roles -> 0.05
        affiliation.role_type in @medium_risk_roles -> 0.02
        affiliation.role_type in @low_risk_roles -> 0.01
        true -> 0.0
      end

    # Company health risk
    company_risk =
      case affiliation.company_risk_level do
        :critical -> 0.30
        :high -> 0.20
        :medium -> 0.10
        :low -> 0.03
        _ -> 0.0
      end

    # Risk factor penalties
    factor_risk =
      affiliation.risk_factors
      |> Enum.map(fn f ->
        case f.severity do
          :critical -> 0.15
          :warning -> 0.08
          :info -> 0.02
          _ -> 0.0
        end
      end)
      |> Enum.sum()

    role_risk + company_risk + factor_risk
  end

  defp outsourcing_risk_score(risk) do
    base_score =
      case risk.severity do
        :critical -> 0.20
        :warning -> 0.10
        :info -> 0.03
        _ -> 0.0
      end

    base_score * risk.confidence
  end

  defp score_to_risk_level(score) do
    cond do
      score < 0.1 -> :minimal
      score < 0.3 -> :low
      score < 0.5 -> :medium
      score < 0.7 -> :high
      true -> :critical
    end
  end

  # ============================================================================
  # Private Functions - Finding Conversion
  # ============================================================================

  defp affiliation_to_finding(affiliation) do
    findings = []

    # Add finding for risky company connection
    findings =
      if affiliation.company_risk_level in [:high, :critical] do
        [
          %{
            source: :osint_company_affiliation,
            type: :company_affiliation_risk,
            severity: if(affiliation.company_risk_level == :critical, do: :critical, else: :warning),
            description: build_affiliation_description(affiliation),
            data: %{
              company_name: affiliation.company_name,
              ico: affiliation.ico,
              role: affiliation.role,
              company_status: affiliation.company_status,
              risk_level: affiliation.company_risk_level,
              risk_factors: affiliation.risk_factors
            }
          }
          | findings
        ]
      else
        findings
      end

    # Add finding for unverified supplier
    findings =
      if affiliation.verification_status == :failed do
        [
          %{
            source: :osint_supplier_risk,
            type: :supplier_verification_risk,
            severity: :warning,
            description: "Nepodařilo se ověřit společnost #{affiliation.company_name} (IČO: #{affiliation.ico})",
            data: %{
              company_name: affiliation.company_name,
              ico: affiliation.ico,
              verification_status: :failed
            }
          }
          | findings
        ]
      else
        findings
      end

    findings
  end

  defp outsourcing_to_finding(risk) do
    %{
      source: :osint_outsourcing_risk,
      type: :outsourcing_risk,
      severity: risk.severity,
      description: risk.description,
      data: %{
        pattern_type: risk.pattern_type,
        confidence: risk.confidence,
        indicators: risk.indicators
      }
    }
  end

  defp build_affiliation_description(affiliation) do
    status_text =
      case affiliation.company_status do
        :in_liquidation -> "v likvidaci"
        :insolvent -> "v insolvenci"
        :dissolved -> "zaniklá"
        :suspended -> "pozastavená"
        _ -> ""
      end

    risk_factors_text =
      affiliation.risk_factors
      |> Enum.map(fn f ->
        case f.type do
          :active_insolvency -> "#{f.count} aktivní insolvence"
          :historical_insolvency -> "#{f.count} historických insolvencí"
          :court_cases -> "#{f.total} soudních případů (#{f.active} aktivních)"
          :company_in_liquidation -> "společnost v likvidaci"
          :company_insolvent -> "společnost v insolvenci"
          :company_dissolved -> "společnost zaniklá"
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    base = "Vazba na #{affiliation.company_name} (IČO: #{affiliation.ico}) jako #{affiliation.role}"

    details =
      [status_text | risk_factors_text]
      |> Enum.reject(&(&1 == "" or is_nil(&1)))
      |> Enum.join(", ")

    if details == "", do: base, else: "#{base} - #{details}"
  end

  # ============================================================================
  # Private Functions - Profile Building
  # ============================================================================

  defp build_risk_profile(name, affiliations, outsourcing_risks, risk_assessment, params, discovery_not_checked) do
    {sources_checked, sources_not_checked} = source_accounting(affiliations, discovery_not_checked)

    %{
      person_name: name,
      analyzed_at: DateTime.utc_now(),
      company_affiliations: affiliations,
      outsourcing_risks: outsourcing_risks,
      supplier_verifications: build_supplier_verifications(affiliations),
      risk_score: risk_assessment.risk_score,
      risk_level: risk_assessment.risk_level,
      confidence_level: risk_assessment.confidence_level,
      review_required: sources_not_checked != [],
      sources_checked: sources_checked,
      sources_not_checked: sources_not_checked,
      metadata: %{
        employer_ico: Map.get(params, :ico),
        include_deep_analysis: Map.get(params, :include_deep_analysis) != false,
        total_affiliations: length(affiliations),
        high_risk_affiliations: Enum.count(affiliations, &(&1.company_risk_level in [:high, :critical])),
        outsourcing_patterns_detected: length(outsourcing_risks)
      }
    }
  end

  @doc false
  # The sources a company lookup of any affiliation could not read (GitLab #2105). Public for
  # offline tests.
  @spec sources_not_checked([map()]) :: [atom()]
  def sources_not_checked(affiliations) do
    affiliations
    |> Enum.flat_map(&Map.get(&1, :not_checked, []))
    |> Enum.uniq()
  end

  @doc false
  # Which sources this analysis read and which it could not, in `@profile_sources` order
  # (GitLab #2105). Discovery searched ARES and the Commercial Register; each assessed
  # affiliation looked up ISIR, court cases and ARES for its company. A source is checked
  # only if some lookup of it answered and none failed. With no affiliation there was no
  # company to look up, so ISIR and court cases are neither checked nor not checked. Public
  # for offline tests.
  @spec source_accounting([map()], [atom()]) :: {[atom()], [atom()]}
  def source_accounting(affiliations, discovery_not_checked) do
    not_checked = discovery_not_checked ++ sources_not_checked(affiliations)

    queried =
      ([:ares, :commercial_register] -- discovery_not_checked) ++
        Enum.flat_map(affiliations, &Map.get(&1, :checked, []))

    {Enum.filter(@profile_sources, &(&1 in queried and &1 not in not_checked)),
     Enum.filter(@profile_sources, &(&1 in not_checked))}
  end

  @doc false
  # The companies whose lookups ran. A `:partial` company (a lookup could not be read, such
  # as court cases while that adapter answers `:not_implemented`) is listed with what was
  # read and its `not_checked`; filtering on `:verified` alone would drop every company
  # (GitLab #2105). Public for offline tests.
  @spec build_supplier_verifications([map()]) :: [map()]
  def build_supplier_verifications(affiliations) do
    affiliations
    |> Enum.filter(&(&1.verification_status in [:verified, :partial]))
    |> Enum.map(fn a ->
      %{
        ico: a.ico,
        company_name: a.company_name,
        verification_status: a.verification_status,
        not_checked: Map.get(a, :not_checked, []),
        verification_checks: a.risk_factors,
        overall_health: a.company_risk_level,
        financial_indicators: %{},
        legal_status: %{
          status: a.company_status,
          liquidation: Map.get(a, :liquidation, :not_determined)
        }
      }
    end)
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp normalize_name(name) do
    name
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp build_cache_key(name, nil) do
    "supplier_risk:#{String.downcase(name) |> String.replace(" ", "_")}"
  end

  defp build_cache_key(name, birth_date) do
    "supplier_risk:#{String.downcase(name) |> String.replace(" ", "_")}:#{Date.to_iso8601(birth_date)}"
  end
end
