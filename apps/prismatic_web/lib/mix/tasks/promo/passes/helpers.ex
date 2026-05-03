defmodule Mix.Tasks.Promo.Passes.Helpers do
  @moduledoc """
  Shared helpers for all `mix promo.fix_links` passes.

  Extracted from the original Python prototypes (lab_link_rewriter.py,
  fix_kompendium_typos.py, etc.) and unified so every pass uses the
  same fence-aware splitter, exemption-marker logic, and target
  resolution.
  """

  @fence_pattern ~r/^[ \t]*(```|~~~)/

  @doc "Split markdown text into prose and fenced-code chunks."
  @spec split_code_blocks(String.t()) :: [{:prose | :code, String.t()}]
  def split_code_blocks(text) do
    {chunks, buf, _fence} =
      text
      |> String.split("\n")
      |> Enum.reduce({[], [], nil}, &split_line/2)

    final =
      if buf == [] do
        chunks
      else
        [{:prose, Enum.join(Enum.reverse(buf), "\n")} | chunks]
      end

    Enum.reverse(final)
  end

  defp split_line(line, {chunks, buf, fence}) do
    case Regex.run(@fence_pattern, line) do
      [_, marker] ->
        handle_fence_line(line, marker, chunks, buf, fence)

      nil ->
        {chunks, [line | buf], fence}
    end
  end

  defp handle_fence_line(line, marker, chunks, buf, nil) do
    flushed = if buf == [], do: chunks, else: [{:prose, Enum.join(Enum.reverse(buf), "\n")} | chunks]
    {flushed, [line], marker}
  end

  defp handle_fence_line(line, marker, chunks, buf, marker) do
    code_chunk = {:code, Enum.join(Enum.reverse([line | buf]), "\n")}
    {[code_chunk | chunks], [], nil}
  end

  defp handle_fence_line(line, _marker, chunks, buf, fence) do
    {chunks, [line | buf], fence}
  end

  @doc """
  True when the file carries a per-file marker disabling this pass.

  Markers:
    * `<!-- NLLB:ABS_OK -->` — exempt from absolute-link rewrite
    * `<!-- NLLB:PLANNED_OK -->` — broken-target tolerance
  """
  @spec exempt?(String.t(), String.t()) :: boolean()
  def exempt?(text, marker), do: String.contains?(text, marker)

  @doc "Resolve a host-absolute URL path to a Zola @/...md target if it exists."
  @spec resolve_target(String.t(), String.t()) :: String.t() | nil
  def resolve_target(url_path, content_root) do
    rel = url_path |> String.trim_leading("/") |> String.trim_trailing("/")

    cond do
      rel == "" ->
        nil

      File.regular?(Path.join(content_root, "#{rel}.md")) ->
        "@/#{rel}.md"

      File.regular?(Path.join([content_root, rel, "_index.md"])) ->
        "@/#{rel}/_index.md"

      File.regular?(Path.join([content_root, rel, "index.md"])) ->
        "@/#{rel}/index.md"

      true ->
        nil
    end
  end

  @doc "Discover known content sections by listing top-level dirs of content_root."
  @spec discover_sections(String.t()) :: MapSet.t()
  def discover_sections(content_root) do
    content_root
    |> File.ls!()
    |> Enum.filter(fn name ->
      not String.starts_with?(name, ".") and File.dir?(Path.join(content_root, name))
    end)
    |> MapSet.new()
  end

  @doc """
  Walk the chunks list, applying `transformer` to each prose chunk while
  leaving code chunks untouched. Returns `{new_text, change_count}`.
  """
  @spec transform_prose([{:prose | :code, String.t()}], (String.t() -> {String.t(), non_neg_integer()})) ::
          {String.t(), non_neg_integer()}
  def transform_prose(chunks, transformer) do
    {acc, count} =
      Enum.reduce(chunks, {[], 0}, fn
        {:code, chunk}, {acc, count} ->
          {[chunk | acc], count}

        {:prose, chunk}, {acc, count} ->
          {new_chunk, delta} = transformer.(chunk)
          {[new_chunk | acc], count + delta}
      end)

    {acc |> Enum.reverse() |> Enum.join("\n"), count}
  end

  @doc "Read text, run a `(text, opts) -> {new_text, count}` rewriter, write if changed (unless --check)."
  @spec process_file(String.t(), keyword(), (String.t(), keyword() -> {String.t(), non_neg_integer()})) ::
          {:ok, non_neg_integer()}
  def process_file(file, opts, rewriter) do
    text = File.read!(file)
    {new_text, count} = rewriter.(text, opts)

    cond do
      count == 0 ->
        {:ok, 0}

      Keyword.get(opts, :check, false) ->
        {:ok, count}

      true ->
        File.write!(file, new_text)
        {:ok, count}
    end
  end
end
