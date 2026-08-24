defmodule Knowledge.Renderer.Moc do
  @moduledoc """
  Renders the `00 MOCs/*.md` Maps of Content and `Home.md`.

  Each MOC groups its folder's notes by `document_type`/status rather than
  dumping a flat alphabetical file list (spec §11: "MOC nemá být pouhý
  seznam souborů. Má vysvětlovat strukturu.").
  """

  alias Knowledge.Node

  @moc_specs [
    {"Architecture", "Architecture", :architecture,
     "Core system architecture, subsystem design, and runtime structure."},
    {"Decisions", "Decisions", :decisions,
     "Architecture Decision Records (ADRs) and the 23-pillar doctrine policies " <>
       "that govern the platform."},
    {"Components", "Components", :components,
     "Per-application documentation — one cluster per umbrella app README/docs."},
    {"Concepts", "Concepts", :concepts,
     "Cross-cutting concepts and application-domain write-ups (docs/applications/**)."},
    {"Guides", "Guides", :guides, "How-to guides, references, and operational runbooks."},
    {"Research", "Research", :research, "Research artifacts and investigations."},
    {"Reports", "Reports", :reports, "Point-in-time status, completion, and audit reports."},
    {"Roadmaps", "Roadmaps", :roadmaps, "Forward-looking plans and roadmaps."},
    {"Prompts", "Prompts", :prompts, "First-class AIAD/LLM prompt templates."},
    {"Specifications", "Specifications", :specifications, "Formal specs and schemas."},
    {"Projects", "Projects", :projects, "Top-level project entry points (README, AGENTS, CHANGELOG, ...)."},
    {"Archive", "Archive", :archive, "Superseded, deprecated, or historical documents."}
  ]

  @spec moc_specs() :: list()
  def moc_specs, do: @moc_specs

  @doc """
  Render a MOC, grouping its notes by `document_type` (the default — right
  for small-to-medium clusters like Decisions, Architecture, Research).
  """
  @spec render(String.t(), String.t(), [Node.t()]) :: String.t()
  def render(folder_title, description, nodes), do: render(folder_title, description, nodes, :document_type)

  @doc """
  Render a MOC with an explicit grouping strategy. `:document_type` groups
  by `Node.document_type()`. `:application` groups by owning umbrella app
  (derived from `source.path`'s `apps/<name>/` prefix) — used for
  Components, whose ~900 notes under a flat `document_type` grouping
  (almost all `:guide`) would otherwise render as one unnavigable
  alphabetical list, exactly the "MOC as mere file list" the vault design
  explicitly avoids everywhere else.
  """
  @spec render(String.t(), String.t(), [Node.t()], :document_type | :application) :: String.t()
  def render(folder_title, description, nodes, grouping) do
    groups = group_nodes(nodes, grouping)

    sections =
      Enum.map_join(groups, "\n\n", fn {label, group} ->
        rows =
          group
          |> Enum.sort_by(& &1.title)
          |> Enum.map_join("\n", &render_row/1)

        "### #{label}\n\n#{rows}"
      end)

    """
    ---
    title: #{folder_title}
    type: moc
    generated: true
    kind: concept-index
    ---

    # #{folder_title}

    #{description}

    #{length(nodes)} note(s) in this cluster.

    #{sections}
    """
  end

  defp humanize(type) do
    type |> to_string() |> String.replace("_", " ") |> String.capitalize()
  end

  # A node flagged `metadata[:sync_conflict]` had its write skipped this
  # sync (a hand-edited generated note was found on disk) — its
  # title/note_path here reflect what the sync ATTEMPTED to render, not
  # what is actually persisted. Marking it inline rather than silently
  # listing it as if the sync succeeded (an AI review finding).
  defp render_row(%Node{metadata: %{sync_conflict: true}} = node) do
    "- ⚠️ [[#{node.title}]] _(sync conflict — on-disk content differs, see `_system/build-report.md`)_"
  end

  defp render_row(node), do: "- [[#{node.title}]]"

  defp group_nodes(nodes, :document_type) do
    nodes
    |> Enum.group_by(& &1.document_type)
    |> Enum.sort_by(fn {type, _} -> to_string(type) end)
    |> Enum.map(fn {type, group} -> {humanize(type), group} end)
  end

  defp group_nodes(nodes, :application) do
    nodes
    |> Enum.group_by(&owning_app/1)
    |> Enum.sort_by(fn {app, _} -> app end)
  end

  defp owning_app(%Node{source: %{path: path}}) do
    case Regex.run(~r{^apps/([^/]+)/}, path) do
      [_, app_name] -> app_name
      nil -> "(root)"
    end
  end

  @spec render_home(map()) :: String.t()
  def render_home(stats) do
    """
    ---
    title: Home
    type: moc
    generated: true
    kind: home
    ---

    # Prismatic Platform — Knowledge Base

    This vault is generated from the Prismatic Platform repository's Markdown
    documentation corpus by `mix knowledge.sync` (see `obsidian/README.md` for
    how it's built and how to regenerate it). It is a curated-core projection —
    #{stats.node_count} notes out of #{stats.total_markdown_count} tracked
    Markdown files in the repository — chosen for durable architectural,
    decision, and research value over day-to-day operational logs.

    ## Navigate by cluster

    - [[Architecture]] — system architecture and runtime design
    - [[Decisions]] — ADRs and doctrine policies
    - [[Components]] — per-application documentation
    - [[Concepts]] — cross-cutting concepts and application domains
    - [[Guides]] — how-to guides and references
    - [[Research]] — research artifacts and investigations
    - [[Reports]] — status and audit reports
    - [[Roadmaps]] — forward-looking plans
    - [[Prompts]] — AIAD/LLM prompt templates
    - [[Specifications]] — formal specs and schemas
    - [[Projects]] — top-level entry points
    - [[Archive]] — superseded and historical documents

    ## Data & provenance

    - `_system/manifest.json` — source → note mapping, for incremental resync
    - `_system/knowledge-graph.json` — machine-readable node/edge graph
    - `_system/build-report.md` — full statistics from the last sync
    - `_system/duplicates.md`, `_system/conflicts.md`, `_system/orphans.md`,
      `_system/broken-links.md` — quality reports requiring human review
    - [[Session Context & Archive Timeline]] — index into the #{stats.session_context_count}
      dated operational session logs not rendered as individual notes

    ## Recently discovered / unclassified

    See `_system/build-report.md` for anything flagged `:unknown` document_type.
    """
  end
end
