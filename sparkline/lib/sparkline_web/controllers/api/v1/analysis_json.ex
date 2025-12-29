defmodule SparklineWeb.Api.V1.AnalysisJSON do
  @moduledoc """
  JSON view for Analysis API responses.
  """

  alias Sparkline.Analysis.Analysis

  @doc """
  Renders a list of analyses.
  """
  def index(%{analyses: analyses, metadata: metadata}) do
    %{
      data: Enum.map(analyses, &data/1),
      metadata: pagination_metadata(metadata)
    }
  end

  @doc """
  Renders a single analysis.
  """
  def show(%{analysis: analysis}) do
    %{data: data(analysis)}
  end

  defp data(%Analysis{} = analysis) do
    %{
      id: analysis.id,
      external_id: analysis.external_id,
      title: analysis.title,
      description: analysis.description,
      status: analysis.status,
      mode: analysis.analysis_type,
      platform: get_in(analysis.input_metadata, ["platform"]),
      input: %{
        type: analysis.input_type,
        content: truncate_content(analysis.input_content),
        metadata: analysis.input_metadata,
        character_count: analysis.character_count,
        word_count: analysis.word_count
      },
      result: render_result(analysis),
      processing: %{
        started_at: analysis.started_at,
        completed_at: analysis.completed_at,
        failed_at: analysis.failed_at,
        processing_time_ms: analysis.processing_time_ms,
        retry_count: analysis.retry_count
      },
      error: render_error(analysis),
      metadata: analysis.metadata,
      tags: analysis.tags,
      created_at: analysis.inserted_at,
      updated_at: analysis.updated_at
    }
  end

  defp render_result(%{status: "completed"} = analysis) do
    result = analysis.result_data || %{}

    %{
      summary: analysis.result_summary,
      confidence_score: analysis.confidence_score || result["confidence_score"],
      viral_potential: result["viral_potential"],
      mode: result["mode"],
      top_signals: render_top_signals(result),
      recommendations: result["recommendations"],
      epistemic_analysis: render_epistemic(result["epistemic"]),
      epistemic_split: render_epistemic_split(result["epistemic_split"]),
      platform_optimization: result["platform_recommendations"],
      categories: analysis.result_categories,
      entities: analysis.result_entities,
      keywords: analysis.result_keywords,
      language: analysis.language
    }
  end

  defp render_result(_), do: nil

  defp render_error(%{status: "failed"} = analysis) do
    %{
      message: analysis.error_message,
      details: analysis.error_details
    }
  end

  defp render_error(_), do: nil

  defp render_top_signals(result) do
    case result["top_reasons"] || result["weak_signals"] do
      nil -> []
      signals when is_list(signals) ->
        Enum.map(signals, fn signal ->
          case signal do
            %{} = s ->
              %{
                type: s["type"] || s[:type],
                confidence: s["confidence"] || s[:confidence],
                description: s["description"] || s[:description] || s["reason"] || s[:reason]
              }

            reason when is_binary(reason) ->
              %{description: reason}

            _ ->
              nil
          end
        end)
        |> Enum.filter(& &1)

      _ -> []
    end
  end

  defp render_epistemic(nil), do: nil
  defp render_epistemic(epistemic) when is_map(epistemic) do
    %{
      confidence: epistemic["confidence"],
      uncertainty: epistemic["uncertainty"],
      signal_strength: epistemic["signals_strength"],
      evidence_count: length(epistemic["evidence"] || []),
      recommendation: epistemic["recommendation"]
    }
  end
  defp render_epistemic(_), do: nil

  defp render_epistemic_split(nil), do: nil
  defp render_epistemic_split(epistemic_split) when is_map(epistemic_split) do
    %{
      content_confidence: epistemic_split["content_confidence"] || epistemic_split[:content_confidence],
      model_confidence: epistemic_split["model_confidence"] || epistemic_split[:model_confidence],
      total_confidence: epistemic_split["total_confidence"] || epistemic_split[:total_confidence],
      epistemic_warnings: epistemic_split["epistemic_warnings"] || epistemic_split[:epistemic_warnings] || [],
      confidence_factors: %{
        content: epistemic_split["confidence_factors"]["content"] || get_in(epistemic_split, [:confidence_factors, :content]) || %{},
        model: epistemic_split["confidence_factors"]["model"] || get_in(epistemic_split, [:confidence_factors, :model]) || %{}
      },
      recommendations: epistemic_split["recommendations"] || epistemic_split[:recommendations] || []
    }
  end
  defp render_epistemic_split(_), do: nil

  defp truncate_content(nil), do: nil
  defp truncate_content(content) when byte_size(content) <= 500, do: content
  defp truncate_content(content) do
    String.slice(content, 0, 497) <> "..."
  end

  defp pagination_metadata(metadata) do
    %{
      page: metadata.page_number,
      per_page: metadata.page_size,
      total_pages: metadata.total_pages,
      total_entries: metadata.total_entries
    }
  end
end