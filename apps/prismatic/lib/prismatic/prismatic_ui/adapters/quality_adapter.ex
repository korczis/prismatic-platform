# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.QualityAdapter do
  @moduledoc """
  Adapter exposing Prismatic quality-gate state (compile, credo, tests,
  doctrine pillars).

  Tries `Prismatic.QualityGates`, `Prismatic.HealthScore`. Falls back to
  a static demo snapshot when no source module is reachable.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @candidate_modules [Prismatic.QualityGates, Prismatic.HealthScore, Prismatic.Quality]

  @impl true
  def id, do: :quality_gates

  @impl true
  def label, do: "Quality gates"

  @impl true
  def family, do: :quality

  @impl true
  def capabilities, do: [:refresh, :inspect, :drilldown]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    case discover_quality() do
      {:real, module, score} -> {:ok, real_contract(module, score)}
      :unavailable -> {:ok, demo_contract()}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_quality do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      cond do
        Code.ensure_loaded?(module) and function_exported?(module, :score, 0) ->
          safe_score(module, :score)

        Code.ensure_loaded?(module) and function_exported?(module, :compute, 0) ->
          safe_score(module, :compute)

        true ->
          nil
      end
    end)
  end

  defp safe_score(module, fun) do
    try do
      result = apply(module, fun, [])

      case result do
        n when is_number(n) -> {:real, module, n}
        %{score: n} when is_number(n) -> {:real, module, n}
        _ -> nil
      end
    rescue
      _e in [
        UndefinedFunctionError,
        ArgumentError,
        KeyError,
        MatchError,
        FunctionClauseError,
        RuntimeError,
        ErlangError
      ] ->
        nil
    end
  end

  defp real_contract(module, score) do
    provenance =
      Provenance.real(:quality, "#{inspect(module)} health score",
        source_module: module,
        confidence: 0.9
      )

    metric =
      MetricSnapshot.new(%{
        key: :health_score,
        label: "Platform health score",
        value: score,
        unit: "/100",
        tone: tone_for_score(score),
        confidence: 0.9,
        formatter: :number,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :quality_gates,
      key: "quality.gates",
      title: "Quality · Doctrine gates",
      subtitle: "22-pillar enforcement health",
      type: :metric_panel,
      family: :quality,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.9,
      payload: %{metrics: [metric]},
      demo?: false
    })
  end

  defp demo_contract do
    provenance =
      Provenance.demo("no Prismatic.HealthScore-style module reachable",
        source_module: __MODULE__,
        warnings: [
          "Tried #{inspect(@candidate_modules)} — wire one to enable real quality gates."
        ]
      )

    metric =
      MetricSnapshot.new(%{
        key: :health_score,
        label: "Platform health score",
        value: 0,
        unit: "/100",
        tone: :warn,
        confidence: 0.0,
        formatter: :number,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :quality_gates,
      key: "quality.gates",
      title: "Quality · Doctrine gates",
      subtitle: "Demo fallback — quality adapter not wired",
      type: :metric_panel,
      family: :quality,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric]},
      demo?: true
    })
  end

  defp tone_for_score(score) when score >= 95, do: :good
  defp tone_for_score(score) when score >= 80, do: :info
  defp tone_for_score(score) when score >= 60, do: :warn
  defp tone_for_score(_), do: :bad
end
