defmodule PrismaticOsintCzechLegal.ProfileBuilder do
  @moduledoc """
  Build comprehensive company and person profiles from Czech legal sources.

  Aggregates data from multiple sources into unified profiles.
  """

  alias PrismaticOsintCzechLegal.RiskAssessment

  @doc """
  Build comprehensive company profile from all sources.

  Returns unified profile with:
  - Basic company information
  - Legal proceedings (ISIR, court cases, executions)
  - Risk assessment
  - Timeline of events
  """
  @spec build_comprehensive_profile(list() | map()) :: map() | struct()
  @doc """
  Builds comprehensive profile given data.

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_comprehensive_profile(arg_1)
    %{...}

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_comprehensive_profile(arg_2)
    %{...}

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_comprehensive_profile(arg_3)
    %{...}
  """
  def build_comprehensive_profile(data) when is_map(data) do
    commercial = extract_commercial_data(data)
    isir = extract_list(data, :isir)
    court_cases = extract_list(data, :court_cases)
    executors = extract_list(data, :executors)

    {:ok, risk} = RiskAssessment.calculate(data)

    profile = %{
      ico: extract_ico(commercial),
      name: extract_name(commercial),
      basic_info: commercial,
      legal_proceedings: %{
        insolvency: isir,
        court_cases: court_cases,
        executions: executors
      },
      risk_assessment: risk,
      timeline: build_timeline(data),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, profile}
  end

  @doc """
  Build company profile from correlated results.

  Similar to comprehensive profile but for already correlated data.
  """
  @spec build_company_profile(list() | map()) :: map() | struct()
  @doc """
  Builds company profile given correlated data.

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_company_profile(arg_1)
    %{...}

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_company_profile(arg_2)
    %{...}

    iex> PrismaticOsintCzechLegal.ProfileBuilder.build_company_profile(arg_3)
    %{...}
  """
  def build_company_profile(correlated_data) when is_map(correlated_data) do
    {:ok,
     %{
       ico: correlated_data.ico,
       entity_type: correlated_data.entity_type,
       sources: correlated_data.sources,
       correlation_strength: correlated_data.correlation_strength,
       risk_score: calculate_quick_risk(correlated_data),
       flags: extract_flags(correlated_data)
     }}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp extract_commercial_data(data) do
    case Map.get(data, :commercial_register) do
      list when is_list(list) -> List.first(list)
      single -> single
    end
  end

  defp extract_list(data, key) do
    case Map.get(data, key) do
      list when is_list(list) -> list
      single when not is_nil(single) -> [single]
      nil -> []
    end
  end

  defp extract_ico(commercial) when is_map(commercial) do
    Map.get(commercial, :ico) || Map.get(commercial.data || %{}, :ico)
  end

  defp extract_ico(_), do: nil

  defp extract_name(commercial) when is_map(commercial) do
    Map.get(commercial, :company_name) || Map.get(commercial.data || %{}, :company_name) ||
      Map.get(commercial, :name)
  end

  defp extract_name(_), do: nil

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

  defp calculate_quick_risk(correlated_data) do
    sources = correlated_data.sources || %{}

    # Quick risk calculation based on presence of proceedings
    risk = 0.0

    risk = if Map.has_key?(sources, :isir) && sources.isir != [], do: risk + 0.3, else: risk

    risk =
      if Map.has_key?(sources, :executors) && sources.executors != [],
        do: risk + 0.2,
        else: risk

    risk =
      if Map.has_key?(sources, :court_cases) && sources.court_cases != [],
        do: risk + 0.1,
        else: risk

    min(risk, 1.0) |> Float.round(2)
  end

  defp extract_flags(correlated_data) do
    sources = correlated_data.sources || %{}
    flags = []

    flags =
      if Map.has_key?(sources, :isir) && has_active?(sources.isir),
        do: [:active_insolvency | flags],
        else: flags

    flags =
      if Map.has_key?(sources, :executors) && has_active?(sources.executors),
        do: [:active_execution | flags],
        else: flags

    flags =
      if Map.has_key?(sources, :court_cases) && sources.court_cases != [],
        do: [:court_cases | flags],
        else: flags

    flags =
      if Map.has_key?(sources, :isir) && !has_active?(sources.isir) && sources.isir != [],
        do: [:past_insolvency | flags],
        else: flags

    flags
  end

  defp has_active?(records) when is_list(records) do
    Enum.any?(records, fn record ->
      status = get_in(record, [:status]) || get_in(record, [:data, :status])
      status in ["active", "probíhá", "aktivní"]
    end)
  end

  defp has_active?(_), do: false
end
