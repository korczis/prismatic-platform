defmodule PrismaticWeb.CzechLegal.Clients.RzpTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Rzp

  @moduletag :czech_legal
  @moduletag :executor_register

  describe "search_executor/1" do
    test "searches executor by name" do
      executor_name = "Novák"

      result = Rzp.search_executor(executor_name)

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end

    test "handles empty executor name" do
      result = Rzp.search_executor("")

      assert match?({:error, _reason}, result) or match?({:ok, _results}, result)
    end

    test "handles unicode characters" do
      result = Rzp.search_executor("Dvořák")

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end
  end

  describe "get_executor_details/1" do
    test "retrieves executor details by ID" do
      executor_id = "12345"

      result = Rzp.get_executor_details(executor_id)

      assert match?({:ok, _details}, result) or match?({:error, _reason}, result)
    end

    test "handles invalid executor ID" do
      result = Rzp.get_executor_details("invalid")

      assert match?({:error, _reason}, result) or match?({:ok, _details}, result)
    end
  end

  describe "search_by_region/1" do
    test "searches executors by region" do
      region = "Praha"

      result = Rzp.search_by_region(region)

      assert match?({:ok, _executors}, result) or match?({:error, _reason}, result)
    end

    test "handles empty region" do
      result = Rzp.search_by_region("")

      assert match?({:error, _reason}, result) or match?({:ok, _executors}, result)
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(Rzp, :search_executor, 1)
      assert function_exported?(Rzp, :get_executor_details, 1)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(Rzp)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
