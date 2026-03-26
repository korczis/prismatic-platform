# TACH:EXEMPT - Testing enforcement infrastructure
defmodule Mix.Tasks.Doctrine.AstCheckTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for the mix doctrine.ast_check task.
  Validates task metadata, module loadability, and shortdoc presence.
  """

  describe "task metadata" do
    test "task module is loadable" do
      assert Code.ensure_loaded?(Mix.Tasks.Doctrine.AstCheck)
    end

    test "has shortdoc attribute" do
      attrs = Mix.Tasks.Doctrine.AstCheck.__info__(:attributes)
      shortdoc = Keyword.get(attrs, :shortdoc)
      assert shortdoc != nil
      assert is_list(shortdoc)
      assert length(shortdoc) > 0
    end

    test "has moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} =
        Code.fetch_docs(Mix.Tasks.Doctrine.AstCheck)

      assert module_doc != :hidden
      assert module_doc != :none
    end

    test "implements Mix.Task behaviour" do
      behaviours =
        Mix.Tasks.Doctrine.AstCheck.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Mix.Task in behaviours
    end

    test "run/1 function is exported" do
      exports = Mix.Tasks.Doctrine.AstCheck.__info__(:functions)
      assert {:run, 1} in exports
    end
  end
end
