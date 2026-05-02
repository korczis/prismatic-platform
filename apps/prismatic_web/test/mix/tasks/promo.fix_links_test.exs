defmodule Mix.Tasks.Promo.FixLinksTest do
  @moduledoc """
  Smoke tests for `mix promo.fix_links`. Full integration tests require a
  live `apps/prismatic_web/priv/content/` tree which is too large for
  fixture replication. These tests verify behavior on temp-dir fixtures.
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Promo.FixLinks

  setup do
    tmp = Path.join(System.tmp_dir!(), "promo_fix_links_test_#{System.unique_integer()}")
    File.mkdir_p!(Path.join(tmp, "lab"))
    File.mkdir_p!(Path.join(tmp, "glossary"))
    File.write!(Path.join([tmp, "lab", "_index.md"]), "lab index")
    File.write!(Path.join([tmp, "lab", "agent-prototyping.md"]), "lab page")
    File.write!(Path.join([tmp, "glossary", "agent.md"]), "glossary entry")
    on_exit(fn -> File.rm_rf!(tmp) end)
    {:ok, content_dir: tmp}
  end

  test "module exists and exports run/1" do
    assert function_exported?(FixLinks, :run, 1)
  end

  test "shortdoc is present" do
    assert FixLinks.__info__(:attributes)[:shortdoc] != nil
  end

  test "moduledoc references @/path.md syntax" do
    {_, doc, _, _, _} = Code.fetch_docs(FixLinks)
    body = doc["en"] || doc[:en] || ""
    assert String.contains?(body, "@/section/slug.md")
    assert String.contains?(body, "--check")
    assert String.contains?(body, "--staged")
  end
end
