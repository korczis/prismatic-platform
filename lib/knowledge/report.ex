defmodule Knowledge.Report do
  @moduledoc """
  Renders the `_system/*.md` quality reports (spec §18-§21, §34) and the
  session-context / archive timeline index (spec's curated-core scope
  decision: session logs are surfaced as one compact index rather than
  thousands of individual notes).

  Every report here is a straight rendering of data already computed by
  `Knowledge.Resolver` / `Knowledge.Validator` — no new analysis happens in
  this module, only formatting.
  """

  alias Knowledge.Resolver.Resolved

  @spec duplicates(Resolved.t()) :: String.t()
  def duplicates(%Resolved{duplicate_candidates: []}) do
    """
    # Potential duplicates

    None detected in this sync.
    """
  end

  def duplicates(%Resolved{duplicate_candidates: candidates}) do
    body =
      candidates
      |> Enum.map(fn %{reason: reason, key: key, paths: paths} ->
        """
        ## #{key}

        Reason: `#{reason}`

        #{Enum.map_join(paths, "\n", &"- `#{&1}`")}

        Recommendation: likely historical / overlapping documents — review
        manually before merging. Not auto-merged.
        """
      end)
      |> Enum.join("\n")

    """
    # Potential duplicates

    #{length(candidates)} candidate group(s) detected by exact-normalized-title
    or exact-filename match. This is a report, not an automatic merge — human
    review decides whether these are true duplicates, historical variants, or
    coincidentally similar names.

    #{body}
    """
  end

  @spec broken_links(Resolved.t()) :: String.t()
  def broken_links(%Resolved{broken_links: []}) do
    """
    # Broken links

    0 unresolved internal links.
    """
  end

  def broken_links(%Resolved{broken_links: links}) do
    {unresolved_wiki, broken_relative} =
      Enum.split_with(links, fn {_path, _target, kind} -> kind == :unresolved_wikilink end)

    """
    # Broken links

    #{length(links)} total: #{length(broken_relative)} broken relative links,
    #{length(unresolved_wiki)} unresolved `[[wikilinks]]`.

    Most broken relative links point at real files outside the curated-core
    vault scope (see `Knowledge.Source` moduledoc) — e.g. `.aiad/commands/`,
    `.aiad/agents/`, `.claude/modules/` — which is expected, not a defect in
    this sync. A link is only worth fixing by hand if its target is genuinely
    inside vault scope and simply missing.

    ## Broken relative links

    #{render_link_table(broken_relative)}

    ## Unresolved wikilinks

    #{render_link_table(unresolved_wiki)}
    """
  end

  defp render_link_table([]), do: "_none_"

  defp render_link_table(links) do
    links
    |> Enum.sort()
    |> Enum.map_join("\n", fn {source, target, _kind} -> "- `#{source}` → `#{target}`" end)
  end

  @spec orphans(Resolved.t()) :: String.t()
  def orphans(%Resolved{orphans: [], nodes_by_id: _}) do
    """
    # Orphan notes

    None detected — every note has at least one inbound or outbound edge.
    """
  end

  def orphans(%Resolved{orphans: orphan_ids, nodes_by_id: nodes_by_id}) do
    rows =
      orphan_ids
      |> Enum.map(&Map.get(nodes_by_id, &1))
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(& &1.source.path)
      |> Enum.map_join("\n", fn node -> "- `#{node.source.path}` — #{node.title}" end)

    """
    # Orphan notes

    #{length(orphan_ids)} note(s) with no inbound or outbound edge in the
    resolved graph. Not auto-linked — this vault deliberately avoids
    manufacturing relationships just to make Graph View denser. Each should
    be reviewed for: whether it can be reasonably linked from an existing
    MOC/canonical note, whether it belongs in Archive, or whether it's
    simply a self-contained reference document with no natural neighbors.

    #{rows}
    """
  end

  @spec conflicts(Resolved.t()) :: String.t()
  def conflicts(%Resolved{nodes_by_id: nodes_by_id}) do
    adr_mismatches =
      nodes_by_id
      |> Map.values()
      |> Enum.filter(&(&1.metadata[:adr_number_mismatch] == true))

    if adr_mismatches == [] do
      """
      # Potential conflicts

      None detected in this sync (only ADR filename/title numbering drift is
      checked automatically — see moduledoc on `Knowledge.Extractor.Markdown`).
      """
    else
      rows =
        Enum.map_join(adr_mismatches, "\n\n", fn node ->
          """
          ## #{node.source.path}

          Filename number: ADR-#{node.metadata[:adr_filename_number]}
          Title heading number: ADR-#{node.metadata[:adr_title_number]}

          Possible explanation: ADR renumbered on disk without updating the
          in-document heading, or vice versa.

          Confidence: high (direct string extraction from filename vs. H1)
          """
        end)

      """
      # Potential conflicts

      #{length(adr_mismatches)} ADR(s) with mismatched filename vs. title numbering.

      #{rows}
      """
    end
  end

  @doc """
  ADRs and policies whose status resolved to `:unknown` — surfaced
  explicitly rather than silently absorbed as "expected uncertainty" (an
  AI review finding: `Knowledge.Frontmatter`'s bold-line scan only checks
  the first ~30 lines, and a status line beyond that — behind a long
  preamble or title block — would resolve to :unknown with no visible
  signal that it might be a parsing gap rather than a genuinely
  undocumented status).
  """
  @spec unknown_status(Resolved.t()) :: String.t()
  def unknown_status(%Resolved{nodes_by_id: nodes_by_id}) do
    undetermined =
      nodes_by_id
      |> Map.values()
      |> Enum.filter(&(&1.kind in [:adr, :policy] and &1.status == :unknown))
      |> Enum.sort_by(& &1.source.path)

    if undetermined == [] do
      """
      # ADRs/policies with unknown status

      None — every ADR and policy in this sync had a resolvable status.
      """
    else
      rows =
        Enum.map_join(undetermined, "\n", fn node ->
          "- `#{node.source.path}` (#{node.kind}) — #{node.title}"
        end)

      """
      # ADRs/policies with unknown status

      #{length(undetermined)} document(s) classified as `:adr` or `:policy` have no
      resolvable `**Status:**` line. This can mean either the document
      genuinely has no stated status (an unfilled ADR template, e.g.), or a
      real status line exists beyond the first ~30 lines that
      `Knowledge.Frontmatter`'s bold-line scan doesn't reach (see its
      moduledoc) — review each entry to tell the two apart.

      #{rows}
      """
    end
  end

  @doc """
  Documents whose `---` YAML frontmatter fence was present but failed to
  parse — distinct from "no frontmatter at all", and surfaced explicitly
  rather than silently treated as having no metadata. Before this report
  existed, a malformed YAML block made a document's title/status/topics
  vanish with zero signal anywhere, contradicting this vault's own
  explicit-uncertainty design goal. An AI review finding.
  """
  @spec frontmatter_parse_errors(Resolved.t()) :: String.t()
  def frontmatter_parse_errors(%Resolved{nodes_by_id: nodes_by_id}) do
    failures =
      nodes_by_id
      |> Map.values()
      |> Enum.filter(&Map.has_key?(&1.metadata, :frontmatter_parse_error))
      |> Enum.sort_by(& &1.source.path)

    if failures == [] do
      """
      # Frontmatter parse errors

      None — every document with a `---` YAML frontmatter fence parsed
      successfully.
      """
    else
      rows =
        Enum.map_join(failures, "\n\n", fn node ->
          """
          ## #{node.source.path}

          Error: `#{node.metadata[:frontmatter_parse_error]}`

          This document has a `---` frontmatter fence, but its contents did
          not parse as valid YAML — its title/status/topics/aliases/tags
          were NOT extracted from frontmatter (falls back to the H1 heading
          or filename for title; status/topics/tags are simply absent).
          """
        end)

      """
      # Frontmatter parse errors

      #{length(failures)} document(s) have a `---` fence that failed to
      parse as YAML. This is a real defect in the source document (or a gap
      in this compiler's YAML handling) worth fixing — unlike "no
      frontmatter present", which is a normal, expected state for most of
      this corpus.

      #{rows}
      """
    end
  end

  @spec session_timeline([String.t()]) :: String.t()
  def session_timeline(session_paths) do
    by_year =
      session_paths
      |> Enum.group_by(fn path ->
        case Regex.run(~r/(\d{4})-\d{2}-\d{2}/, Path.basename(path)) do
          [_, year] -> year
          nil -> "undated"
        end
      end)
      |> Enum.sort_by(fn {year, _} -> year end, :desc)

    sections =
      Enum.map_join(by_year, "\n\n", fn {year, paths} ->
        rows =
          paths
          |> Enum.sort(:desc)
          |> Enum.map_join("\n", fn path -> "- `#{path}`" end)

        "## #{year} (#{length(paths)} files)\n\n#{rows}"
      end)

    """
    ---
    title: Session Context & Archive Timeline
    type: archive_index
    generated: true
    kind: archive-index
    ---

    # Session Context & Archive Timeline

    `.claude/session-context/**` and `.claude/archives/**/session-context/**`
    hold #{length(session_paths)} dated operational session logs (each
    filename carries an ISO 8601 date, per this repository's SCTX doctrine).
    These are NOT rendered as individual Obsidian notes in this vault — there
    are far too many, and most record day-to-day session mechanics rather
    than durable knowledge worth a dedicated note. This index
    exists so the timeline itself stays navigable; open a source file directly
    at its `source_path` in the main repository checkout to read it.

    #{sections}
    """
  end

  @spec build_report(map()) :: String.t()
  def build_report(stats) do
    """
    ---
    title: Obsidian Vault Build Report
    type: report
    generated: true
    kind: build-report
    ---

    # Obsidian Vault Build Report

    Generated by `mix knowledge.sync` at #{stats.generated_at}.

    ## Sources

    Markdown documents scanned (curated-core): #{stats.sources_scanned}
    Markdown documents in session-context/archive index (not rendered as notes): #{stats.session_context_count}
    Markdown documents excluded entirely (garden/, .claude/skills/, generated, nested module READMEs): #{stats.excluded_count}

    ## Generated

    Notes created: #{stats.notes_created}
    Notes updated: #{stats.notes_updated}
    Notes unchanged (skip): #{stats.notes_skipped}
    MOCs: #{stats.moc_count}
    Knowledge graph nodes: #{stats.node_count}
    Knowledge graph edges: #{stats.edge_count}
    Explicit edges: #{stats.explicit_edge_count}
    Inferred edges: #{stats.inferred_edge_count}

    ## Classification

    #{stats.classification_table}

    ## Quality

    Broken links: #{stats.broken_link_count}
    Orphans: #{stats.orphan_count}
    Potential duplicates: #{stats.duplicate_count}
    Potential conflicts: #{stats.conflict_count}
    Extraction errors: #{stats.error_count}

    ## Timing

    Sync duration: #{stats.duration_ms}ms

    ## Important observations

    #{stats.observations}

    ## Recommended manual review

    - `_system/duplicates.md` — #{stats.duplicate_count} candidate group(s)
    - `_system/conflicts.md` — #{stats.conflict_count} ADR numbering conflict(s)
    - `_system/orphans.md` — #{stats.orphan_count} note(s) with no graph connections
    - `_system/broken-links.md` — links pointing outside curated-core scope
    - `_system/unknown-status.md` — ADRs/policies with no resolvable status
    - `_system/frontmatter-parse-errors.md` — documents with malformed YAML frontmatter
    """
  end
end
