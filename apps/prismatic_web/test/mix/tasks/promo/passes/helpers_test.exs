defmodule Mix.Tasks.Promo.Passes.HelpersTest do
  @moduledoc """
  Tests for shared helpers used by all `mix promo.fix_links` passes.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Passes.Helpers

  setup do
    tmp = Path.join(System.tmp_dir!(), "helpers_#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(tmp, "lab"))
    File.mkdir_p!(Path.join(tmp, "glossary"))
    File.write!(Path.join([tmp, "lab", "_index.md"]), "x")
    File.write!(Path.join([tmp, "lab", "page.md"]), "y")
    File.write!(Path.join([tmp, "glossary", "agent.md"]), "z")
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_root: tmp}
  end

  test "split_code_blocks separates prose and ``` fenced code", _ do
    text = "Prose 1\n```\ncode\n```\nProse 2"
    chunks = Helpers.split_code_blocks(text)

    assert length(chunks) == 3
    assert {:prose, _} = Enum.at(chunks, 0)
    assert {:code, _} = Enum.at(chunks, 1)
    assert {:prose, _} = Enum.at(chunks, 2)
  end

  test "split_code_blocks handles ~~~ tilde fences", _ do
    text = "P\n~~~\ncode\n~~~\nP2"
    chunks = Helpers.split_code_blocks(text)

    code_chunks = Enum.filter(chunks, fn {kind, _} -> kind == :code end)
    assert length(code_chunks) == 1
  end

  test "split_code_blocks doesn't close ``` with ~~~", _ do
    text = "```\nA\n~~~\nB\n```\nC"
    chunks = Helpers.split_code_blocks(text)

    code_chunks = Enum.filter(chunks, fn {kind, _} -> kind == :code end)
    assert length(code_chunks) == 1
    assert elem(hd(code_chunks), 1) =~ "~~~"
  end

  test "exempt? finds NLLB:ABS_OK marker", _ do
    text = "Some content\n<!-- NLLB:ABS_OK -->\nMore content"
    assert Helpers.exempt?(text, "NLLB:ABS_OK")
  end

  test "exempt? returns false when marker absent", _ do
    refute Helpers.exempt?("plain text", "NLLB:ABS_OK")
  end

  test "resolve_target finds .md file", %{content_root: root} do
    assert Helpers.resolve_target("/glossary/agent/", root) == "@/glossary/agent.md"
  end

  test "resolve_target finds _index.md for sections", %{content_root: root} do
    assert Helpers.resolve_target("/lab/", root) == "@/lab/_index.md"
  end

  test "resolve_target returns nil for missing target", %{content_root: root} do
    assert Helpers.resolve_target("/missing/path/", root) == nil
  end

  test "discover_sections lists top-level dirs", %{content_root: root} do
    sections = Helpers.discover_sections(root)
    assert MapSet.member?(sections, "lab")
    assert MapSet.member?(sections, "glossary")
  end

  test "transform_prose touches only prose chunks", _ do
    chunks = [
      {:prose, "hello"},
      {:code, "```\ncode\n```"},
      {:prose, "world"}
    ]

    {result, count} =
      Helpers.transform_prose(chunks, fn chunk ->
        new = String.upcase(chunk)
        {new, if(new == chunk, do: 0, else: 1)}
      end)

    assert result =~ "HELLO"
    assert result =~ "WORLD"
    assert result =~ "```\ncode\n```"
    refute result =~ "CODE"
    assert count == 2
  end

  test "process_file --check mode does not write", %{content_root: root} do
    file = Path.join(root, "test.md")
    File.write!(file, "original")

    {:ok, _} =
      Helpers.process_file(file, [check: true], fn _text, _opts ->
        {"transformed", 1}
      end)

    assert File.read!(file) == "original"
  end

  test "process_file applies write when not in check mode", %{content_root: root} do
    file = Path.join(root, "test.md")
    File.write!(file, "original")

    {:ok, _} =
      Helpers.process_file(file, [], fn _text, _opts ->
        {"transformed", 1}
      end)

    assert File.read!(file) == "transformed"
  end
end
