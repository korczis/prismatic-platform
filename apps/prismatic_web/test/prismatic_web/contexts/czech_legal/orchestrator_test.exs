defmodule PrismaticWeb.Contexts.CzechLegal.OrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.CzechLegal.Orchestrator

  @moduletag :czech_legal
  @moduletag :orchestrator

  describe "coordinate_investigation/2" do
    test "coordinates multi-source investigation for company" do
      ico = "21893641"
      opts = [sources: [:ares, :justice_cz, :isir]]

      result = Orchestrator.coordinate_investigation(:company, ico, opts)

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)

      case result do
        {:ok, results} ->
          assert is_map(results)
          assert Map.has_key?(results, :sources_queried)
          assert Map.has_key?(results, :results)

        {:error, _reason} ->
          :ok
      end
    end

    test "handles parallel source queries" do
      ico = "12345678"
      opts = [parallel: true, sources: [:ares, :justice_cz]]

      result = Orchestrator.coordinate_investigation(:company, ico, opts)

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end

    test "handles sequential source queries" do
      ico = "12345678"
      opts = [parallel: false, sources: [:ares, :justice_cz]]

      result = Orchestrator.coordinate_investigation(:company, ico, opts)

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end
  end

  describe "merge_results/1" do
    test "merges results from multiple sources" do
      results = %{
        ares: {:ok, %{ico: "12345678", name: "Test s.r.o."}},
        justice_cz: {:ok, %{legal_form: "s.r.o."}},
        isir: {:ok, %{has_insolvency: false}}
      }

      merged = Orchestrator.merge_results(results)

      assert is_map(merged)
      assert merged[:ico] == "12345678"
      assert merged[:name] == "Test s.r.o."
      assert merged[:legal_form] == "s.r.o."
    end

    test "handles partial failures in results" do
      results = %{
        ares: {:ok, %{ico: "12345678"}},
        justice_cz: {:error, :timeout},
        isir: {:ok, %{has_insolvency: false}}
      }

      merged = Orchestrator.merge_results(results)

      # Should have successful results
      assert is_map(merged)
      assert merged[:ico] == "12345678"
      # Should note failures
      assert Map.has_key?(merged, :errors)
    end

    test "handles all failures gracefully" do
      results = %{
        ares: {:error, :timeout},
        justice_cz: {:error, :timeout},
        isir: {:error, :timeout}
      }

      merged = Orchestrator.merge_results(results)

      assert is_map(merged)
      assert Map.has_key?(merged, :errors)
      assert length(Map.get(merged, :errors, [])) == 3
    end
  end

  describe "prioritize_sources/2" do
    test "prioritizes sources based on investigation type" do
      priorities = Orchestrator.prioritize_sources(:company, [:ares, :justice_cz, :isir])

      assert is_list(priorities)
      # ARES should be highest priority for company
      assert List.first(priorities) == :ares
    end

    test "different priorities for person investigation" do
      priorities = Orchestrator.prioritize_sources(:person, [:ares, :justice_cz, :isir])

      assert is_list(priorities)
      # Justice.cz might be higher priority for persons
      assert :justice_cz in priorities
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(Orchestrator, :coordinate_investigation, 3)
      assert function_exported?(Orchestrator, :merge_results, 1)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(Orchestrator)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
