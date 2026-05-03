defmodule Mix.Tasks.Promo.Passes.AbsoluteStyle do
  @moduledoc """
  Pass: rewrite host-absolute markdown links to Zola `@/` syntax.

      [text](/section/slug/)  →  [text](@/section/slug.md)

  Zola treats absolute paths as host-absolute (no base_url prefixing),
  which breaks GitHub Pages subpath deploys. The `@/` form lets Zola
  resolve and prefix `base_url` at build time.

  Only rewrites when the resolved target file exists in `content/`.
  Unresolvable links are left as-is so they remain visibly broken.
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  alias Mix.Tasks.Promo.Passes.Helpers

  @link_pattern ~r/\]\((\/[a-z][a-z0-9_\-\/]*?\/?)\)/
  @marker "NLLB:ABS_OK"

  @impl true
  def id, do: :absolute_style

  @impl true
  def name, do: "ABSOLUTE_STYLE"

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    sections = Helpers.discover_sections(content_root)
    check? = Keyword.get(opts, :check, false)

    {total_rewrites, violations} =
      Enum.reduce(files, {0, []}, fn file, {rw, viols} ->
        case process_file(file, sections, content_root, opts) do
          {:ok, 0, _} -> {rw, viols}
          {:ok, count, file_viols} -> {rw + count, viols ++ file_viols}
        end
      end)

    if check? and violations != [] do
      {:violations, violations}
    else
      {:ok, total_rewrites}
    end
  end

  @doc false
  def process_file(file, sections, content_root, opts) do
    text = File.read!(file)

    if Helpers.exempt?(text, @marker) do
      {:ok, 0, []}
    else
      do_process(file, text, sections, content_root, opts)
    end
  end

  defp do_process(file, text, sections, content_root, opts) do
    chunks = Helpers.split_code_blocks(text)

    {new_text, count} =
      Helpers.transform_prose(chunks, fn chunk ->
        rewrite_chunk(chunk, sections, content_root)
      end)

    violations =
      if count > 0 and Keyword.get(opts, :check, false) do
        rel = Path.relative_to(file, content_root)

        [
          %{
            file: rel,
            check: name(),
            message: "Found #{count} host-absolute markdown link(s) (autofix: mix promo.fix_links)",
            pass: id()
          }
        ]
      else
        []
      end

    cond do
      Keyword.get(opts, :check, false) ->
        {:ok, count, violations}

      count > 0 ->
        File.write!(file, new_text)
        {:ok, count, []}

      true ->
        {:ok, 0, []}
    end
  end

  defp rewrite_chunk(chunk, sections, content_root) do
    counter = :counters.new(1, [])

    new_chunk =
      Regex.replace(@link_pattern, chunk, fn full_match, path ->
        first_seg = path |> String.trim_leading("/") |> String.split("/") |> List.first()

        cond do
          is_nil(first_seg) ->
            full_match

          not MapSet.member?(sections, first_seg) ->
            full_match

          true ->
            case Helpers.resolve_target(path, content_root) do
              nil ->
                full_match

              replacement ->
                :counters.add(counter, 1, 1)
                "](#{replacement})"
            end
        end
      end)

    {new_chunk, :counters.get(counter, 1)}
  end
end
