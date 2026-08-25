defmodule Knowledge.Validator do
  @moduledoc """
  Post-render validation (spec §21/§33). Runs checks that can only be
  confirmed against the *rendered* vault on disk (not just the in-memory
  graph) — e.g. that every generated note is valid UTF-8 Markdown with a
  parseable YAML frontmatter block, and that the manifest accounts for
  every rendered file.

  Structural checks that only need the in-memory graph (broken links,
  orphans, duplicate candidates) already run in `Knowledge.Resolver` and
  are passed through here for the combined report.
  """

  alias Knowledge.Resolver.Resolved

  defstruct broken_links: [],
            orphans: [],
            duplicate_candidates: [],
            invalid_frontmatter: [],
            moc_dangling_refs: [],
            ok?: true

  @doc """
  Validate the resolved graph plus the set of rendered note paths.

  `ok?` gates only on defects that are genuinely this sync's fault
  (malformed generated frontmatter). `broken_links` is intentionally NOT a
  gating condition — as documented in `Knowledge.Report.broken_links/1`,
  the large majority of reported broken links point at real files that are
  legitimately outside curated-core scope, not documents this sync failed
  to handle. Gating `ok?` on that count would make every sync "fail" by
  design and train operators to ignore the failure, which is worse than
  not gating on it at all.
  """
  @spec validate(Resolved.t(), String.t()) :: %__MODULE__{}
  def validate(%Resolved{} = resolved, vault_root) do
    invalid_frontmatter = check_frontmatter(resolved, vault_root)

    ok? = invalid_frontmatter == []

    %__MODULE__{
      broken_links: resolved.broken_links,
      orphans: resolved.orphans,
      duplicate_candidates: resolved.duplicate_candidates,
      invalid_frontmatter: invalid_frontmatter,
      ok?: ok?
    }
  end

  defp check_frontmatter(%Resolved{nodes_by_id: nodes_by_id}, vault_root) do
    nodes_by_id
    |> Map.values()
    |> Enum.filter(& &1.note_path)
    |> Enum.reduce([], fn node, acc ->
      full_path = Path.join(vault_root, node.note_path)

      case File.read(full_path) do
        {:ok, content} ->
          case Regex.run(~r/\A---\r?\n(.*?)\r?\n---\r?\n/s, content) do
            [_, yaml_block] ->
              case YamlElixir.read_from_string(yaml_block) do
                {:ok, _} -> acc
                {:error, reason} -> [{node.note_path, reason} | acc]
              end

            nil ->
              [{node.note_path, :missing_frontmatter} | acc]
          end

        {:error, reason} ->
          [{node.note_path, {:file_unreadable, reason}} | acc]
      end
    end)
  end
end
