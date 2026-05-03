defmodule Mix.Tasks.Promo.Passes.RawHtmlBlankLine do
  @moduledoc """
  Pass: detect raw-HTML blocks in markdown that contain blank lines
  followed by ≥4-space-indented continuation lines — the CommonMark
  pattern that silently turns interactive widgets into escaped code
  blocks.

  ## The bug

  CommonMark HTML block (type 6) starts at a line beginning with a
  recognized block-level tag like `<div`, `<section`, `<article`. The
  block continues UNTIL THE FIRST BLANK LINE. After that blank line the
  parser exits HTML-block state and resumes regular markdown rules. If
  the next line is indented ≥4 spaces, CommonMark interprets it as an
  indented code block — and the rest of the author's "HTML" renders as
  escaped `<pre><code>` text.

  Real-world hit (2026-05-03): 23 glossary widgets (Alpine.js x-data
  components) on the promo site rendered their buttons/SVGs/result
  panels as escaped code instead of live HTML. Root cause: blank lines
  separating sub-blocks inside `<div x-data="…()">…</div>` plus the
  conventional 4-space indentation on each child element.

  ## Detection

  For every recognized HTML block in the prose stream of each markdown
  file:

    1. Identify the first line as opening (e.g. `<div…>` at column 0).
    2. Track depth of `<div>` opens minus closes to find the matching
       `</div>` at column 0 (heuristic — adequate for the patterns we
       see in glossary content).
    3. Within that block, flag every blank line that is immediately
       followed by a non-blank line indented ≥4 spaces.

  ## Auto-fix

  In write mode (default) the pass deletes the offending blank lines.
  This preserves all surrounding semantics — the lines between the
  deleted blanks were already pure HTML — and turns the whole block
  back into one continuous CommonMark HTML block (type 6) that renders
  correctly.

  ## Limits

  Only top-level block tags `<div`, `<section`, `<article`, `<aside`,
  `<nav`, `<form`, `<header`, `<footer`, `<details`, `<dialog`,
  `<table>` are tracked. Inline HTML (`<span>`, `<a>`, `<button>`
  starting mid-line) is out of scope and rarely triggers the bug.

  Use `<!-- NLLB:HTML_BLANK_OK -->` as a per-file exemption marker if
  the blank lines are intentional (e.g. a documentation example
  showing the bug itself).
  """

  @behaviour Mix.Tasks.Promo.Passes.Pass

  alias Mix.Tasks.Promo.Passes.Helpers

  @block_open_tags ~w(div section article aside nav form header footer details dialog table)
  @opening_pattern ~r/^<(div|section|article|aside|nav|form|header|footer|details|dialog|table)\b[^>]*>$/
  @exempt_marker "<!-- NLLB:HTML_BLANK_OK -->"

  @impl true
  def id, do: :raw_html_blank_line

  @impl true
  def name, do: "RAW_HTML_BLANK_LINE"

  @impl true
  def run(files, opts) do
    content_root = Keyword.fetch!(opts, :content_root)
    check? = Keyword.get(opts, :check, false)

    {total, violations} =
      Enum.reduce(files, {0, []}, fn file, {n, viols} ->
        text = File.read!(file)

        if Helpers.exempt?(text, @exempt_marker) do
          {n, viols}
        else
          {new_text, count, file_viols} = process_file(text, file, content_root)

          cond do
            count == 0 and file_viols == [] ->
              {n, viols}

            check? ->
              {n, viols ++ file_viols}

            count > 0 ->
              File.write!(file, new_text)
              {n + count, viols}

            true ->
              {n, viols}
          end
        end
      end)

    if check? and violations != [] do
      {:violations, violations}
    else
      {:ok, total}
    end
  end

  @doc false
  def process_file(text, file, content_root) do
    lines = String.split(text, "\n")
    blocks = find_html_blocks(lines)

    {removable_idx, viols} = analyze_blocks(blocks, lines, file, content_root)

    if removable_idx == [] do
      {text, 0, viols}
    else
      kept = lines |> Enum.with_index() |> Enum.reject(fn {_, i} -> i in removable_idx end) |> Enum.map(&elem(&1, 0))
      {Enum.join(kept, "\n"), length(removable_idx), viols}
    end
  end

  # Find {start_idx, end_idx} ranges of top-level HTML blocks (column-0 open + close).
  @doc false
  def find_html_blocks(lines) do
    {acc, _open} =
      lines
      |> Enum.with_index()
      |> Enum.reduce({[], nil}, &scan_line/2)

    Enum.reverse(acc)
  end

  defp scan_line({line, idx}, {acc, nil}) do
    case Regex.run(@opening_pattern, line) do
      [_, tag] -> {acc, {idx, tag, 1}}
      _ -> {acc, nil}
    end
  end

  defp scan_line({line, idx}, {acc, {start_idx, tag, depth}}) do
    cond do
      # Same-tag close at column 0 with depth==1 → block ends here
      line == "</#{tag}>" and depth == 1 ->
        {[{start_idx, idx} | acc], nil}

      # Same-tag close at column 0 with deeper nesting
      line == "</#{tag}>" ->
        {acc, {start_idx, tag, depth - 1}}

      # Same-tag open at column 0 (nesting)
      Regex.match?(~r/^<#{tag}\b[^>]*>$/, line) ->
        {acc, {start_idx, tag, depth + 1}}

      true ->
        {acc, {start_idx, tag, depth}}
    end
  end

  defp analyze_blocks(blocks, lines, file, content_root) do
    arr = List.to_tuple(lines)
    rel = Path.relative_to(file, content_root)

    Enum.reduce(blocks, {[], []}, fn {start_idx, end_idx}, {idx_acc, viol_acc} ->
      bad_idx =
        for i <- (start_idx + 1)..(end_idx - 1),
            blank_followed_by_indented?(arr, i, end_idx),
            do: i

      if bad_idx == [] do
        {idx_acc, viol_acc}
      else
        v = %{
          file: rel,
          check: name(),
          message:
            "HTML block at line #{start_idx + 1} contains #{length(bad_idx)} bug-prone blank line(s) — CommonMark will close the block and render the indented continuation as a code block",
          pass: id()
        }

        {idx_acc ++ bad_idx, [v | viol_acc]}
      end
    end)
  end

  # True iff line `i` is blank AND the next non-blank line within the block
  # is indented ≥4 spaces (the trigger for indented-code-block parsing).
  defp blank_followed_by_indented?(arr, i, end_idx) do
    line = elem(arr, i)

    if String.trim(line) == "" do
      next_indented_within_block?(arr, i + 1, end_idx)
    else
      false
    end
  end

  defp next_indented_within_block?(_arr, j, end_idx) when j >= end_idx, do: false

  defp next_indented_within_block?(arr, j, end_idx) do
    case elem(arr, j) do
      "" -> next_indented_within_block?(arr, j + 1, end_idx)
      <<" ", " ", " ", " ", _::binary>> -> true
      <<"\t", _::binary>> -> true
      _ -> false
    end
  end

  @doc "Public list of recognized opening tags — for tests + docs."
  def block_tags, do: @block_open_tags
end
