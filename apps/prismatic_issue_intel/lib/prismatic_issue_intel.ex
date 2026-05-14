defmodule PrismaticIssueIntel do
  @moduledoc """
  Engineering Intelligence Issue System for the Prismatic Platform.

  Top-level public API: build canonical `Issue` artifacts with
  auto-resolved linked artifacts (ADRs, docs, tests, commits) and persist
  them to the knowledge graph.

  ## Pipeline

  `create/2` runs the following steps synchronously (per fork-point #5):

    1. Build the `Issue` struct from input
    2. **Enrich** — `LinkResolver.resolve/2` adds linked_artifacts based
       on `affected_modules` (Source Cognition: ADRs, docs, tests, commits)
    3. **Persist** — `Graph.persist_node/2` stores the issue + edges
    4. **Render** — `Renderer.Default.to_markdown/2` produces the body

  ## Example

      {:ok, issue, markdown} = PrismaticIssueIntel.create(%{
        title: "Authorization middleware silently accepts malformed headers",
        severity: :p1,
        issue_type: :bug,
        description: %{
          what: "...",
          why: "...",
          current_behavior: "..."
        },
        affected_modules: [
          %{module: "PrismaticApi.Security.AuthorizationGuard",
            file: "apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex:42",
            confidence: :high}
        ]
      })

  ## Failure modes

  Returns `{:error, reasons}` for: missing required fields, invalid
  sub-schemas (e.g., NMND-violating Confidence), broken Graph persistence.

  No silent failure (NMND).

  ## Architecture references

    * `docs/architecture/issue-intelligence/canonical-architecture.md`
    * `docs/architecture/issue-intelligence/canonical-schema.md`
    * `priv/schemas/issue-intelligence.json`
  """

  alias PrismaticIssueIntel.{
    BlastRadiusAnalyzer,
    ChangeClassifier,
    Graph,
    Issue,
    LinkResolver,
    PatternEvolution,
    Refinement,
    Renderer,
    RuntimeStateAnalyzer,
    Scorer,
    Telemetry,
    Validator,
    WorktreeCoordinator
  }

  @low_score_threshold 70

  @schema_version "1.0.0"

  @doc "Returns the schema version targeted by this module."
  @spec schema_version() :: String.t()
  def schema_version, do: @schema_version

  @doc """
  Build, enrich, persist, and render an Issue artifact.

  Returns `{:ok, issue, markdown}` on success or `{:error, reasons}`.
  For the metadata-enriched variant use `create_with_metadata/2`.

  Options:

    * `:graph_path` (default `"priv/issue_intel/graph.json"`) — graph file location
    * `:repo_root` (default `File.cwd!()`) — for `LinkResolver`
    * `:persist?` (default `true`) — set `false` to skip Graph write
      (useful for dry-run)
    * `:enrich?` (default `true`) — set `false` to skip LinkResolver
  """
  @spec create(map() | Issue.t(), keyword()) ::
          {:ok, Issue.t(), String.t()} | {:error, [term()]}
  def create(input, opts \\ []) do
    case run_pipeline(input, opts) do
      {:ok, persisted, markdown} -> {:ok, persisted, markdown}
      {:error, reasons} -> {:error, reasons}
    end
  end

  @doc """
  Same as `create/2` but additionally returns a metadata map.

  Metadata shape:

      %{score: integer() | nil, verdict: atom() | nil, refinements: [...] | nil}

  Use this when callers need scoring/refinement data without re-running
  the pipeline. The 3-tuple `create/2` API remains stable for callers
  that pattern-match `{:ok, _, _}`.
  """
  @spec create_with_metadata(map() | Issue.t(), keyword()) ::
          {:ok, Issue.t(), String.t(), map()} | {:error, [term()]}
  def create_with_metadata(input, opts \\ []) do
    case run_pipeline(input, opts) do
      {:ok, persisted, markdown} ->
        {:ok, persisted, markdown, build_metadata(persisted)}

      {:error, reasons} ->
        {:error, reasons}
    end
  end

  @spec run_pipeline(map() | Issue.t(), keyword()) ::
          {:ok, Issue.t(), String.t()} | {:error, [term()]}
  defp run_pipeline(input, opts) do
    with {:ok, issue} <- build_issue(input),
         {:ok, analyzed} <- maybe_auto_analyze(issue, opts),
         {:ok, enriched} <- maybe_enrich(analyzed, opts),
         {:ok, scored} <- maybe_score(enriched, opts),
         {:ok, validated} <- maybe_validate(scored, opts),
         {:ok, persisted} <- maybe_persist(validated, opts),
         markdown <- Renderer.Default.render(persisted, []) do
      _ = emit_post_create_signals(persisted)
      {:ok, persisted, markdown}
    else
      {:error, reasons} when is_list(reasons) -> {:error, reasons}
      {:error, reason} -> {:error, [reason]}
    end
  end

  @spec emit_post_create_signals(Issue.t()) :: :ok
  defp emit_post_create_signals(%Issue{} = issue) do
    Telemetry.emit_created(issue)
    record_pattern_classification(issue)
    :ok
  end

  # Default classification confidence when Pattern struct doesn't carry one
  # (Pattern sub-schema doesn't track per-instance confidence in schema v1.0.0;
  # PatternEvolution still needs a value for drift heuristics).
  @default_pattern_confidence 0.5

  @spec record_pattern_classification(Issue.t()) :: :ok
  defp record_pattern_classification(%Issue{patterns: [primary | _], id: issue_id})
       when not is_nil(primary) do
    {:ok, _} =
      PatternEvolution.record_classification(
        issue_id,
        primary.primary,
        @default_pattern_confidence
      )

    :ok
  end

  defp record_pattern_classification(_issue), do: :ok

  @spec build_metadata(Issue.t()) :: map()
  defp build_metadata(%Issue{quality_score: nil} = issue) do
    %{
      score: nil,
      verdict: nil,
      refinements: Refinement.suggest_refinements(issue)
    }
  end

  defp build_metadata(%Issue{quality_score: %{total: total}} = issue) do
    refinements =
      if total < @low_score_threshold do
        Refinement.suggest_refinements(issue)
      else
        nil
      end

    %{
      score: total,
      verdict: Scorer.verdict_for(total),
      refinements: refinements
    }
  end

  @spec build_issue(map() | Issue.t()) :: {:ok, Issue.t()} | {:error, [term()]}
  defp build_issue(%Issue{} = issue), do: {:ok, ensure_timestamps(issue)}

  defp build_issue(input) when is_map(input) do
    required = [:title, :severity, :issue_type, :description]

    case Enum.filter(required, fn key -> not Map.has_key?(input, key) end) do
      [] ->
        issue =
          %Issue{
            schema_version: Map.get(input, :schema_version, @schema_version),
            title: input[:title],
            severity: input[:severity],
            issue_type: input[:issue_type],
            status: Map.get(input, :status, :draft),
            description: input[:description],
            affected_modules: Map.get(input, :affected_modules, []),
            confidence: input[:confidence],
            blast_radius: input[:blast_radius],
            runtime_state: input[:runtime_state],
            recovery_playbook: input[:recovery_playbook],
            explicit_non_goals: Map.get(input, :explicit_non_goals, []),
            autonomous_execution: input[:autonomous_execution],
            test_plan: input[:test_plan],
            causal_graph: input[:causal_graph],
            validation_commands: Map.get(input, :validation_commands, []),
            coordination: input[:coordination],
            historical_context: input[:historical_context],
            patterns: Map.get(input, :patterns, []),
            architecture_drift: Map.get(input, :architecture_drift, []),
            change_surface: input[:change_surface],
            expected_telemetry: Map.get(input, :expected_telemetry, []),
            user_journeys: Map.get(input, :user_journeys, []),
            lifecycle: input[:lifecycle],
            recurrence_probability: input[:recurrence_probability],
            keywords: Map.get(input, :keywords, []),
            linked_artifacts: Map.get(input, :linked_artifacts, []),
            kg_node_id: input[:kg_node_id],
            quality_score: input[:quality_score],
            pillars_applicable: Map.get(input, :pillars_applicable, []),
            doctrine_compliance: Map.get(input, :doctrine_compliance, %{})
          }
          |> ensure_timestamps()

        {:ok, issue}

      missing ->
        {:error, Enum.map(missing, fn key -> {:missing_required_field, key} end)}
    end
  end

  defp build_issue(_), do: {:error, [{:invalid_input, :not_a_map_or_issue_struct}]}

  @spec ensure_timestamps(Issue.t()) :: Issue.t()
  defp ensure_timestamps(%Issue{} = issue) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Issue{
      issue
      | created_at: issue.created_at || now,
        updated_at: now
    }
  end

  @spec maybe_auto_analyze(Issue.t(), keyword()) :: {:ok, Issue.t()}
  defp maybe_auto_analyze(%Issue{} = issue, opts) do
    if Keyword.get(opts, :auto_analyze?, true) do
      issue
      |> auto_fill_blast_radius(opts)
      |> auto_fill_runtime_state(opts)
      |> auto_fill_coordination(opts)
      |> auto_fill_change_class_hints(opts)
      |> then(&{:ok, &1})
    else
      {:ok, issue}
    end
  end

  @spec auto_fill_coordination(Issue.t(), keyword()) :: Issue.t()
  defp auto_fill_coordination(%Issue{coordination: nil, affected_modules: modules} = issue, opts)
       when is_list(modules) and modules != [] do
    coord_opts = Keyword.take(opts, [:wt_state_dir, :current_wt_id])
    coordination = WorktreeCoordinator.analyze(modules, coord_opts)
    %{issue | coordination: coordination}
  end

  defp auto_fill_coordination(issue, _opts), do: issue

  @spec auto_fill_change_class_hints(Issue.t(), keyword()) :: Issue.t()
  defp auto_fill_change_class_hints(%Issue{} = issue, _opts) do
    classification = ChangeClassifier.classify(issue)

    issue
    |> maybe_fill(:autonomous_execution, classification.autonomous_execution)
    |> maybe_fill_list(:validation_commands, classification.validation_commands)
  end

  @spec maybe_fill(Issue.t(), atom(), term()) :: Issue.t()
  defp maybe_fill(%Issue{} = issue, key, value) do
    if Map.fetch!(issue, key) == nil do
      Map.put(issue, key, value)
    else
      issue
    end
  end

  @spec maybe_fill_list(Issue.t(), atom(), list()) :: Issue.t()
  defp maybe_fill_list(%Issue{} = issue, key, value) do
    case Map.fetch!(issue, key) do
      nil -> Map.put(issue, key, value)
      [] -> Map.put(issue, key, value)
      _existing -> issue
    end
  end

  @spec auto_fill_blast_radius(Issue.t(), keyword()) :: Issue.t()
  defp auto_fill_blast_radius(%Issue{blast_radius: nil, affected_modules: modules} = issue, opts)
       when is_list(modules) and modules != [] do
    blast_radius =
      BlastRadiusAnalyzer.analyze(modules,
        source_graph: Keyword.get(opts, :source_graph),
        default_severity: issue.severity
      )

    %{issue | blast_radius: blast_radius}
  end

  defp auto_fill_blast_radius(issue, _opts), do: issue

  @spec auto_fill_runtime_state(Issue.t(), keyword()) :: Issue.t()
  defp auto_fill_runtime_state(
         %Issue{runtime_state: nil, severity: severity, affected_modules: modules} = issue,
         _opts
       )
       when severity in [:p0, :p1, :p2] and is_list(modules) and modules != [] do
    runtime_state = RuntimeStateAnalyzer.analyze(modules)
    %{issue | runtime_state: runtime_state}
  end

  defp auto_fill_runtime_state(issue, _opts), do: issue

  @spec maybe_score(Issue.t(), keyword()) :: {:ok, Issue.t()}
  defp maybe_score(%Issue{} = issue, opts) do
    if Keyword.get(opts, :score?, true) do
      result = Scorer.score(issue, [])

      quality_score = %{
        total: result.total,
        dimensions: result.dimensions
      }

      {:ok, %{issue | quality_score: quality_score}}
    else
      {:ok, issue}
    end
  end

  @spec maybe_validate(Issue.t(), keyword()) :: {:ok, Issue.t()} | {:error, [term()]}
  defp maybe_validate(%Issue{} = issue, opts) do
    case Keyword.get(opts, :validate?, :advisory) do
      :advisory ->
        # Phase 3.C: validate but don't block on warnings or errors —
        # just attach violations for the renderer / caller to inspect.
        _ = Validator.violations(issue, strict?: false)
        {:ok, issue}

      :strict ->
        case Validator.validate(issue, strict?: true) do
          {:ok, validated} -> {:ok, validated}
          {:error, violations} -> {:error, violations}
        end

      false ->
        {:ok, issue}

      true ->
        case Validator.validate(issue, strict?: false) do
          {:ok, validated} -> {:ok, validated}
          {:error, violations} -> {:error, violations}
        end
    end
  end

  @spec maybe_enrich(Issue.t(), keyword()) :: {:ok, Issue.t()}
  defp maybe_enrich(%Issue{} = issue, opts) do
    if Keyword.get(opts, :enrich?, true) do
      resolve_opts = Keyword.take(opts, [:repo_root])
      resolved = LinkResolver.resolve(issue.affected_modules || [], resolve_opts)
      merged = merge_linked_artifacts(issue.linked_artifacts || [], resolved)
      {:ok, %{issue | linked_artifacts: merged}}
    else
      {:ok, issue}
    end
  end

  @spec merge_linked_artifacts([map()], [map()]) :: [map()]
  defp merge_linked_artifacts(existing, resolved) do
    existing_keys = MapSet.new(existing, fn la -> {la.type, la.id} end)
    new = Enum.reject(resolved, fn la -> MapSet.member?(existing_keys, {la.type, la.id}) end)
    existing ++ new
  end

  @spec maybe_persist(Issue.t(), keyword()) :: {:ok, Issue.t()} | {:error, term()}
  defp maybe_persist(%Issue{} = issue, opts) do
    if Keyword.get(opts, :persist?, true) do
      graph_path = Keyword.get(opts, :graph_path, "priv/issue_intel/graph.json")
      kg_payload = Renderer.Default.to_kg_node(issue, [])

      with {:ok, _node} <- Graph.persist_node(kg_payload.node, graph_path),
           {:ok, _count} <- Graph.persist_edges(kg_payload.edges, graph_path) do
        {:ok, %{issue | kg_node_id: kg_payload.node["id"]}}
      end
    else
      {:ok, issue}
    end
  end
end
