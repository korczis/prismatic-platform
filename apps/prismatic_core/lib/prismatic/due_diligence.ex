defmodule Prismatic.DueDiligence do
  @moduledoc """
  Single public entrypoint for end-to-end Due Diligence execution.

  This module is the ONLY surface area the UI is allowed to call for DD
  runs. LiveViews collect input, hand it to `run/1`, and render the
  returned structured report. All collection, scoring, reasoning, and
  report assembly is hidden behind the pipeline.

  ## Why a dedicated DD entrypoint

  `Prismatic.DecisionPipeline.run/1` is the canonical universal pipeline
  used by every domain (DD, OSINT, threat). It returns a generic
  `%Prismatic.Decision{}`. DD needs a stable, domain-shaped report that
  the UI can render directly without domain-leakage. This module is that
  shape — a thin orchestrator over a 9-stage DD-specific pipeline that
  internally delegates risk + uncertainty to the canonical pipeline.

  ## Usage

      Prismatic.DueDiligence.run(%{subject: "Acme s.r.o."})
      # => {:ok, %{id: "...", status: :degraded, risk: %{...}, ...}}

      Prismatic.DueDiligence.run(%{
        subject: "Acme s.r.o.",
        subject_type: :company,
        context: %{jurisdiction: "CZ", language: "cs"},
        options: %{depth: :standard, sources: [:internal, :osint]}
      })

  ## Output shape

  See `t:report/0`. The shape is contract — UI and tests depend on it.

  ## Telemetry

    * `[:prismatic, :decision_pipeline, :run, :start]`
    * `[:prismatic, :decision_pipeline, :run, :stop]`
    * `[:prismatic, :decision_pipeline, :run, :exception]`
    * `[:prismatic, :decision_pipeline, :stage, :stop]` (per stage)
    * `[:prismatic, :decision_pipeline, :signal_collector, :source, :stop]` (per source)

  Measurement maps include `:duration_ms`, `:signal_count`, and
  `:confidence` where applicable. Metadata includes `:run_id`,
  `:stage`, `:status`, and `:subject_type`.
  """

  alias Prismatic.DecisionPipeline

  @typedoc """
  DD-shaped report returned to the UI. Stable contract.
  """
  @type report :: %{
          required(:id) => String.t(),
          required(:subject) => String.t(),
          required(:subject_type) => atom(),
          required(:status) => :completed | :degraded | :failed,
          required(:started_at) => DateTime.t(),
          required(:completed_at) => DateTime.t(),
          required(:duration_ms) => non_neg_integer(),
          required(:summary) => %{
            headline: String.t(),
            executive_summary: String.t(),
            key_findings: [String.t()]
          },
          required(:risk) => %{
            score: float(),
            level: :low | :medium | :high | :critical | :unknown,
            drivers: [map()]
          },
          required(:confidence) => %{
            score: float(),
            level: :low | :medium | :high,
            reasons: [String.t()]
          },
          required(:signals) => [map()],
          required(:sources) => [map()],
          required(:reasoning) => [map()],
          required(:flags) => [map()],
          required(:raw) => %{stage_outputs: map()}
        }

  @typedoc "DD-shaped error returned when validation or pipeline fails."
  @type error :: %{
          required(:code) => atom(),
          required(:message) => String.t(),
          required(:details) => map(),
          optional(:stage) => atom()
        }

  @typedoc """
  Caller input. The minimum is `%{subject: "Acme s.r.o."}`; everything
  else has documented defaults applied by the pipeline's `validate_input`
  and `ingest_context` stages.
  """
  @type input :: %{
          required(:subject) => String.t(),
          optional(:subject_type) => :company | :person | :unknown,
          optional(:context) => %{
            optional(:jurisdiction) => String.t() | nil,
            optional(:language) => String.t(),
            optional(:notes) => String.t() | nil
          },
          optional(:options) => %{
            optional(:depth) => :basic | :standard | :deep,
            optional(:sources) => [:internal | :osint | atom()],
            optional(:timeout_ms) => pos_integer()
          },
          optional(:actor) => %{
            optional(:user_id) => term(),
            optional(:session_id) => term()
          }
        }

  @doc """
  Execute a Due Diligence run.

  Accepts a map describing the subject and optional context/options.
  Returns `{:ok, report}` for completed or degraded runs, or
  `{:error, error}` when validation fails or the pipeline cannot
  produce a meaningful report.

  Even a `:degraded` run returns `{:ok, report}` — the UI inspects
  `report.status` and `report.flags` to render appropriate messaging.
  Only true failures (invalid input, unrecoverable pipeline error)
  return `{:error, _}`.

  ## Examples

      iex> {:ok, report} = Prismatic.DueDiligence.run(%{subject: "Acme s.r.o."})
      iex> report.subject
      "Acme s.r.o."
      iex> report.subject_type
      :company
      iex> report.status in [:completed, :degraded]
      true

      iex> {:error, error} = Prismatic.DueDiligence.run(%{subject: ""})
      iex> error.code
      :invalid_input

      iex> {:error, error} = Prismatic.DueDiligence.run("not a map")
      iex> error.code
      :invalid_input

  """
  @spec run(input()) :: {:ok, report()} | {:error, error()}
  def run(input) when is_map(input) do
    # Pre-validate: the DD facade requires a `:subject` key so that the
    # canonical pipeline's dispatch (`dd_shape?`) routes the call to
    # the DD pipeline rather than to the universal pipeline (which
    # accepts empty inputs as an :insufficient_input verdict).
    if Map.has_key?(input, :subject) or Map.has_key?(input, "subject") do
      DecisionPipeline.run(input)
    else
      {:error,
       %{
         code: :invalid_input,
         message: "subject is required",
         details: %{field: :subject}
       }}
    end
  end

  def run(_other) do
    {:error,
     %{
       code: :invalid_input,
       message: "Input must be a map",
       details: %{}
     }}
  end
end
