defmodule PrismaticTrinityNexus.AIPipeline.AnalysisStatus do
  @moduledoc """
  Status tracking for individual AI analyses.
  """

  @type status :: :queued | :processing | :completed | :failed

  @type t :: %__MODULE__{
    id: String.t(),
    investigation_id: String.t(),
    model: atom(),
    analysis_type: String.t(),
    status: status(),
    confidence: float() | nil,
    processing_time_ms: non_neg_integer() | nil,
    tokens_used: non_neg_integer() | nil,
    insights_count: non_neg_integer(),
    cost_usd: float() | nil,
    created_at: DateTime.t(),
    processing_started_at: DateTime.t() | nil,
    completed_at: DateTime.t() | nil,
    error_message: String.t() | nil
  }

  defstruct [
    :id,
    :investigation_id,
    :model,
    :analysis_type,
    :status,
    :confidence,
    :processing_time_ms,
    :tokens_used,
    :insights_count,
    :cost_usd,
    :created_at,
    :processing_started_at,
    :completed_at,
    :error_message
  ]
end
