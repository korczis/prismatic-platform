defmodule PrismaticOsintCzechLegal.ProfileBuilder do
  @moduledoc """
  Build comprehensive company and person profiles from Czech legal sources.

  Aggregates data from multiple sources into unified profiles.
  """

  alias PrismaticOsintCzechLegal.RiskAssessment

  # The sources of a company profile and the `:legal_proceedings` key each one fills.
  @proceedings [isir: :insolvency, court_cases: :court_cases, executors: :executions]

  # The sources the quick risk of `build_company_profile/1` reads, with their weights.
  @quick_risk_weights [isir: 0.3, executors: 0.2, court_cases: 0.1]

  @company_sources [:commercial_register, :isir, :court_cases, :executors]

  @doc """
  Build comprehensive company profile from all sources.

  Returns unified profile with:
  - Basic company information
  - Legal proceedings (ISIR, court cases, executions)
  - Risk assessment
  - Timeline of events

  A source that was not read (listed in `:not_checked`, or its key absent or `nil`) has `nil`
  under `:legal_proceedings`, never `[]`, which reads as "none found", and is listed in
  `:sources_not_checked`; the risk assessment is then `:unassessed` (GitLab #2123).
  """
  @spec build_comprehensive_profile(map()) :: {:ok, map()}
  def build_comprehensive_profile(data) when is_map(data) do
    commercial = extract_commercial_data(data)

    # calculate/1 always returns {:ok, risk}.
    {:ok, risk} = RiskAssessment.calculate(data)

    legal_proceedings =
      Map.new(@proceedings, fn {source, key} ->
        {key, if(source in risk.not_checked, do: nil, else: List.wrap(Map.get(data, source)))}
      end)

    profile = %{
      ico: field(commercial, :ico),
      name: field(commercial, :company_name) || field(commercial, :name),
      basic_info: commercial,
      legal_proceedings: legal_proceedings,
      risk_assessment: risk,
      sources_not_checked: risk.not_checked,
      timeline: data |> Map.drop(risk.not_checked) |> build_timeline(),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, profile}
  end

  @doc """
  Build company profile from correlated results.

  Similar to comprehensive profile but for already correlated data. `:sources` holds each
  source's records; a source whose key is absent or `nil`, or that is listed in
  `:sources_not_checked`, was not read (GitLab #2123). While one of ISIR, executors or court
  cases is unread, `:risk_score` is `nil`; `:risk_score_floor` is the score of the sources
  that were read, which an unread source can only raise.
  """
  @spec build_company_profile(map()) :: {:ok, map()}
  def build_company_profile(correlated_data) when is_map(correlated_data) do
    sources = Map.get(correlated_data, :sources) || %{}
    listed = correlated_data |> Map.get(:sources_not_checked) |> List.wrap()
    unread = for source <- @company_sources, is_nil(Map.get(sources, source)), do: source
    not_checked = Enum.uniq(listed ++ unread)

    risk_floor = calculate_quick_risk(sources, not_checked)
    risk_read? = Enum.all?(@quick_risk_weights, fn {source, _} -> source not in not_checked end)

    {:ok,
     %{
       ico: Map.get(correlated_data, :ico),
       entity_type: Map.get(correlated_data, :entity_type),
       sources: sources,
       correlation_strength: Map.get(correlated_data, :correlation_strength),
       risk_score: if(risk_read?, do: risk_floor, else: nil),
       risk_score_floor: risk_floor,
       flags: extract_flags(sources, not_checked),
       sources_not_checked: not_checked
     }}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp extract_commercial_data(data) do
    case Map.get(data, :commercial_register) do
      list when is_list(list) -> List.first(list)
      single -> single
    end
  end

  # A record keeps a field at the top level or under `:data`. Reading `commercial.data` raised
  # `KeyError` for a record without `:data` (GitLab #2123).
  defp field(record, key) when is_map(record) do
    Map.get(record, key) || record |> Map.get(:data) |> data_field(key)
  end

  defp field(_record, _key), do: nil

  defp data_field(data, key) when is_map(data), do: Map.get(data, key)
  defp data_field(_data, _key), do: nil

  defp build_timeline(data) do
    events = []

    # Add commercial register events
    events = add_commercial_events(events, Map.get(data, :commercial_register))

    # Add ISIR events
    events = add_isir_events(events, Map.get(data, :isir))

    # Add court case events
    events = add_court_events(events, Map.get(data, :court_cases))

    # Add executor events
    events = add_executor_events(events, Map.get(data, :executors))

    # Sort by date descending
    events
    |> Enum.sort_by(& &1.date, {:desc, Date})
    # Limit to 50 most recent events
    |> Enum.take(50)
  end

  defp add_commercial_events(events, nil), do: events

  defp add_commercial_events(events, commercial) when is_map(commercial) do
    reg_date =
      get_in(commercial, [:registration_date]) || get_in(commercial, [:data, :registration_date])

    if reg_date do
      event = %{
        date: reg_date,
        type: :registration,
        source: :commercial_register,
        description: "Company registered"
      }

      [event | events]
    else
      events
    end
  end

  defp add_commercial_events(events, commercial) when is_list(commercial) do
    commercial
    |> Enum.reduce(events, &add_commercial_events(&2, &1))
  end

  defp add_isir_events(events, nil), do: events

  defp add_isir_events(events, isir_list) when is_list(isir_list) do
    isir_list
    |> Enum.reduce(events, fn record, acc ->
      filing_date = get_in(record, [:filing_date]) || get_in(record, [:data, :filing_date])

      if filing_date do
        event = %{
          date: filing_date,
          type: :insolvency_filing,
          source: :isir,
          description: "Insolvency proceeding filed"
        }

        [event | acc]
      else
        acc
      end
    end)
  end

  defp add_court_events(events, nil), do: events

  defp add_court_events(events, court_list) when is_list(court_list) do
    court_list
    |> Enum.reduce(events, fn record, acc ->
      filing_date = get_in(record, [:filing_date]) || get_in(record, [:data, :filing_date])

      if filing_date do
        event = %{
          date: filing_date,
          type: :court_case_filed,
          source: :court_cases,
          description: "Court case filed"
        }

        [event | acc]
      else
        acc
      end
    end)
  end

  defp add_executor_events(events, nil), do: events

  defp add_executor_events(events, executor_list) when is_list(executor_list) do
    executor_list
    |> Enum.reduce(events, fn record, acc ->
      start_date = get_in(record, [:start_date]) || get_in(record, [:data, :start_date])

      if start_date do
        event = %{
          date: start_date,
          type: :execution_started,
          source: :executors,
          description: "Execution proceeding started"
        }

        [event | acc]
      else
        acc
      end
    end)
  end

  defp calculate_quick_risk(sources, not_checked) do
    @quick_risk_weights
    |> Enum.reduce(0.0, fn {source, weight}, risk ->
      if source not in not_checked and found?(sources, source), do: risk + weight, else: risk
    end)
    |> min(1.0)
    |> Float.round(2)
  end

  # The ISIR flag comes from `RiskAssessment.insolvency_state/1`. Matching only "active",
  # "probíhá" and "aktivní" labelled a declared bankruptcy ("Prohlášený konkurs")
  # `:past_insolvency` (GitLab #2123). A record whose state is not recognised is
  # `:unclassified_insolvency`. An empty Commercial Register answer is `:not_in_register`.
  defp extract_flags(sources, not_checked) do
    read = fn source -> source not in not_checked end
    insolvency = if read.(:isir), do: insolvency_flag(Map.get(sources, :isir))

    flags = []

    flags =
      if insolvency == :active_insolvency, do: [:active_insolvency | flags], else: flags

    flags =
      if read.(:executors) && has_active?(Map.get(sources, :executors)),
        do: [:active_execution | flags],
        else: flags

    flags =
      if read.(:court_cases) && found?(sources, :court_cases),
        do: [:court_cases | flags],
        else: flags

    flags =
      if insolvency in [:unclassified_insolvency, :past_insolvency],
        do: [insolvency | flags],
        else: flags

    flags =
      if read.(:commercial_register) && !found?(sources, :commercial_register),
        do: [:not_in_register | flags],
        else: flags

    flags
  end

  # A single record is wrapped, as `RiskAssessment` does, so the flag and the score agree.
  defp insolvency_flag(nil), do: nil

  defp insolvency_flag(records) do
    states = records |> List.wrap() |> Enum.map(&RiskAssessment.insolvency_state/1)

    cond do
      :live in states -> :active_insolvency
      :unclassified in states -> :unclassified_insolvency
      :closed in states -> :past_insolvency
      true -> nil
    end
  end

  # The source answered with at least one record. `nil` (not read) is not a finding: the old
  # `sources.court_cases != []` was true for it.
  defp found?(sources, source) do
    case Map.get(sources, source) do
      nil -> false
      records -> List.wrap(records) != []
    end
  end

  # Enforcement records only; ISIR states go through `RiskAssessment.insolvency_state/1`. A
  # single record is wrapped, as `RiskAssessment` does, so the flag and the score agree.
  defp has_active?(nil), do: false

  defp has_active?(records) do
    records
    |> List.wrap()
    |> Enum.any?(&(field(&1, :status) in ["active", "probíhá", "aktivní"]))
  end
end
