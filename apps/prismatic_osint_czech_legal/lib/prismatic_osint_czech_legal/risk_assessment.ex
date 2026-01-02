defmodule PrismaticOsintCzechLegal.RiskAssessment do
  @moduledoc """
  Legal risk assessment for Czech companies and persons.

  Calculates risk scores based on:
  - Insolvency proceedings (ISIR)
  - Court cases (InfoSoud)
  - Execution proceedings (Executors)
  - Company status (Commercial Register)
  """

  @doc """
  Calculate comprehensive risk score for company profile.

  Risk score ranges from 0.0 (no risk) to 1.0 (maximum risk).
  """
  @spec calculate(term()) :: term()
  @doc """
  Executes calculate.

    iex> PrismaticOsintCzechLegal.RiskAssessment.calculate(arg_1)
    result

    iex> PrismaticOsintCzechLegal.RiskAssessment.calculate(arg_2)
    result

    iex> PrismaticOsintCzechLegal.RiskAssessment.calculate(arg_3)
    result
  """
  def calculate(profile) when is_map(profile) do
    risk_factors = [
      assess_insolvency_risk(profile),
      assess_court_risk(profile),
      assess_execution_risk(profile),
      assess_status_risk(profile)
    ]

    total_score =
      risk_factors
      |> Enum.map(&elem(&1, 1))
      |> Enum.sum()
      |> min(1.0)
      |> Float.round(2)

    {:ok,
     %{
       score: total_score,
       level: risk_level(total_score),
       factors: risk_factors
     }}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp assess_insolvency_risk(profile) do
    isir_data = get_in(profile, [:isir]) || []

    cond do
      has_active_insolvency?(isir_data) ->
        {:active_insolvency, 0.4}

      has_past_insolvency?(isir_data) ->
        {:past_insolvency, 0.2}

      true ->
        {:no_insolvency, 0.0}
    end
  end

  defp assess_court_risk(profile) do
    court_data = get_in(profile, [:court_cases]) || []
    case_count = length(court_data)

    case_score =
      cond do
        case_count >= 5 -> 0.2
        case_count >= 3 -> 0.15
        case_count >= 1 -> 0.1
        true -> 0.0
      end

    {:court_cases, case_score}
  end

  defp assess_execution_risk(profile) do
    executor_data = get_in(profile, [:executors]) || []

    cond do
      has_active_executions?(executor_data) ->
        {:active_executions, 0.3}

      has_past_executions?(executor_data) ->
        {:past_executions, 0.1}

      true ->
        {:no_executions, 0.0}
    end
  end

  defp assess_status_risk(profile) do
    commercial_data = get_in(profile, [:commercial_register])
    status = get_in(commercial_data, [:status]) || get_in(commercial_data, [:data, :status])

    if status == "inactive" do
      {:inactive_status, 0.2}
    else
      {:active_status, 0.0}
    end
  end

  defp has_active_insolvency?(isir_data) when is_list(isir_data) do
    Enum.any?(isir_data, fn record ->
      status = get_in(record, [:status]) || get_in(record, [:data, :status])
      status in ["active", "probíhá", "aktivní"]
    end)
  end

  defp has_active_insolvency?(_), do: false

  defp has_past_insolvency?(isir_data) when is_list(isir_data) do
    Enum.any?(isir_data, fn record ->
      status = get_in(record, [:status]) || get_in(record, [:data, :status])
      status in ["concluded", "ukončen", "ukončeno"]
    end)
  end

  defp has_past_insolvency?(_), do: false

  defp has_active_executions?(executor_data) when is_list(executor_data) do
    Enum.any?(executor_data, fn record ->
      status = get_in(record, [:status]) || get_in(record, [:data, :status])
      status in ["active", "probíhá", "aktivní"]
    end)
  end

  defp has_active_executions?(_), do: false

  defp has_past_executions?(executor_data) when is_list(executor_data) do
    executor_data != [] && !has_active_executions?(executor_data)
  end

  defp has_past_executions?(_), do: false

  defp risk_level(score) when score >= 0.7, do: :critical
  defp risk_level(score) when score >= 0.5, do: :high
  defp risk_level(score) when score >= 0.3, do: :medium
  defp risk_level(score) when score >= 0.1, do: :low
  defp risk_level(_score), do: :minimal
end
