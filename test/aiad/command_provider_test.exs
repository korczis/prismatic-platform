defmodule AIAD.CommandProviderTest do
  @moduledoc """
  Phase 5B TACH coverage — command discovery surface.

  Originally targeted `apps/prismatic/lib/aiad/providers/command_provider.ex`
  which is absent in this worktree. The equivalent discovery surface lives in
  `AIAD.Indexer.index_commands/1` (commands under `.aiad/commands/`). These
  tests pin the discovery contract: directory traversal, `:command` typing,
  empty-directory tolerance, and idempotence across calls.
  """
  use ExUnit.Case, async: true

  @moduletag :aiad_phase5b_coverage

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "extractor.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "builder.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "indexer.ex"))
    :ok
  end

  describe "command discovery — happy path" do
    test "index_commands/1 returns a list of typed command specs" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      assert is_list(specs)
      assert Enum.all?(specs, fn spec -> spec.type == :command end)
    end

    test "each discovered command exposes :source, :type and :spec keys" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      for spec <- Enum.take(specs, 5) do
        assert Map.has_key?(spec, :source)
        assert Map.has_key?(spec, :type)
        assert Map.has_key?(spec, :spec)
        assert is_binary(spec.source)
        assert String.ends_with?(spec.source, ".md")
      end
    end
  end

  describe "command discovery — edge cases" do
    test "empty pipelines directory yields empty list, not crash" do
      # Use pipelines path which may be empty — discovery must tolerate it
      assert {:ok, specs} = AIAD.Indexer.index_pipelines(dry_run: true)
      assert is_list(specs)
    end

    test "discovery is deterministic across repeated invocations" do
      {:ok, first} = AIAD.Indexer.index_commands(dry_run: true)
      {:ok, second} = AIAD.Indexer.index_commands(dry_run: true)

      assert length(first) == length(second)
      assert Enum.map(first, & &1.source) == Enum.map(second, & &1.source)
    end

    test "command specs never have nil :spec field" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      refute Enum.any?(specs, fn spec -> is_nil(spec.spec) end)
    end
  end
end
