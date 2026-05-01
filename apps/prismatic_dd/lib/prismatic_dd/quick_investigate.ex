defmodule PrismaticDd.QuickInvestigate do
  @moduledoc """
  Single-entry orchestrator for the "input -> verdict" demo slice.

  Wraps the existing Czech DD investigation flow into one callable function
  suitable for IEx sessions, Mix tasks, REST endpoints, and LiveView handlers.

  ## Example

      iex> {:ok, envelope} = PrismaticDd.QuickInvestigate.run("29155142")
      iex> envelope.recommendation.verdict
      :risk

  ## What it does

  1. Resolves the input to a typed target (company/person/domain/...).
  2. Creates a DD case (or reuses one) and registers the entity.
  3. Runs the selected OSINT adapters (default: top 5 Czech registries).
  4. Applies the DDLevel L5 gate (cross-validated, 2+ sources, conf >= 0.7).
  5. Builds an EvidenceBundle from gated findings.
  6. Executes Decision.RuntimePipeline (10 stages: normalize, ..., recommend, ..., explain).
  7. Returns a DecisionEnvelope with score, verdict, dimensions, flags, trace.

  The function is synchronous and blocks until the pipeline completes.
  Use `run_async/2` for LiveView-friendly non-blocking execution.
  """

  alias PrismaticDd.DDLevel.Gate
  alias PrismaticDd.Decision.EvidenceBundle
  alias PrismaticDd.Decision.RuntimePipeline
  alias PrismaticDd.Investigation
  alias PrismaticDd.TargetResolver
  alias PrismaticOsintSources.Adapters.Czech

  require Logger

  @typedoc "Preset source bundles keyed by atom"
  @type preset :: :top5_czech | :all_czech | :registry_only | [module()]

  @top5_czech [
    Czech.Ares,
    Czech.Isir,
    Czech.Cedr,
    Czech.OrRegistry,
    Czech.Cnb
  ]

  @registry_only [
    Czech.Ares,
    Czech.OrRegistry,
    Czech.RejstrikFirem
  ]

  @doc """
  Run a synchronous investigation -> decision pipeline.

  Returns `{:ok, envelope}` on success or `{:error, reason}` on any stage failure.
  """
  @spec run(String.t(), preset() | keyword()) :: {:ok, map()} | {:error, term()}
  def run(input, preset_or_opts \\ :top5_czech)

  def run(input, preset) when is_atom(preset), do: run(input, sources: preset)

  def run(input, sources_or_opts) when is_list(sources_or_opts) and sources_or_opts != [] do
    opts =
      if is_atom(hd(sources_or_opts)) do
        [sources: sources_or_opts]
      else
        sources_or_opts
      end

    do_run(input, opts)
  end

  defp do_run(input, opts) do
    started_at = System.monotonic_time(:millisecond)

    with {:ok, target} <- resolve_target(input),
         {:ok, case_id} <- ensure_case(target, opts),
         sources = resolve_sources(Keyword.get(opts, :sources, :top5_czech), target),
         {:ok, findings} <- run_investigation(case_id, target, sources, opts),
         gate_result = Gate.filter(5, findings, entity_id: target_entity_id(target)),
         {:ok, bundle} <- build_bundle(target, gate_result),
         {:ok, envelope} <- execute_pipeline(bundle, case_id, opts) do
      duration = System.monotonic_time(:millisecond) - started_at

      Logger.info(
        "[QuickInvestigate] DONE input=#{inspect(input)} " <>
          "verdict=#{inspect(envelope.recommendation.verdict)} " <>
          "score=#{envelope.scorecard.total_score} " <>
          "sources=#{length(sources)} findings=#{length(findings)} duration_ms=#{duration}"
      )

      :telemetry.execute(
        [:prismatic, :dd, :quick_investigate, :done],
        %{duration_ms: duration, findings_count: length(findings)},
        %{
          case_id: case_id,
          verdict: envelope.recommendation.verdict,
          score: envelope.scorecard.total_score
        }
      )

      {:ok, Map.put(envelope, :case_id, case_id)}
    end
  end

  @doc """
  Run a non-blocking investigation and receive PubSub messages.

  Subscribe to `"dd:quick:\#{ref}"` before calling; you will receive
  `{:quick_done, envelope}` or `{:quick_error, reason}`.
  """
  @spec run_async(String.t(), keyword()) :: {:ok, reference()}
  def run_async(input, opts \\ []) do
    ref = make_ref()
    topic = "dd:quick:#{inspect(ref)}"

    Task.Supervisor.start_child(PrismaticDd.TaskSupervisor, fn ->
      case run(input, opts) do
        {:ok, envelope} ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:quick_done, envelope})

        {:error, reason} ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:quick_error, reason})
      end
    end)

    {:ok, ref}
  end

  # ---------------------------------------------------------------------------
  # Stage helpers
  # ---------------------------------------------------------------------------

  defp resolve_target(input) do
    case TargetResolver.resolve(input) do
      {:ok, %{type: type, display_name: name, query: query, identifiers: ids}}
      when type in [:company, :person, :domain, :email, :ip] ->
        {:ok, %{type: type, display_name: name, value: query, identifiers: ids}}

      {:ok, _} ->
        {:error, {:unsupported_type, input}}

      {:error, reason} ->
        {:error, {:unresolved_target, reason}}
    end
  end

  defp ensure_case(target, opts) do
    case Keyword.fetch(opts, :case_id) do
      {:ok, id} when is_binary(id) ->
        {:ok, id}

      _ ->
        name = "Quick DD: #{target.display_name}"

        case PrismaticDd.create_case(name) do
          {:ok, %{id: id}} -> {:ok, id}
          {:error, _} = err -> err
        end
    end
  end

  defp resolve_sources(:top5_czech, _target), do: @top5_czech
  defp resolve_sources(:all_czech, %{type: type}), do: Investigation.available_sources(type)
  defp resolve_sources(:registry_only, _target), do: @registry_only
  defp resolve_sources(modules, _target) when is_list(modules), do: modules

  defp run_investigation(case_id, target, sources, opts) do
    _ = upsert_entity(case_id, target)

    case Investigation.run_for_case(case_id, sources, opts) do
      {:ok, per_entity} ->
        findings = per_entity |> Map.values() |> Enum.flat_map(&(&1.findings || []))
        {:ok, findings}

      {:error, _} = err ->
        err
    end
  end

  defp upsert_entity(case_id, %{type: type, display_name: name, value: value}) do
    attrs = %{identifier: value}

    with {:ok, entity} <- PrismaticDd.create_entity(type, name, attrs),
         :ok <- PrismaticDd.add_entity_to_case(case_id, entity.id) do
      {:ok, entity}
    end
  end

  defp target_entity_id(%{value: value}), do: value

  defp build_bundle(target, %{passing: passing, contradictions: contradictions}) do
    items =
      passing
      |> Enum.flat_map(fn claim -> claim.findings end)
      |> Enum.map(&finding_to_evidence_item/1)

    bundle = EvidenceBundle.build(:dd_czech, target.display_name, items)

    if EvidenceBundle.sufficient?(bundle) do
      {:ok, Map.put(bundle, :contradictions, contradictions)}
    else
      {:error, {:insufficient_evidence, length(items)}}
    end
  end

  defp finding_to_evidence_item(finding) do
    %{
      category: Map.get(finding, :category, :unknown),
      title: Map.get(finding, :title, "finding"),
      description: Map.get(finding, :snippet, ""),
      source_type: Map.get(finding, :source_type, :unknown),
      source_id: Map.get(finding, :source_id, "unknown"),
      risk_level: Map.get(finding, :risk_level, :low),
      confidence: Map.get(finding, :confidence, 0.5),
      observed_at: Map.get(finding, :observed_at) || DateTime.utc_now(),
      metadata: Map.get(finding, :metadata, %{})
    }
  end

  defp execute_pipeline(bundle, case_id, opts) do
    input = %{
      raw_inputs: bundle.evidence_items || [],
      actors: Keyword.get(opts, :actors, []),
      case_metadata: %{
        case_id: case_id,
        subject: bundle.subject,
        domain: bundle.domain,
        contradictions: Map.get(bundle, :contradictions, [])
      },
      options: opts
    }

    case RuntimePipeline.run(input, case_id: case_id) do
      {:ok, output} -> {:ok, output}
      {:error, _} = err -> err
    end
  end
end
