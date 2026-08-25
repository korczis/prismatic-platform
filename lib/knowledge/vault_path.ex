defmodule Knowledge.VaultPath do
  @moduledoc """
  Assigns each `Knowledge.Node` a note path inside the vault, implementing
  the information architecture from the build report:

      obsidian/
        Home.md
        00 MOCs/
        Projects/           (top-level *.md: README, AGENTS, CLAUDE, CHANGELOG, ...)
        Architecture/        (docs/architecture/**)
        Decisions/            (docs/adrs/**, .aiad/policies/**)
        Components/          (apps/*/README, apps/*/docs/**)
        Concepts/             (docs/applications/**)
        Guides/                (docs/guides/**, docs/reference/**)
        Research/              (docs/research/**, docs/investigations/**)
        Reports/                (docs/reports/**)
        Roadmaps/                (docs/roadmap/**)
        Prompts/                  (.aiad/prompts/**, docs/prompts/**)
        Archive/                    (docs/archive/**, historical status)
        Specifications/               (docs/specs/**, docs/schemas/**)

  Depth is kept at or below the spec's `folder depth <= 3` guideline: each
  top folder maps 1:1 to a document_type/kind cluster, and the *source*
  directory shape (potentially 5+ levels deep under docs/) is flattened
  into a single note per source file rather than mirrored — Obsidian
  navigation is meant to run on links and MOCs, not a re-created filesystem
  tree (spec §4).

  Note filenames are the node's title, sanitized for filesystem safety,
  with the sanitized source path appended in parens ONLY when a title
  collision would otherwise occur (resolved by
  `Knowledge.VaultPath.disambiguate/1`), so day-to-day the vault reads as
  human titles, not slugs.
  """

  alias Knowledge.Node

  @doc "Top-level vault folder for a node, based on kind/document_type."
  @spec folder(Node.t()) :: String.t()
  def folder(%Node{kind: :adr}), do: "Decisions"
  def folder(%Node{kind: :policy}), do: "Decisions"
  def folder(%Node{kind: :architecture}), do: "Architecture"
  def folder(%Node{kind: :component_documentation}), do: "Components"
  def folder(%Node{kind: :concept}), do: "Concepts"
  def folder(%Node{kind: :guide}), do: "Guides"
  def folder(%Node{kind: :research}), do: "Research"
  def folder(%Node{kind: :report}), do: "Reports"
  def folder(%Node{kind: :roadmap}), do: "Roadmaps"
  def folder(%Node{kind: :specification}), do: "Specifications"
  def folder(%Node{kind: :prompt}), do: "Prompts"
  def folder(%Node{status: :superseded}), do: "Archive"
  def folder(%Node{status: :deprecated}), do: "Archive"
  def folder(%Node{document_type: :historical}), do: "Archive"
  def folder(%Node{kind: :overview, source: %{path: path}}) do
    if top_level_root_doc?(path), do: "Projects", else: "Guides"
  end

  def folder(%Node{}), do: "Guides"

  defp top_level_root_doc?(path), do: not String.contains?(path, "/")

  @doc "Sanitize a title into a safe filesystem basename (without extension)."
  @spec sanitize_filename(String.t()) :: String.t()
  def sanitize_filename(title) do
    title
    |> String.replace(~r/[\/\\:*?"<>|]/, "-")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, 180)
  end

  @doc """
  Assign `note_path` (relative to the vault root, e.g. `"Decisions/ADR-0017 Foo.md"`)
  to every node, disambiguating collisions by appending a short path-derived
  suffix rather than silently overwriting one note with another.

  Disambiguation is deterministic and guaranteed-unique: it never depends
  on enumeration order (no incrementing counters), and if the short
  2-segment parent-directory suffix still collides (two source files with
  the same title AND the same immediate two parent directories — observed
  live, e.g. two different `docs/reports/**` trees), it falls back to the
  full sanitized source path, which is unique by construction (one node
  per source path).
  """
  @spec assign([Node.t()]) :: [Node.t()]
  def assign(nodes) do
    nodes
    |> Enum.map(fn node -> {node, folder(node), sanitize_filename(node.title)} end)
    |> Enum.group_by(fn {_node, folder, filename} -> {folder, filename} end)
    |> Enum.flat_map(fn
      {{folder, filename}, [{node, _f, _fn}]} ->
        [%{node | note_path: Path.join(folder, filename <> ".md")}]

      {{folder, filename}, collisions} ->
        place_collisions(folder, filename, collisions)
    end)
  end

  defp place_collisions(folder, filename, collisions) do
    # First pass: short suffix (parent dir name).
    with_short_suffix =
      Enum.map(collisions, fn {node, _f, _fn} ->
        {node, "#{filename} (#{disambiguation_suffix(node)})"}
      end)

    still_colliding =
      with_short_suffix
      |> Enum.frequencies_by(fn {_node, name} -> name end)
      |> Enum.filter(fn {_name, count} -> count > 1 end)
      |> Enum.map(fn {name, _count} -> name end)
      |> MapSet.new()

    Enum.map(with_short_suffix, fn {node, short_name} ->
      final_name =
        if MapSet.member?(still_colliding, short_name) do
          "#{filename} (#{full_path_suffix(node)})"
        else
          short_name
        end

      %{node | note_path: Path.join(folder, final_name <> ".md")}
    end)
  end

  # Disambiguation suffix is derived from the source path's parent
  # directory — deterministic and stable across re-runs.
  defp disambiguation_suffix(%Node{source: %{path: path}}) do
    path
    |> Path.dirname()
    |> Path.split()
    |> Enum.take(-2)
    |> Enum.join("/")
  end

  # Guaranteed-unique fallback: a short hash of the full source path,
  # prefixed with a human-readable path fragment for orientation.
  #
  # An earlier version used only `path |> Path.rootname() |> String.replace("/", " - ")`
  # as the "guaranteed-unique" fallback. That is NOT actually guaranteed —
  # two distinct paths can collapse to the same string after substitution
  # (e.g. a literal "-" already present in one path segment vs. a "/" in
  # another: "docs/foo-bar/baz" and some other path both rendering as
  # "docs - foo-bar - baz"). One node exists per source path, so hashing
  # the path itself is the actual uniqueness guarantee; the readable
  # fragment stays only as a hint, never as the disambiguating element.
  defp full_path_suffix(%Node{source: %{path: path}}) do
    readable = path |> Path.rootname() |> String.replace("/", " - ")
    short_hash = :crypto.hash(:sha256, path) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "#{readable} #{short_hash}"
  end
end
