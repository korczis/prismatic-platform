defmodule Mix.Tasks.Promo.Passes.BrokenAtRef do
  @moduledoc """
  Pass: detect Zola `@/path/file.md` references where the target file
  does not exist. This catches breakage introduced by stub-generators
  that emit related-term links to files that don't exist yet (the
  Phase 9 self-referential breakage class).

  This pass is **detect-only** in `--check` mode and **logs warnings**
  in apply mode without rewriting — fixing requires either authoring
  the missing target or removing the reference, both of which need
  human judgment.
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  @at_ref_pattern ~r/@\/([a-zA-Z0-9_\-\/]+\.md)/

  @impl true
  def id, do: :broken_at_ref

  @impl true
  def name, do: "BROKEN_AT_REF"

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    check? = Keyword.get(opts, :check, false)

    violations =
      files
      |> Enum.flat_map(fn file ->
        text = File.read!(file)
        rel = Path.relative_to(file, content_root)

        @at_ref_pattern
        |> Regex.scan(text)
        |> Enum.map(&Enum.at(&1, 1))
        |> Enum.uniq()
        |> Enum.reject(fn target -> File.regular?(Path.join(content_root, target)) end)
        |> Enum.map(fn target ->
          %{
            file: rel,
            check: name(),
            message: "Broken @/ reference: `@/#{target}` (target does not exist in content/)",
            pass: id()
          }
        end)
      end)

    cond do
      check? and violations != [] -> {:violations, violations}
      not check? and violations != [] -> {:ok, length(violations)}
      true -> {:ok, 0}
    end
  end
end
