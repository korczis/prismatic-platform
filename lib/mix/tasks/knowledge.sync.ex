defmodule Mix.Tasks.Knowledge.Sync do
  @moduledoc """
  Synchronize the Obsidian knowledge vault (`obsidian/`) from the
  repository's curated-core Markdown corpus.

  ## Usage

      mix knowledge.sync                # full sync, writes to obsidian/
      mix knowledge.sync --dry-run       # report what would change, write nothing
      mix knowledge.sync --check         # like --dry-run but exits non-zero if stale (CI)
      mix knowledge.sync --verbose       # explain why each file was created/updated/skipped
      mix knowledge.sync --force         # ignore manual-modification conflicts and overwrite

  ## Pipeline

      Knowledge.Source.discover/1
             |> Knowledge.Graph.build/1        (extraction)
             |> Knowledge.Resolver.resolve/1   (link resolution, orphans, duplicates)
             |> Knowledge.VaultPath.assign/1   (note path assignment)
             |> render (Obsidian notes, MOCs, Home.md, JSON graph, _system reports)
             |> Knowledge.Manifest             (incremental diff + conflict guard)
             |> Knowledge.Validator            (post-render validation)

  This task deliberately does NOT run `Mix.Task.run("app.start", [])` — the
  knowledge compiler has no dependency on the umbrella application tree
  booting (Ecto repos, Phoenix endpoints, etc.), only on `Jason` and
  `YamlElixir` being compiled, which they always are as root-level deps.
  Booting the full umbrella here would be a multi-second tax on every sync
  for zero benefit.

  ## Phase 2 (not implemented here)

  `Knowledge.Extractor.Elixir` (AST-based module/behaviour/typespec
  extraction) and `Knowledge.Extractor.ExDoc` are architected via the
  `Knowledge.Extractor` behaviour but not implemented in this task yet —
  see the moduledoc on `Knowledge.Extractor` for the interface contract
  they must satisfy, and `obsidian/README.md` for the Phase 2 plan.
  """

  use Mix.Task

  alias Knowledge.{Source, Graph, Resolver, VaultPath, Manifest, Validator, Report}
  alias Knowledge.Renderer.{Obsidian, Json, Moc}

  @shortdoc "Synchronize the Obsidian knowledge vault from the Markdown corpus"

  @vault_root "obsidian"
  @manifest_path "obsidian/_system/manifest.json"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        switches: [dry_run: :boolean, check: :boolean, verbose: :boolean, force: :boolean],
        aliases: [d: :dry_run, c: :check, v: :verbose, f: :force]
      )

    dry_run? = opts[:dry_run] || opts[:check] || false
    verbose? = opts[:verbose] || false
    root = File.cwd!()

    started_at_us = System.monotonic_time(:microsecond)
    result = sync(root, dry_run?, verbose?, opts, started_at_us)
    duration_us = System.monotonic_time(:microsecond) - started_at_us

    print_summary(result, duration_us)

    cond do
      opts[:check] and result.stale? ->
        Mix.shell().error("\nknowledge is stale — run `mix knowledge.sync` to regenerate")
        exit({:shutdown, 1})

      result.validation.ok? == false and not dry_run? ->
        Mix.shell().error("\nvalidation FAILED — see _system/broken-links.md")
        exit({:shutdown, 1})

      true ->
        :ok
    end
  end

  # Public (but @doc false — not part of the mix task's user-facing API) so
  # Mix.Tasks.Knowledge.SyncTest can exercise the full sync pipeline against
  # a fixture tree without going through `run/1`'s `File.cwd!()` /
  # `exit/1` calls, which would be awkward and unsafe to test directly
  # (mutating the test process's cwd, or trapping ExUnit-terminating exits).
  @doc false
  def sync(root, dry_run?, verbose?, opts, started_at_us) do
    manifest = Manifest.load(Path.join(root, @manifest_path))

    all_files = Source.discover(root)
    session_context_paths = Source.session_context(root)
    curated_core_count = Enum.count(all_files, &(&1.class == :curated_core))
    excluded_count = Enum.count(all_files, &(&1.class == :excluded))

    graph_result = Graph.build(root)
    resolved = Resolver.resolve(graph_result)

    placed_nodes = VaultPath.assign(Map.values(resolved.nodes_by_id))
    placed_by_id = Map.new(placed_nodes, &{&1.id, &1})
    resolved = %{resolved | nodes_by_id: placed_by_id}

    title_by_id = Map.new(placed_nodes, &{&1.id, &1.title})

    write_plan =
      Enum.map(placed_nodes, fn node ->
        classify_and_render(node, root, manifest, resolved.link_targets_by_node, title_by_id, verbose?)
      end)

    stale? = Enum.any?(write_plan, fn {action, _node, _content} -> action != :skip end)

    unless dry_run? do
      {written, conflicted_ids} = apply_write_plan(root, write_plan, manifest, opts[:force] || false)

      # Every downstream artifact (MOCs, Home, JSON graph, reports) that
      # references a node whose write was skipped due to a conflict must
      # see that node flagged — never silently rendered as if the sync
      # succeeded. See mark_conflicted/2 and apply_write_plan/4's moduledoc
      # comment for why (an AI review pass caught the original version
      # presenting drifted title/note_path information here).
      display_nodes = mark_conflicted(placed_nodes, conflicted_ids)
      display_resolved = %{resolved | nodes_by_id: Map.new(display_nodes, &{&1.id, &1})}

      write_mocs(root, display_nodes)
      write_home(root, display_nodes, all_files, session_context_paths)
      write_json_graph(root, display_resolved)

      write_reports(
        root,
        display_resolved,
        session_context_paths,
        build_report_stats(
          write_plan,
          display_nodes,
          display_resolved,
          graph_result,
          curated_core_count,
          session_context_paths,
          excluded_count,
          started_at_us
        )
      )

      # Only nodes actually written to disk (`written`) may update the
      # manifest — a node whose write was skipped due to an unresolved
      # manual-modification conflict must NOT have its manifest entry
      # advanced to "matches the new render", or the very next sync (even
      # with --force) would see source_hash already up to date and treat
      # the node as :skip before ever reaching the conflict/force check
      # again. This was a real bug caught while testing the fix for the
      # conflict-detection gap itself: `write_plan` includes conflicted
      # writes, `written` does not.
      manifest = update_manifest(manifest, written)
      Manifest.save(manifest, Path.join(root, @manifest_path))
    end

    # Validator.validate/2 joins its vault_root argument with each node's
    # note_path (relative to obsidian/) — passing the repo root here
    # instead of the vault directory made every single generated note look
    # unreadable (path off by one directory level), which made
    # `mix knowledge.sync --check` unusable as a CI gate. Caught by
    # comparing this driver's output against a manual Validator.validate
    # call during testing, not by inspection alone.
    validation = Validator.validate(resolved, Path.join(root, @vault_root))

    %{
      write_plan: write_plan,
      resolved: resolved,
      stale?: stale?,
      validation: validation,
      sources_scanned: curated_core_count,
      session_context_count: length(session_context_paths),
      total_markdown_count: length(all_files),
      error_count: length(graph_result.errors)
    }
  end

  defp build_report_stats(
         write_plan,
         placed_nodes,
         resolved,
         graph_result,
         curated_core_count,
         session_context_paths,
         excluded_count,
         started_at_us
       ) do
    created = Enum.count(write_plan, fn {a, _, _} -> a == :create end)
    updated = Enum.count(write_plan, fn {a, _, _} -> a == :update end)
    skipped = Enum.count(write_plan, fn {a, _, _} -> a == :skip end)
    conflict_count = Enum.count(placed_nodes, &(&1.metadata[:adr_number_mismatch] == true))

    unknown_status_count =
      Enum.count(placed_nodes, &(&1.kind in [:adr, :policy] and &1.status == :unknown))

    frontmatter_parse_error_count =
      Enum.count(placed_nodes, &Map.has_key?(&1.metadata, :frontmatter_parse_error))

    classification_table =
      placed_nodes
      |> Enum.group_by(& &1.document_type)
      |> Enum.sort_by(fn {t, _} -> to_string(t) end)
      |> Enum.map_join("\n", fn {t, g} -> "#{t}: #{length(g)}" end)

    observations = """
    - #{length(resolved.duplicate_candidates)} potential duplicate group(s) detected — see `_system/duplicates.md`.
    - #{conflict_count} ADR(s) have filename-vs-title numbering drift — see `_system/conflicts.md`.
    - #{length(resolved.orphans)} note(s) have no inbound/outbound graph edge — see `_system/orphans.md`.
    - #{unknown_status_count} ADR(s)/policy(ies) have no resolvable status — see `_system/unknown-status.md`.
    - #{frontmatter_parse_error_count} document(s) have malformed YAML frontmatter — see `_system/frontmatter-parse-errors.md`.
    - `docs/adrs/**` numbering is not globally unique across app-local ADR series — disambiguated by title in this vault, not merged.
    """

    %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      sources_scanned: curated_core_count,
      session_context_count: length(session_context_paths),
      excluded_count: excluded_count,
      notes_created: created,
      notes_updated: updated,
      notes_skipped: skipped,
      moc_count: length(Moc.moc_specs()) + 1,
      node_count: map_size(resolved.nodes_by_id),
      edge_count: length(resolved.edges),
      explicit_edge_count: Enum.count(resolved.edges, &(&1.confidence == :explicit)),
      inferred_edge_count: Enum.count(resolved.edges, &(&1.confidence == :inferred)),
      classification_table: classification_table,
      broken_link_count: length(resolved.broken_links),
      orphan_count: length(resolved.orphans),
      duplicate_count: length(resolved.duplicate_candidates),
      conflict_count: conflict_count,
      error_count: length(graph_result.errors),
      duration_ms: div(System.monotonic_time(:microsecond) - started_at_us, 1000),
      observations: observations
    }
  end

  # ---------------------------------------------------------------------
  # Per-node classify + render
  # ---------------------------------------------------------------------

  defp classify_and_render(node, root, manifest, link_targets_by_node, title_by_id, verbose?) do
    action = Manifest.classify(manifest, node.source.path, node.content_hash)

    if action == :skip do
      if verbose?, do: Mix.shell().info("SKIP   #{node.note_path}  (unchanged source)")
      {:skip, node, nil}
    else
      raw_body = read_source_body(root, node.source.path)
      resolved_targets = Map.get(link_targets_by_node, node.id, %{})
      rendered = Obsidian.render(node, title_by_id, resolved_targets, raw_body)

      if verbose? do
        reason = if action == :create, do: "new source", else: "source changed"
        Mix.shell().info("#{String.upcase(to_string(action))}  #{node.note_path}  (#{reason})")
      end

      {action, node, rendered}
    end
  end

  defp read_source_body(root, source_path) do
    full = Path.join(root, source_path)

    case File.read(full) do
      {:ok, content} ->
        {_yaml, _bold, body, _parse_error} = Knowledge.Frontmatter.parse(content)
        body

      {:error, _} ->
        ""
    end
  end

  # ---------------------------------------------------------------------
  # Disk writes
  # ---------------------------------------------------------------------

  # Returns `{written, conflicted_ids}`. `written` is the [{node, content}]
  # pairs actually written to disk — a strict subset of write_plan's
  # non-:skip entries, since a detected manual-modification conflict skips
  # the write. `conflicted_ids` is the MapSet of node ids whose write was
  # skipped for that reason — callers MUST propagate this into the nodes
  # passed to write_mocs/write_home/write_json_graph (via
  # `mark_conflicted/2`) so those downstream artifacts visibly flag a node
  # whose title/note_path they're about to reference does not actually
  # match what's on disk, rather than silently presenting drifted
  # information (caught by an AI review pass — the original version
  # rendered MOCs/Home/the JSON graph from the full "as if everything
  # wrote successfully" node set regardless of conflicts).
  defp apply_write_plan(root, write_plan, manifest, force?) do
    Enum.reduce(write_plan, {[], MapSet.new()}, fn
      {:skip, _node, _content}, acc ->
        acc

      {_action, node, content}, {written, conflicted} ->
        full_path = Path.join([root, @vault_root, node.note_path])
        File.mkdir_p!(Path.dirname(full_path))

        if not force? and manual_conflict?(manifest, node.source.path, full_path) do
          Mix.shell().error(
            "CONFLICT  #{node.note_path} was manually modified since the last sync — not overwriting (use --force to override)"
          )

          {written, MapSet.put(conflicted, node.id)}
        else
          File.write!(full_path, content)
          {[{node, content} | written], conflicted}
        end
    end)
  end

  # Flags each conflicted node's `metadata[:sync_conflict]` so downstream
  # renderers (MOC, Home, JSON graph) can visibly mark that this node's
  # title/note_path reflects the render the sync ATTEMPTED, not what is
  # actually persisted on disk (the on-disk file is the pre-conflict,
  # hand-edited content). Never silently drop the node from those views —
  # a missing entry would be just as misleading as a mismatched one.
  defp mark_conflicted(nodes, conflicted_ids) do
    if MapSet.size(conflicted_ids) == 0 do
      nodes
    else
      Enum.map(nodes, fn node ->
        if MapSet.member?(conflicted_ids, node.id) do
          %{node | metadata: Map.put(node.metadata, :sync_conflict, true)}
        else
          node
        end
      end)
    end
  end

  # A generated file is only overwritten without --force when the manifest
  # has no record of it (first write) or its on-disk hash still matches the
  # `note_hash` recorded at the last sync — i.e. nobody hand-edited it in
  # between. This deliberately does NOT compare on-disk content against the
  # *new* render: a source change legitimately producing a different render
  # is not a conflict, only a human edit landing between two syncs is.
  defp manual_conflict?(manifest, source_path, full_path) do
    case File.read(full_path) do
      {:ok, existing} ->
        on_disk_hash = :crypto.hash(:sha256, existing) |> Base.encode16(case: :lower)
        Manifest.manual_modification?(manifest, source_path, on_disk_hash)

      {:error, _} ->
        false
    end
  end

  # Components groups by owning application rather than document_type —
  # ~900 notes under document_type (almost all :guide) would render as one
  # unnavigable flat alphabetical list. See Knowledge.Renderer.Moc.render/4.
  #
  # This hardcodes the "Components" folder name independently of
  # Knowledge.Renderer.Moc's @moc_specs list — an AI review pass correctly
  # flagged that a rename of that folder label in one place without the
  # other would silently revert to :document_type grouping instead of
  # failing loudly. Mix.Tasks.Knowledge.SyncTest asserts
  # moc_grouping_overrides/0's keys are a subset of
  # Knowledge.Renderer.Moc.moc_specs()'s folder names, so that drift fails
  # a test instead of shipping unnoticed.
  @moc_grouping_overrides %{"Components" => :application}

  @doc false
  def moc_grouping_overrides, do: @moc_grouping_overrides

  defp write_mocs(root, placed_nodes) do
    by_folder = Enum.group_by(placed_nodes, fn n -> n.note_path |> Path.dirname() end)

    Enum.each(Moc.moc_specs(), fn {folder, title, _key, description} ->
      nodes = Map.get(by_folder, folder, [])
      grouping = Map.get(@moc_grouping_overrides, folder, :document_type)
      content = Moc.render(title, description, nodes, grouping)
      path = Path.join([root, @vault_root, "00 MOCs", folder <> ".md"])
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end)
  end

  defp write_home(root, placed_nodes, all_files, session_context_paths) do
    stats = %{
      node_count: length(placed_nodes),
      total_markdown_count: length(all_files),
      session_context_count: length(session_context_paths)
    }

    path = Path.join([root, @vault_root, "Home.md"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, Moc.render_home(stats))
  end

  defp write_json_graph(root, resolved) do
    content = Json.render(resolved)
    path = Path.join([root, @vault_root, "_system", "knowledge-graph.json"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end

  defp write_reports(root, resolved, session_context_paths, report_stats) do
    system_dir = Path.join([root, @vault_root, "_system"])
    File.mkdir_p!(system_dir)

    File.write!(Path.join(system_dir, "duplicates.md"), Report.duplicates(resolved))
    File.write!(Path.join(system_dir, "broken-links.md"), Report.broken_links(resolved))
    File.write!(Path.join(system_dir, "orphans.md"), Report.orphans(resolved))
    File.write!(Path.join(system_dir, "conflicts.md"), Report.conflicts(resolved))
    File.write!(Path.join(system_dir, "unknown-status.md"), Report.unknown_status(resolved))

    File.write!(
      Path.join(system_dir, "frontmatter-parse-errors.md"),
      Report.frontmatter_parse_errors(resolved)
    )

    File.write!(Path.join(system_dir, "build-report.md"), Report.build_report(report_stats))

    session_dir = Path.join([root, @vault_root, "Archive"])
    File.mkdir_p!(session_dir)

    File.write!(
      Path.join(session_dir, "Session Context & Archive Timeline.md"),
      Report.session_timeline(session_context_paths)
    )
  end

  # `written` is the [{node, content}] list `apply_write_plan/4` actually
  # wrote to disk — NOT the raw write_plan, which also contains entries
  # skipped due to a manual-modification conflict. Advancing the manifest
  # for a conflicted entry would make the conflict undetectable on the
  # next sync (source_hash would already look "up to date").
  defp update_manifest(manifest, written) do
    Enum.reduce(written, manifest, fn {node, content}, acc ->
      entry = %{
        source_hash: node.content_hash,
        note: node.note_path,
        note_hash: :crypto.hash(:sha256, content) |> Base.encode16(case: :lower),
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      Manifest.put(acc, node.source.path, entry)
    end)
  end

  # ---------------------------------------------------------------------
  # Summary
  # ---------------------------------------------------------------------

  defp print_summary(result, duration_us) do
    created = Enum.count(result.write_plan, fn {a, _, _} -> a == :create end)
    updated = Enum.count(result.write_plan, fn {a, _, _} -> a == :update end)
    skipped = Enum.count(result.write_plan, fn {a, _, _} -> a == :skip end)

    Mix.shell().info("""

    Knowledge sync

    Sources
      Markdown (curated-core)   #{result.sources_scanned}
      Session-context (indexed) #{result.session_context_count}
      Total tracked Markdown    #{result.total_markdown_count}

    Generated
      Created                   #{created}
      Updated                   #{updated}
      Unchanged (skip)          #{skipped}
      Graph nodes               #{map_size(result.resolved.nodes_by_id)}
      Graph edges                #{length(result.resolved.edges)}

    Validation
      Broken links               #{length(result.resolved.broken_links)}
      Orphans                    #{length(result.resolved.orphans)}
      Potential duplicates       #{length(result.resolved.duplicate_candidates)}
      Extraction errors          #{result.error_count}

    Duration                     #{Float.round(duration_us / 1_000_000, 2)}s
    """)
  end
end
