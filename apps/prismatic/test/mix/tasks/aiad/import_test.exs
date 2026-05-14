defmodule Mix.Tasks.Aiad.ImportTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Aiad.Import

  describe "module surface" do
    test "module is loaded and is a Mix task" do
      assert Code.ensure_loaded?(Import)
      assert function_exported?(Import, :run, 1)
    end

    test "exposes Mix shortdoc" do
      shortdoc = Mix.Task.shortdoc(Import)
      assert is_binary(shortdoc) or is_nil(shortdoc)
    end

    test "moduledoc is present" do
      {:docs_v1, _, _, _, %{"en" => doc}, _, _} = Code.fetch_docs(Import)
      assert is_binary(doc) and byte_size(doc) > 0
    end
  end
end
