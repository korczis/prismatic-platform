defmodule PrismaticDd.CfoDemo do
  @moduledoc """
  Context for the CFO-grade Cyber Risk demo flow.

  Wraps the existing DD machinery (`PrismaticDd.QuickInvestigate` →
  `PrismaticDd.Decision.RuntimePipeline`) into a single assessment record
  that the demo LiveView can render and export.

  ## Flow

  1. `create_assessment/1` persists a row with `status = "running"` and
     dispatches an async investigation via `Task.Supervisor`.
  2. The async worker calls `PrismaticDd.QuickInvestigate.run/2`, then
     updates the row with the envelope snapshot and CFO-readable
     summary fields produced by `Summarizer.summarize/2`.
  3. Progress is broadcast on the PubSub topic returned by `topic/1`.

  No new Ecto schemas were introduced beyond `Schemas.CfoAssessment`;
  the underlying DD case + scorecard + evidence persistence is handled
  by the existing pipeline.
  """

  import Ecto.Query, warn: false

  alias PrismaticDd.CfoDemo.Summarizer
  alias PrismaticDd.QuickInvestigate
  alias PrismaticDd.Schemas.CfoAssessment

  require Logger

  @compile {:no_warn_undefined, [Prismatic.Repo, Prismatic.PubSub]}

  @pubsub Prismatic.PubSub

  @typedoc "Inputs accepted by `create_assessment/1`."
  @type create_attrs :: %{
          required(:company_name) => String.t(),
          optional(:domain) => String.t() | nil,
          optional(:notes) => String.t() | nil
        }

  @doc "Returns the PubSub topic used to broadcast updates for an assessment."
  @spec topic(String.t()) :: String.t()
  def topic(assessment_id) when is_binary(assessment_id), do: "cfo_demo:assessment:" <> assessment_id

  @doc """
  Persist a new assessment and spawn the async investigation.

  Returns the persisted record immediately (with `status = "running"`).
  Subscribers to `topic(id)` will receive `{:cfo_demo_updated, assessment}`
  when the run completes.
  """
  @spec create_assessment(create_attrs()) ::
          {:ok, CfoAssessment.t()} | {:error, Ecto.Changeset.t()}
  def create_assessment(attrs) do
    now = DateTime.utc_now()

    insert_attrs =
      attrs
      |> Map.take([:company_name, :domain, :notes])
      |> Map.put(:status, "running")
      |> Map.put(:started_at, now)

    %CfoAssessment{}
    |> CfoAssessment.changeset(insert_attrs)
    |> repo().insert()
    |> case do
      {:ok, assessment} ->
        dispatch_async(assessment)
        {:ok, assessment}

      {:error, _changeset} = err ->
        err
    end
  end

  @doc "Fetch an assessment by id, or return nil."
  @spec get_assessment(String.t()) :: CfoAssessment.t() | nil
  def get_assessment(id) when is_binary(id) do
    repo().get(CfoAssessment, id)
  end

  @doc "Return the most recent assessments, newest first."
  @spec list_recent(pos_integer()) :: [CfoAssessment.t()]
  def list_recent(limit \\ 20) when is_integer(limit) and limit > 0 do
    CfoAssessment
    |> order_by([a], desc: a.inserted_at)
    |> limit(^limit)
    |> repo().all()
  end

  @doc """
  Synchronously run the investigation for an existing pending/running assessment.

  Useful for tests and CLI workflows that want a deterministic finish.
  Returns the updated assessment.
  """
  @spec run_now(CfoAssessment.t(), keyword()) :: CfoAssessment.t()
  def run_now(%CfoAssessment{} = assessment, opts \\ []) do
    do_run(assessment, opts)
  end

  @doc """
  Apply a manual envelope snapshot (e.g. from a stub or fixture) and finalize
  the assessment without going through QuickInvestigate.

  Used by tests and offline demos where the live OSINT pipeline is not
  available. The summarizer still runs, so all CFO-readable fields are
  populated deterministically.
  """
  @spec apply_envelope(CfoAssessment.t(), map(), keyword()) :: CfoAssessment.t()
  def apply_envelope(%CfoAssessment{} = assessment, envelope, opts \\ []) when is_map(envelope) do
    update_with_envelope(assessment, envelope, opts)
  end

  @doc """
  Mark an assessment as failed with an explanatory error message.

  An optional partial envelope snapshot may be persisted so that the
  result page can still surface deterministic facts (e.g. domain
  enrichment stub) even when the live pipeline could not complete.
  """
  @spec mark_failed(CfoAssessment.t(), String.t(), map()) :: CfoAssessment.t()
  def mark_failed(%CfoAssessment{} = assessment, reason, partial_snapshot \\ %{})
      when is_binary(reason) and is_map(partial_snapshot) do
    attrs = %{
      status: "failed",
      error: reason,
      completed_at: DateTime.utc_now()
    }

    attrs =
      if map_size(partial_snapshot) > 0 do
        Map.put(attrs, :envelope_snapshot, jsonable(partial_snapshot))
      else
        attrs
      end

    {:ok, updated} =
      assessment
      |> CfoAssessment.changeset(attrs)
      |> repo().update()

    broadcast(updated)
    updated
  end

  @doc """
  Build a deterministic domain-evidence stub.

  The CFO demo flow does not (yet) call live `PrismaticPerimeter` because
  that subsystem requires per-tenant workspace setup and can make external
  network calls. This stub records ONLY observable facts derived from the
  user-provided string. It never fabricates scan results.

  Returns a map with stable keys:

  - `input_type` — `:domain`
  - `normalized_domain` — lowercased + trimmed
  - `tld` — extracted from the last segment, `"local"` if no dot
  - `perimeter_enrichment_available` — always `false` in V1
  - `reason` — explanation surfaced in the "what is unknown" panel
  - `enriched_at` — UTC timestamp

  Returns `nil` when the input is not a domain shape (no dot, looks like
  an email, or empty string).
  """
  @spec enrich_domain(String.t() | nil) :: map() | nil
  def enrich_domain(nil), do: nil
  def enrich_domain(""), do: nil

  def enrich_domain(input) when is_binary(input) do
    trimmed = input |> String.trim() |> String.downcase()

    cond do
      trimmed == "" -> nil
      String.contains?(trimmed, "@") -> nil
      not String.contains?(trimmed, ".") -> nil
      true -> build_domain_evidence(trimmed)
    end
  end

  def enrich_domain(_), do: nil

  defp build_domain_evidence(normalized) do
    tld =
      normalized
      |> String.split(".")
      |> Enum.reject(&(&1 == ""))
      |> List.last()
      |> case do
        nil -> "local"
        v -> v
      end

    %{
      input_type: :domain,
      normalized_domain: normalized,
      tld: tld,
      perimeter_enrichment_available: false,
      reason: "PrismaticPerimeter requires per-tenant workspace context — V1 records the input only.",
      enriched_at: DateTime.utc_now()
    }
  end

  # ---------------------------------------------------------------------------
  # Internal
  # ---------------------------------------------------------------------------

  defp dispatch_async(%CfoAssessment{} = assessment) do
    case Process.whereis(PrismaticDd.TaskSupervisor) do
      nil ->
        # Test or boot-incomplete environments: run inline so callers don't
        # block on supervision tree availability. The caller's process picks
        # up the cost; this is fine for the demo flow where create_assessment
        # is only invoked from a LiveView event.
        Task.start(fn -> do_run(assessment, []) end)

      _pid ->
        Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
          do_run(assessment, [])
        end)
    end
  end

  defp do_run(%CfoAssessment{} = assessment, opts) do
    target = pick_target(assessment)
    domain_evidence = enrich_domain(assessment.domain)

    case QuickInvestigate.run(target, opts) do
      {:ok, envelope} ->
        envelope = augment_with_domain_evidence(envelope, domain_evidence)
        update_with_envelope(assessment, envelope, opts)

      {:error, reason} ->
        partial = augment_with_domain_evidence(%{}, domain_evidence)
        mark_failed(assessment, format_reason(reason), partial)
    end
  rescue
    # ZERO:RESCUE_OK — Defensive boundary around external pipeline so
    # the demo persists a clean failure rather than crashing the caller.
    e ->
      Logger.warning("[CfoDemo] investigation crashed: #{inspect(e)}")
      partial = augment_with_domain_evidence(%{}, enrich_domain(assessment.domain))
      mark_failed(assessment, Exception.message(e), partial)
  end

  defp augment_with_domain_evidence(envelope, nil), do: envelope

  defp augment_with_domain_evidence(envelope, %{} = evidence) when is_map(envelope) do
    telemetry =
      envelope
      |> Map.get(:pipeline_telemetry, %{})
      |> ensure_map()
      |> Map.put(:domain_enrichment, %{
        module: "PrismaticDd.CfoDemo.enrich_domain",
        duration_ms: 0,
        result: evidence
      })

    envelope
    |> Map.put(:domain_evidence, evidence)
    |> Map.put(:pipeline_telemetry, telemetry)
  end

  defp ensure_map(value) when is_map(value), do: value
  defp ensure_map(_), do: %{}

  defp pick_target(%CfoAssessment{domain: domain, company_name: name}) do
    cond do
      is_binary(domain) and domain != "" -> domain
      is_binary(name) and name != "" -> name
      true -> ""
    end
  end

  defp update_with_envelope(%CfoAssessment{} = assessment, envelope, _opts) do
    summary =
      Summarizer.summarize(envelope,
        company_name: assessment.company_name,
        domain: assessment.domain
      )

    case_id = cast_case_id(Map.get(envelope, :case_id) || Map.get(envelope, "case_id"))

    update_attrs = %{
      status: "completed",
      envelope_snapshot: jsonable(envelope),
      executive_summary: summary.executive_summary,
      cfo_recommendation: summary.cfo_recommendation,
      cfo_severity_level: summary.cfo_severity_level,
      overall_score: summary.overall_score,
      confidence: summary.confidence,
      case_id: case_id,
      completed_at: DateTime.utc_now()
    }

    {:ok, updated} =
      assessment
      |> CfoAssessment.changeset(update_attrs)
      |> repo().update()

    broadcast(updated)
    updated
  end

  defp broadcast(%CfoAssessment{id: id} = assessment) do
    Phoenix.PubSub.broadcast(@pubsub, topic(id), {:cfo_demo_updated, assessment})
  end

  defp jsonable(value) when is_map(value) do
    value
    |> Map.new(fn {k, v} -> {to_key(k), jsonable(v)} end)
  end

  defp jsonable(value) when is_list(value), do: Enum.map(value, &jsonable/1)

  defp jsonable(value) when is_atom(value) and not is_boolean(value) and not is_nil(value), do: Atom.to_string(value)

  defp jsonable(%DateTime{} = value), do: DateTime.to_iso8601(value)
  defp jsonable(%Date{} = value), do: Date.to_iso8601(value)
  defp jsonable(value), do: value

  defp to_key(k) when is_atom(k), do: Atom.to_string(k)
  defp to_key(k) when is_binary(k), do: k
  defp to_key(k), do: inspect(k)

  defp format_reason(reason) when is_binary(reason), do: reason
  defp format_reason(reason), do: inspect(reason)

  # Schema requires Ecto.UUID; envelopes may carry slugs ("REDACTED-2026-04-29")
  # which we keep in envelope_snapshot but drop from the typed FK column.
  defp cast_case_id(nil), do: nil

  defp cast_case_id(value) when is_binary(value) do
    case Ecto.UUID.cast(value) do
      {:ok, uuid} -> uuid
      :error -> nil
    end
  end

  defp cast_case_id(_), do: nil

  @spec repo() :: module()
  defp repo, do: Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
end
