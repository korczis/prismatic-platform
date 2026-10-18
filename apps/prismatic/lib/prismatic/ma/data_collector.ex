defmodule Prismatic.MA.DataCollector do
  @moduledoc """
  Collects data from Czech OSINT sources for M&A due diligence.

  Sources:
  - CommercialRegister (OR - Obchodní rejstřík): search hit plus current extract
  - ISIR (insolvency register) by IČO, through
    `Prismatic.Registries.JusticeClient.search_insolvency/1`, the client that
    parses the real "lustrace" result markup
  - CourtCases (Justice.cz)
  - Executors (Exekuce)

  Returns the canonical data model defined in `Prismatic.MA.Types`.

  ## Unknown is not clean

  Every source ends up as a `t:Prismatic.MA.Types.source_result/0` with an
  explicit `:status`. A source that failed, crashed or timed out is
  `:unavailable` and contributes no records; the report names it, the risk
  level becomes `:incomplete` unless the sources that did answer already
  justify `:high`, and a red flag lists what could not be checked. A failed
  fetch is never folded into "no records found".

  This holds for the commercial register as much as for the legal sources: an
  unread register, or a subject whose extract could not be read (`:partial`),
  makes the report `:incomplete` and raises a red flag. A struck-off subject
  and an IČO the register does not list raise red flags too.

  ## What is scored

  Only legal findings are scored (`risk.legal`). There is no corporate score:
  nothing computes one. `risk.legal` is `nil` when no legal source was read.

  ## Time budget

  `@collection_timeout` is 120 s. The slowest sources are the commercial
  register (a search and an extract, each up to 30 s, spaced at least 2 s
  apart: 62 s when nothing else is reading the register) and ISIR through
  `JusticeClient` (30 s per attempt, up to three attempts with backoff: about
  95 s). The 2 s spacing is shared by every process of the VM
  (`Prismatic.OSINT.CzechLegal.Clients.RateLimiter`, GitLab #2094), so
  concurrent collections queue for the register and one may run into the
  timeout; it then reports the register as unavailable rather than send
  requests faster. ISIR requests through `JusticeClient` are not spaced:
  concurrent collections send them together.

  Each source runs in its own unlinked task under `Prismatic.TaskSupervisor`,
  so one source raising does not take the collection down with it.

  ## Court cases and enforcement proceedings are not checked

  The `CourtCases` and `Executors` clients answer `{:error, :not_implemented}`
  (captured 2026-10-18, GitLab #2094: Infosoud has no party-name search and
  answers the old endpoint with an application shell; the enforcement site has
  no search and answers 404). Both sources are therefore always `:unavailable`
  and the report says they were not checked.

  `@unverified_when_empty` stays as a guard: if either client is implemented
  and answers `{:ok, []}`, that is still recorded as "no verified result" until
  the client is shown, against captured pages with a positive control, to tell
  a stated empty result from an unread page. Remove the source from the list
  then.
  """

  alias Prismatic.MA.Types
  alias Prismatic.OSINT.CzechLegal.Clients.{CommercialRegister, CourtCases, Executors}
  alias Prismatic.Registries.JusticeClient

  require Logger

  @type collection_result :: {:ok, Types.report()}

  @task_supervisor Prismatic.TaskSupervisor
  @collection_timeout 120_000
  @legal_sources [:isir, :court_cases, :executors]
  @unverified_when_empty [:court_cases, :executors]

  @source_labels %{
    commercial_register: "Commercial Register",
    isir: "ISIR (insolvency register)",
    court_cases: "Court cases",
    executors: "Enforcement proceedings"
  }

  @doc """
  Collect all available data for a company by IČO.

  Always returns `{:ok, report}`; what could not be collected is carried in
  `report.sources` and `report.risk.unavailable_sources`.
  """
  @spec collect(Types.subject_ref()) :: collection_result()
  def collect(%{ico: ico, name: name} = subject_ref) do
    Logger.info("Collecting data for: #{name} (#{ico})")

    sources =
      run_sources(
        commercial_register: fn -> fetch_commercial_register(subject_ref) end,
        isir: fn -> fetch_insolvencies(ico) end,
        court_cases: fn -> fetch_court_cases(name) end,
        executors: fn -> fetch_enforcement(name) end
      )

    {:ok, build_report(subject_ref, sources)}
  end

  @doc """
  Human-readable name of a source key.
  """
  @spec source_label(atom()) :: String.t()
  def source_label(source), do: Map.get(@source_labels, source, to_string(source))

  @doc """
  Build the canonical report from per-source results.

  `raw_sources` maps each source to `{:ok, data}` or `{:error, reason}`:

    * `:commercial_register` — `{:ok, %{hit: hit | nil, extract: map | nil,
      extract_error: term | nil}}`
    * `:isir`, `:court_cases`, `:executors` — `{:ok, [record]}`, or
      `{:partial, [record], reason}` when the source says its list is cut off

  A missing key is treated as `{:error, :not_collected}`. Pure: no I/O.
  """
  @spec build_report(Types.subject_ref(), map()) :: Types.report()
  def build_report(subject_ref, raw_sources) when is_map(raw_sources) do
    sources =
      Map.new([:commercial_register | @legal_sources], fn source ->
        {source, source_result(source, Map.get(raw_sources, source, {:error, :not_collected}))}
      end)

    legal = %{
      insolvencies: sources.isir.records,
      cases: sources.court_cases.records,
      enforcement: sources.executors.records
    }

    all_sources = [:commercial_register | @legal_sources]
    unavailable = for source <- all_sources, sources[source].status == :unavailable, do: source
    partial = for source <- all_sources, sources[source].status == :partial, do: source
    subject = company(subject_ref, sources.commercial_register)

    %{
      subject: subject,
      legal: legal,
      risk: calculate_risk(legal, unavailable, partial),
      red_flags:
        identify_red_flags(legal, unavailable) ++
          register_red_flags(subject_ref, sources.commercial_register),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      sources: sources
    }
  end

  # ---------------------------------------------------------------------------
  # Source execution
  # ---------------------------------------------------------------------------

  defp run_sources(jobs) do
    tasks =
      Enum.map(jobs, fn {source, fun} ->
        {source, Task.Supervisor.async_nolink(@task_supervisor, fun)}
      end)

    tasks
    |> Enum.map(fn {_source, task} -> task end)
    |> Task.yield_many(@collection_timeout)
    |> Enum.zip_with(tasks, fn {task, outcome}, {source, _task} ->
      {source, task_result(source, task, outcome)}
    end)
    |> Map.new()
  end

  defp task_result(_source, _task, {:ok, result}), do: result

  defp task_result(source, _task, {:exit, reason}) do
    Logger.error("#{source_label(source)} collection crashed: #{Exception.format_exit(reason)}")
    {:error, {:source_crashed, crash_summary(reason)}}
  end

  defp task_result(source, task, nil) do
    Task.shutdown(task, :brutal_kill)
    Logger.error("#{source_label(source)} collection timed out")
    {:error, :timeout}
  end

  defp crash_summary({%{__exception__: true} = exception, _stacktrace}) do
    "#{inspect(exception.__struct__)}: #{Exception.message(exception)}"
  end

  defp crash_summary(reason), do: inspect(reason)

  # The resolver already found the subject: read its extract directly instead
  # of searching the register a second time.
  defp fetch_commercial_register(%{subjekt_id: subjekt_id, struck_off: false} = subject_ref)
       when is_binary(subjekt_id) do
    Logger.info("Fetching Commercial Register extract for subjektId: #{subjekt_id}")

    {:ok,
     with_extract(%{
       subjekt_id: subjekt_id,
       company_name: subject_ref.name,
       ico: subject_ref.ico,
       struck_off: false,
       subject_state: nil,
       has_current_extract: true
     })}
  end

  # Search hit, then the current extract of that subject (sequential, the
  # client paces its own requests).
  defp fetch_commercial_register(%{ico: ico}) do
    Logger.info("Fetching Commercial Register data for IČO: #{ico}")
    wanted = ico |> String.replace(~r/\D/, "") |> String.pad_leading(8, "0")

    case CommercialRegister.search_by_ico(ico) do
      {:ok, []} ->
        Logger.warning("Commercial Register lists no subject for #{ico}")
        {:ok, %{hit: nil, extract: nil, extract_error: nil}}

      {:ok, hits} ->
        # A hit for another IČO means the page is not the answer to our question.
        case Enum.filter(hits, &(&1.ico == wanted)) do
          [] -> {:error, {:ico_mismatch, Enum.map(hits, & &1.ico)}}
          matching -> {:ok, with_extract(Enum.find(matching, hd(matching), &(not &1.struck_off)))}
        end

      {:error, reason} = error ->
        Logger.error("Commercial Register fetch failed: #{inspect(reason)}")
        error
    end
  end

  # A struck-off subject has no current extract; that is a fact, not a failure.
  defp with_extract(%{has_current_extract: false} = hit) do
    %{hit: hit, extract: nil, extract_error: nil}
  end

  defp with_extract(hit) do
    case CommercialRegister.get_company_details(hit.subjekt_id) do
      {:ok, %{ico: extract_ico}} when is_binary(extract_ico) and extract_ico != hit.ico ->
        %{hit: hit, extract: nil, extract_error: {:ico_mismatch, extract_ico}}

      {:ok, extract} ->
        %{hit: hit, extract: extract, extract_error: nil}

      {:error, reason} ->
        %{hit: hit, extract: nil, extract_error: reason}
    end
  end

  # By IČO only. A name search matches substrings of other debtors' names, so
  # it can neither confirm nor clear this subject.
  defp fetch_insolvencies(ico) do
    Logger.info("Fetching insolvency data for IČO: #{ico}")

    case ico |> String.pad_leading(8, "0") |> JusticeClient.search_insolvency_page() do
      # ISIR stated more debtors than it returned: what we hold is a part.
      {:ok, %{truncated: true, entries: entries, stated_count: stated}} ->
        {:partial, entries,
         "ISIR states #{stated} debtors and returned only the first #{length(entries)}"}

      {:ok, %{entries: entries}} ->
        {:ok, entries}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_court_cases(name) do
    Logger.info("Fetching court cases for: #{name}")
    CourtCases.search_civil(name)
  end

  defp fetch_enforcement(name) do
    Logger.info("Fetching enforcement proceedings for: #{name}")
    Executors.search_debtor(name)
  end

  # ---------------------------------------------------------------------------
  # Normalisation
  # ---------------------------------------------------------------------------

  defp source_result(:commercial_register, {:ok, %{hit: hit} = data}) do
    extract_error = Map.get(data, :extract_error)

    %{
      status: if(extract_error, do: :partial, else: :ok),
      records: List.wrap(hit),
      extract: Map.get(data, :extract),
      error: extract_error && "current extract unreadable: #{inspect(extract_error)}"
    }
  end

  defp source_result(source, {:ok, []}) when source in @unverified_when_empty do
    Logger.warning("#{source_label(source)}: empty answer is not a verified result")

    unavailable(
      source,
      "no verified result: this client cannot tell an empty result from an unread page"
    )
  end

  defp source_result(source, {:ok, records}) when source in @legal_sources and is_list(records) do
    Logger.info("#{source_label(source)}: #{length(records)} record(s)")
    %{status: :ok, records: records, error: nil}
  end

  # A legal source that answered with a list it says is incomplete.
  defp source_result(source, {:partial, records, reason})
       when source in @legal_sources and is_list(records) do
    Logger.warning("#{source_label(source)} partly read: #{reason}")
    %{status: :partial, records: records, error: reason}
  end

  defp source_result(source, {:error, reason}) do
    Logger.error("#{source_label(source)} unavailable: #{inspect(reason)}")
    unavailable(source, reason)
  end

  defp source_result(source, other) do
    Logger.error("#{source_label(source)} returned an unexpected shape")
    unavailable(source, {:unexpected_result, other})
  end

  defp unavailable(:commercial_register, reason) do
    %{status: :unavailable, records: [], extract: nil, error: error_text(reason)}
  end

  defp unavailable(_source, reason) do
    %{status: :unavailable, records: [], error: error_text(reason)}
  end

  defp error_text(reason) when is_binary(reason), do: reason
  defp error_text(reason), do: inspect(reason, limit: 20, printable_limit: 300)

  # Only what the register returned; an absent field stays nil.
  defp company(subject_ref, %{records: records} = source) do
    hit = List.first(records) || %{}
    extract = Map.get(source, :extract) || %{}
    field = fn key -> Map.get(extract, key) || Map.get(hit, key) end

    %{
      name: subject_ref.name,
      ico: subject_ref.ico,
      legal_form: Map.get(extract, :legal_form),
      address: field.(:registered_office),
      # The public register carries no NACE classification.
      nace: [],
      registration: %{
        registry: "OR",
        court: field.(:registration_court),
        file_number: field.(:file_number),
        since: field.(:registration_date),
        subjekt_id: Map.get(hit, :subjekt_id),
        state: Map.get(hit, :subject_state)
      },
      officers: officers(extract),
      owners: owners(extract),
      history: []
    }
  end

  defp officers(extract) do
    [Map.get(extract, :statutory_body), Map.get(extract, :supervisory_board)]
    |> Enum.reject(&is_nil/1)
    |> Enum.flat_map(fn body ->
      Enum.map(body.members, fn member ->
        %{name: member.name || member.text, role: member.role || body.name, since: member.since}
      end)
    end)
  end

  defp owners(extract) do
    extract
    |> Map.get(:shareholders, [])
    |> Enum.map(fn holder ->
      %{
        name: holder.name || holder.text,
        ico: holder.ico,
        share: holder.share_percent && Decimal.to_float(holder.share_percent)
      }
    end)
  end

  # Legal findings of the sources that answered. Nothing else is scored.
  defp calculate_risk(legal, unavailable, partial) do
    legal_read = @legal_sources -- unavailable

    legal_score =
      if legal_read != [] do
        min(
          100,
          length(legal.insolvencies) * 30 +
            length(legal.cases) * 5 +
            length(legal.enforcement) * 10
        )
      end

    %{
      legal: legal_score,
      legal_sources_read: legal_read,
      risk_level: risk_level(legal_score, unavailable ++ partial),
      unavailable_sources: unavailable,
      partial_sources: partial
    }
  end

  defp risk_level(score, _gaps) when is_integer(score) and score >= 50, do: :high
  defp risk_level(_score, [_ | _]), do: :incomplete
  defp risk_level(score, []) when score < 20, do: :low
  defp risk_level(_score, []), do: :medium

  defp register_red_flags(subject_ref, %{status: status, records: records}) do
    hit = List.first(records)

    [
      status == :partial &&
        "Commercial Register extract not read — legal form, officers and owners unknown",
      status == :ok && records == [] &&
        "The Commercial Register lists no subject for IČO #{subject_ref.ico}",
      (Map.get(subject_ref, :struck_off, false) or (hit && Map.get(hit, :struck_off, false))) &&
        "Subject is struck off the Commercial Register (Vymazáno)"
    ]
    |> Enum.filter(&is_binary/1)
  end

  defp identify_red_flags(legal, unavailable) do
    case_count = length(legal.cases)

    [
      legal.insolvencies != [] &&
        "Active or past insolvency proceedings (#{length(legal.insolvencies)})",
      case_count > 5 && "Significant litigation history (#{case_count} cases)",
      legal.enforcement != [] &&
        "Enforcement proceedings found (#{length(legal.enforcement)})",
      unavailable != [] &&
        "Not checked — source unavailable: #{Enum.map_join(unavailable, ", ", &source_label/1)}"
    ]
    |> Enum.filter(&is_binary/1)
  end
end
