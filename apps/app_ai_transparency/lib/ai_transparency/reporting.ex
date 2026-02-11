defmodule AppAiTransparency.Reporting do
  @moduledoc """
  Transparency report generation.

  Generates comprehensive transparency reports including data sources,
  decision audit trails, computed metrics, and provenance chains.
  Supports full and summary report formats with compliance checking.
  """

  @doc """
  Generates a full transparency report for an entity or period.

  The spec should include:
  - `:entity_id` - the entity to report on
  - `:format` - report format (`:full` or `:summary`, default `:full`)
  - `:include_metrics` - whether to include computed metrics (default `true`)
  - `:include_provenance` - whether to include provenance data (default `true`)
  - `:include_decisions` - whether to include decision audit data (default `true`)

  Returns `{:ok, report}` or `{:error, reason}`.
  """
  @spec generate(map()) :: {:ok, map()} | {:error, term()}
  def generate(spec) when is_map(spec) do
    entity_id = Map.get(spec, :entity_id)

    if is_nil(entity_id) do
      {:error, :missing_entity_id}
    else
      format = Map.get(spec, :format, :full)
      include_metrics = Map.get(spec, :include_metrics, true)
      include_provenance = Map.get(spec, :include_provenance, true)
      include_decisions = Map.get(spec, :include_decisions, true)

      report = %{
        entity_id: entity_id,
        format: format,
        generated_at: DateTime.utc_now()
      }

      report = if include_provenance, do: add_provenance(report, entity_id), else: report
      report = if include_decisions, do: add_decisions(report, entity_id), else: report
      report = if include_metrics, do: add_metrics(report, entity_id), else: report
      report = add_data_sources(report, entity_id)

      {:ok, report}
    end
  end

  def generate(_), do: {:error, :invalid_spec}

  @doc """
  Generates a summary report with key highlights.

  Returns a condensed report with overall scores and counts rather
  than full detail.
  """
  @spec summary(map()) :: {:ok, map()} | {:error, term()}
  def summary(spec) when is_map(spec) do
    entity_id = Map.get(spec, :entity_id)

    if is_nil(entity_id) do
      {:error, :missing_entity_id}
    else
      provenance_status =
        case AppAiTransparency.DataProvenance.get(entity_id) do
          {:ok, _} -> :tracked
          {:error, :not_found} -> :not_tracked
        end

      {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)
      {:ok, metrics_result} = AppAiTransparency.Metrics.compute(%{entity_id: entity_id})

      {:ok,
       %{
         entity_id: entity_id,
         format: :summary,
         provenance_status: provenance_status,
         decision_count: length(decisions),
         overall_transparency_score: metrics_result.overall_score,
         all_thresholds_met: metrics_result.all_thresholds_met,
         generated_at: DateTime.utc_now()
       }}
    end
  end

  def summary(_), do: {:error, :invalid_spec}

  @doc """
  Checks transparency compliance for an entity.

  Evaluates whether the entity meets minimum transparency requirements
  including provenance tracking, decision audit coverage, and metric
  thresholds.

  Returns `{:ok, compliance_result}` with `:compliant` boolean and details.
  """
  @spec compliance_check(map()) :: {:ok, map()} | {:error, term()}
  def compliance_check(spec) when is_map(spec) do
    entity_id = Map.get(spec, :entity_id)

    if is_nil(entity_id) do
      {:error, :missing_entity_id}
    else
      has_provenance =
        case AppAiTransparency.DataProvenance.get(entity_id) do
          {:ok, _} -> true
          {:error, :not_found} -> false
        end

      {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)
      has_audit = not Enum.empty?(decisions)

      {:ok, metrics_result} = AppAiTransparency.Metrics.compute(%{entity_id: entity_id})
      meets_thresholds = metrics_result.all_thresholds_met

      checks = %{
        provenance_tracked: has_provenance,
        decisions_audited: has_audit,
        metrics_thresholds_met: meets_thresholds
      }

      compliant = has_provenance and has_audit and meets_thresholds

      {:ok,
       %{
         entity_id: entity_id,
         compliant: compliant,
         checks: checks,
         overall_score: metrics_result.overall_score,
         checked_at: DateTime.utc_now()
       }}
    end
  end

  def compliance_check(_), do: {:error, :invalid_spec}

  # Private helpers

  @spec add_provenance(map(), String.t()) :: map()
  defp add_provenance(report, entity_id) do
    provenance =
      case AppAiTransparency.DataProvenance.get(entity_id) do
        {:ok, record} -> record
        {:error, :not_found} -> nil
      end

    Map.put(report, :provenance, provenance)
  end

  @spec add_decisions(map(), String.t()) :: map()
  defp add_decisions(report, entity_id) do
    {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)
    Map.put(report, :decision_audit, decisions)
  end

  @spec add_metrics(map(), String.t()) :: map()
  defp add_metrics(report, entity_id) do
    {:ok, metrics_result} = AppAiTransparency.Metrics.compute(%{entity_id: entity_id})
    Map.put(report, :metrics, metrics_result)
  end

  @spec add_data_sources(map(), String.t()) :: map()
  defp add_data_sources(report, entity_id) do
    sources =
      case AppAiTransparency.DataProvenance.get(entity_id) do
        {:ok, record} -> [Map.get(record, :source)]
        {:error, :not_found} -> []
      end

    Map.put(report, :data_sources, sources)
  end
end
