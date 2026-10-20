defmodule PrismaticOsintCzechLegal.RiskAssessment do
  @moduledoc """
  Legal risk assessment for Czech companies and persons.

  Calculates risk scores based on:
  - Insolvency proceedings (ISIR)
  - Court cases (InfoSoud)
  - Execution proceedings (Executors)
  - Company status (Commercial Register)

  ## Callers and the `nil` score

  `:score` is `nil` and `:level` is `:unassessed` while a source is unread (GitLab #2123). A
  caller must check for `nil` before comparing a score: in Elixir `nil >= 0.5` is true. When
  this changed, the callers of `calculate/1` were this app's `ProfileBuilder` and `Domain`,
  its bench (which passes all four sources, so its scores stay numeric) and the umbrella
  integration test `test/integration/osint_e2e_integration_test.exs`; `git grep
  PrismaticOsintCzechLegal -- apps` found no lib caller in another app.
  """

  # The sources a risk assessment reads, in the order their factors are listed.
  @sources [:isir, :court_cases, :executors, :commercial_register]

  # Words of an ISIR proceeding state ("Stav řízení"), lowercased. The ISIR adapter maps some
  # states to "active", "concluded", "pending" and "rejected" and passes every other state
  # through as ISIR wrote it, e.g. "Prohlášený konkurs" or "Před rozhodnutím o úpadku".
  @closed_insolvency ~w(concluded ukončen skončen rejected zamítnut odmítnut vyřízen pravomocn)
  @live_insolvency ~w(active aktivní probíhá pending čeká konkurs úpad oddlužení reorganiz moratori)

  # Factors that say the data was read but could not be classified: the result needs review.
  @review_factors [:unclassified_insolvency, :unknown_status, :not_in_register]

  @doc """
  Calculate comprehensive risk score for company profile.

  Risk score ranges from 0.0 (no risk) to 1.0 (maximum risk).

  The input holds the source data under `:isir`, `:court_cases`, `:executors` and
  `:commercial_register`. A source that was not read contributes no factor (an unread source
  scores neither clean nor risky) and is listed in the result's `:not_checked`. A source is
  unread when it is listed in the input's `:not_checked` (GitLab #2105), or when its key is
  absent or `nil` (GitLab #2123): an absent key used to score as "no proceedings", so a
  profile without the data read as low risk.

  While any source is unread, the total is unknown: `:score` is `nil`, `:level` is
  `:unassessed` and `review_required` is `true`. `:score_floor` and `:level_floor` are what
  the sources that were read reach on their own; an unread source can only add to them.

  Data that was read but cannot be classified is never scored as clean, and sets
  `review_required`:
  - an ISIR record whose state `insolvency_state/1` does not recognise gives
    `{:unclassified_insolvency, 0.4}`, the weight of an active proceeding, never
    `{:no_insolvency, 0.0}`;
  - an empty Commercial Register answer (no company with the IČO) gives
    `{:not_in_register, 0.0}`, and a register status other than "active"/"aktivní" or
    "inactive"/"neaktivní" (any case) gives `{:unknown_status, 0.0}`; neither reads as an
    active company.

  ## Examples

      iex> {:ok, risk} =
      ...>   PrismaticOsintCzechLegal.RiskAssessment.calculate(%{
      ...>     isir: [],
      ...>     commercial_register: %{status: "active"},
      ...>     not_checked: [:court_cases, :executors]
      ...>   })
      iex> {risk.score, risk.level, risk.score_floor, risk.level_floor}
      {nil, :unassessed, 0.0, :minimal}
      iex> {risk.factors, risk.not_checked, risk.review_required}
      {[{:no_insolvency, 0.0}, {:active_status, 0.0}], [:court_cases, :executors], true}

      iex> {:ok, risk} = PrismaticOsintCzechLegal.RiskAssessment.calculate(%{isir: []})
      iex> {risk.score, risk.level, risk.not_checked}
      {nil, :unassessed, [:court_cases, :executors, :commercial_register]}
  """
  @spec calculate(map()) :: {:ok, map()}
  def calculate(profile) when is_map(profile) do
    not_checked = not_checked(profile)

    risk_factors =
      for source <- @sources, source not in not_checked do
        assess(source, Map.fetch!(profile, source))
      end

    # The sum starts from 0.0: with no source read, Enum.sum/1 gives the integer 0, which
    # Float.round/2 does not accept.
    floor =
      risk_factors
      |> Enum.reduce(0.0, fn {_factor, weight}, sum -> sum + weight end)
      |> min(1.0)
      |> Float.round(2)

    assessed? = not_checked == []
    unclassified? = Enum.any?(risk_factors, fn {factor, _weight} -> factor in @review_factors end)

    {:ok,
     %{
       score: if(assessed?, do: floor, else: nil),
       level: if(assessed?, do: risk_level(floor), else: :unassessed),
       score_floor: floor,
       level_floor: risk_level(floor),
       factors: risk_factors,
       not_checked: not_checked,
       review_required: not assessed? or unclassified?
     }}
  end

  @doc """
  Classify the proceeding state of one ISIR record: `:live`, `:closed` or `:unclassified`.

  The state is the record's `:status`, at the top level or under `:data`. A record without a
  state, with a state that names neither a closed nor a live proceeding, or with one that
  names both, is `:unclassified`: ISIR listed a proceeding, so it is never read as "no
  insolvency", and an ambiguous state is never read as the lower-risk `:closed`.

  ## Examples

      iex> PrismaticOsintCzechLegal.RiskAssessment.insolvency_state(
      ...>   %{data: %{status: "Prohlášený konkurs"}}
      ...> )
      :live
      iex> PrismaticOsintCzechLegal.RiskAssessment.insolvency_state(%{status: "concluded"})
      :closed
      iex> PrismaticOsintCzechLegal.RiskAssessment.insolvency_state(%{status: "Obživlá věc"})
      :unclassified
  """
  @spec insolvency_state(map()) :: :live | :closed | :unclassified
  def insolvency_state(record) when is_map(record) do
    case status(record) do
      status when is_binary(status) -> classify_insolvency(String.downcase(status))
      _none -> :unclassified
    end
  end

  def insolvency_state(_record), do: :unclassified

  # ===== PRIVATE FUNCTIONS =====

  defp not_checked(profile) do
    listed = profile |> Map.get(:not_checked) |> List.wrap()
    unread = for source <- @sources, is_nil(Map.get(profile, source)), do: source

    Enum.uniq(listed ++ unread)
  end

  # Only an ISIR answer without records is "no insolvency". A record whose state is not
  # recognised used to fall through to `{:no_insolvency, 0.0}`, so a declared bankruptcy
  # ("Prohlášený konkurs") scored as clean (GitLab #2123).
  defp assess(:isir, isir_data) do
    states = isir_data |> List.wrap() |> Enum.map(&insolvency_state/1)

    cond do
      :live in states -> {:active_insolvency, 0.4}
      :unclassified in states -> {:unclassified_insolvency, 0.4}
      :closed in states -> {:past_insolvency, 0.2}
      true -> {:no_insolvency, 0.0}
    end
  end

  defp assess(:court_cases, court_data) do
    case_score =
      case court_data |> List.wrap() |> length() do
        count when count >= 5 -> 0.2
        count when count >= 3 -> 0.15
        count when count >= 1 -> 0.1
        _none -> 0.0
      end

    {:court_cases, case_score}
  end

  defp assess(:executors, executor_data) do
    records = List.wrap(executor_data)

    cond do
      Enum.any?(records, &(status(&1) in ["active", "probíhá", "aktivní"])) ->
        {:active_executions, 0.3}

      records != [] ->
        {:past_executions, 0.1}

      true ->
        {:no_executions, 0.0}
    end
  end

  # The Commercial Register answers a list of records (`search_by_ico/1`); the status is the
  # first record's. Reading `:status` on the list itself always gave nil, so an inactive
  # company was never scored. An empty answer, or a status that is neither "active" nor
  # "inactive", used to read as an active company (GitLab #2123).
  defp assess(:commercial_register, commercial_data) do
    case commercial_data |> List.wrap() |> List.first() do
      nil ->
        {:not_in_register, 0.0}

      record ->
        case record |> status() |> register_status() do
          :active -> {:active_status, 0.0}
          :inactive -> {:inactive_status, 0.2}
          :unknown -> {:unknown_status, 0.0}
        end
    end
  end

  # A token matches the start of a word, so "neukončeno" does not read as "ukončeno". A state
  # that names both a closed and a live proceeding ("Pravomocně povolené oddlužení") is
  # ambiguous: it is `:unclassified`, never the lower-risk `:closed`.
  defp classify_insolvency(status) do
    words = String.split(status, ~r/[^\p{L}]+/u, trim: true)
    closed? = names_any?(words, @closed_insolvency)
    live? = names_any?(words, @live_insolvency)

    cond do
      closed? and live? -> :unclassified
      closed? -> :closed
      live? -> :live
      true -> :unclassified
    end
  end

  defp names_any?(words, tokens) do
    Enum.any?(words, fn word -> String.starts_with?(word, tokens) end)
  end

  defp register_status(status) when is_binary(status) do
    case status |> String.trim() |> String.downcase() do
      active when active in ["active", "aktivní"] -> :active
      inactive when inactive in ["inactive", "neaktivní"] -> :inactive
      _other -> :unknown
    end
  end

  defp register_status(_status), do: :unknown

  # A record keeps its status at the top level or under `:data`.
  defp status(record) when is_map(record) do
    Map.get(record, :status) || record |> Map.get(:data) |> data_status()
  end

  defp status(_record), do: nil

  defp data_status(data) when is_map(data), do: Map.get(data, :status)
  defp data_status(_data), do: nil

  defp risk_level(score) when score >= 0.7, do: :critical
  defp risk_level(score) when score >= 0.5, do: :high
  defp risk_level(score) when score >= 0.3, do: :medium
  defp risk_level(score) when score >= 0.1, do: :low
  defp risk_level(_score), do: :minimal
end
