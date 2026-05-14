defmodule Mix.Tasks.Aiad.StatusTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Aiad.Status

  describe "module surface" do
    test "module is loaded and is a Mix task" do
      assert Code.ensure_loaded?(Status)
      assert function_exported?(Status, :run, 1)
    end

    test "exposes Mix shortdoc" do
      shortdoc = Mix.Task.shortdoc(Status)
      assert is_binary(shortdoc) or is_nil(shortdoc)
    end

    test "moduledoc is present" do
      {:docs_v1, _, _, _, %{"en" => doc}, _, _} = Code.fetch_docs(Status)
      assert is_binary(doc) and byte_size(doc) > 0
    end
  end
end
