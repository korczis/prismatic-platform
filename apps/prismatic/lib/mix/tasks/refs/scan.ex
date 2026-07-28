defmodule Mix.Tasks.Refs.Scan do
  @moduledoc """
  Populates the reference graph from real repository content — the first
  concrete "migration phase" the mission calls for (ADR-035 deliberately
  shipped the schema/resolver/CLI with an empty graph and no populate
  step; this is that step, scoped to markdown documents).

  Scans the same markdown locations NLLB already validates
  (`Mix.Tasks.Check.Doctrines.Nllb`'s `CLAUDE.md`/`README.md`/`AGENTS.md`/
  `docs/**/*.md`/`.claude/**/*.md`/`.aiad/**/*.md`), and for each file:

    * upserts a `:document` node, `canonical_id` = the file's repo-relative
      path (stable as long as the file isn't moved — a real limitation,
      not glossed over: surviving a move requires a separate alias-mapping
      step this scan does not attempt, since detecting "this new path is a
      rename of that old path" needs git history, not just a file-tree
      diff)
    * extracts internal markdown links via `Nllb.extract_internal_links/1`
      and resolves each via `Nllb.resolve_link_target/2` — the exact same
      resolution NLLB's own broken-link check uses, so a link this scan
      turns into a `:references` edge is, by construction, a link NLLB
      would NOT flag as broken
    * upserts a `:document` node for the resolved target (best-effort
      title from its own first `# heading`, else its filename) and a
      `references` edge from source to target

  Broken links are skipped (not fabricated as nodes) and counted
  separately — this scan populates real, resolved structure only; running
  `mix refs.broken` / `mix check.doctrines --pillar nllb` remains the way
  to find what ISN'T resolved.

  Idempotent: re-running over unchanged content upserts the same nodes
  (via `Node.upsert/1`'s canonical_id match) and silently skips edges that
  already exist (the `(source_id, target_id, edge_type)` unique
  constraint) — safe to run repeatedly, e.g. in CI, without accumulating
  duplicates.

  ## Usage

      mix refs.scan
      mix refs.scan --json

  ## Explicitly out of scope for this pass (see ADR-035)

  Only markdown documents are scanned — modules, routes, commands, agents,
  workflows, policies, tests, issues and decisions (the other node kinds
  the schema supports) have no populate step here. Extending this task
  to `apps/**/*.md` (~9,600 more files, per discovery) or to non-markdown
  entity kinds is future work, not attempted in this pass.
  """
  use Mix.Task

  alias Mix.Tasks.Check.Doctrines.Nllb
  alias Prismatic.Evidence.Reference.{Edge, Node}

  @shortdoc "Populate the reference graph from markdown documents"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(args, strict: [json: :boolean])

    files = Nllb.collect_markdown_files([], [])
    stats = Enum.reduce(files, initial_stats(), &scan_file/2)

    if opts[:json] do
      Mix.shell().info(Jason.encode!(stats))
    else
      report(files, stats)
    end
  end

  defp initial_stats do
    %{
      files_scanned: 0,
      nodes_upserted: 0,
      edges_created: 0,
      edges_already_tracked: 0,
      links_broken: 0
    }
  end

  defp scan_file(file, stats) do
    content = File.read!(file)

    case upsert_document_node(file, content) do
      {:ok, source_node} ->
        base_dir = Path.dirname(file)

        content
        |> Nllb.extract_internal_links()
        |> Enum.reduce(%{stats | files_scanned: stats.files_scanned + 1}, fn {_line, _text,
                                                                              target},
                                                                             acc ->
          scan_link(target, base_dir, source_node, acc)
        end)

      {:error, _changeset} ->
        %{stats | files_scanned: stats.files_scanned + 1}
    end
  end

  defp scan_link(target, base_dir, source_node, stats) do
    case Nllb.resolve_link_target(target, base_dir) do
      {:ok, resolved} -> link_target_node(resolved, source_node, stats)
      :broken -> %{stats | links_broken: stats.links_broken + 1}
    end
  end

  defp link_target_node(resolved, source_node, stats) do
    relative = Path.relative_to(resolved, File.cwd!())

    case upsert_document_node(relative, read_if_exists(relative)) do
      {:ok, target_node} ->
        stats
        |> Map.put(:nodes_upserted, stats.nodes_upserted + 1)
        |> record_edge(source_node, target_node)

      {:error, _changeset} ->
        stats
    end
  end

  defp record_edge(stats, source_node, target_node) do
    case Edge.create(%{
           source_id: source_node.id,
           target_id: target_node.id,
           edge_type: :references
         }) do
      {:ok, _edge} -> %{stats | edges_created: stats.edges_created + 1}
      {:error, _changeset} -> %{stats | edges_already_tracked: stats.edges_already_tracked + 1}
    end
  end

  defp read_if_exists(path) do
    case File.read(path) do
      {:ok, content} -> content
      {:error, _} -> ""
    end
  end

  defp upsert_document_node(path, content) do
    result =
      Node.upsert(%{
        canonical_id: path,
        kind: :document,
        title: title_from_content(content) || Path.basename(path),
        source_path: path,
        content_hash: content_hash(content)
      })

    case result do
      {:ok, node} -> {:ok, node}
      {:error, _changeset} = error -> error
    end
  end

  defp title_from_content(""), do: nil

  defp title_from_content(content) do
    content
    |> String.split("\n", parts: 20)
    |> Enum.find_value(fn line ->
      case Regex.run(~r/^#\s+(.+)$/, String.trim(line)) do
        [_, heading] -> String.trim(heading)
        nil -> nil
      end
    end)
  end

  defp content_hash(""), do: nil
  defp content_hash(content), do: :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)

  defp report(files, stats) do
    Mix.shell().info("""
    Reference graph scan complete.
      Markdown files discovered: #{length(files)}
      Files scanned:             #{stats.files_scanned}
      Nodes upserted:            #{stats.nodes_upserted}
      Edges created:             #{stats.edges_created}
      Edges already tracked:     #{stats.edges_already_tracked}
      Links skipped (broken):    #{stats.links_broken}

    Run `mix refs.orphans` to see documents with no outgoing/incoming references,
    `mix refs.broken` for source_path/inverse-type integrity, or
    `mix check.doctrines --pillar nllb` for markdown-level broken links.
    """)
  end
end
