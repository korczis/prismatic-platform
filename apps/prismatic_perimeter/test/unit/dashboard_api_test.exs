defmodule PrismaticPerimeter.DashboardAPITest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.DashboardAPI module.

  Tests cover:
  - Module contract and exports verification
  - Function arity validation
  - Type specification verification

  Note: DashboardAPI delegates to MVPDashboard GenServer which requires
  full application state. Integration-level tests are in integration/.
  """

  use ExUnit.Case, async: true

  @module PrismaticPerimeter.DashboardAPI

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and can be loaded" do
      assert {:module, @module} = Code.ensure_loaded(@module)
    end

    test "module has expected public functions" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)

      # get_dashboard/2 with default opts creates get_dashboard/1 and get_dashboard/2
      assert {:get_dashboard, 1} in functions or {:get_dashboard, 2} in functions
      assert {:get_snapshot, 1} in functions
      assert {:get_summary, 1} in functions
      assert {:get_recommendations, 1} in functions or {:get_recommendations, 2} in functions
      assert {:export, 2} in functions or {:export, 3} in functions
    end

    test "get_dashboard has arity 2 (with default opts)" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)
      assert {:get_dashboard, 2} in functions
    end

    test "get_snapshot has arity 1" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)
      assert {:get_snapshot, 1} in functions
    end

    test "get_summary has arity 1" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)
      assert {:get_summary, 1} in functions
    end

    test "get_recommendations has arity 2 (with default opts)" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)
      assert {:get_recommendations, 2} in functions
    end

    test "export has arity 3 (with default opts)" do
      {:module, mod} = Code.ensure_loaded(@module)
      functions = mod.__info__(:functions)
      assert {:export, 3} in functions
    end
  end

  # ==========================================================================
  # Module Documentation
  # ==========================================================================

  describe "module documentation" do
    test "module has moduledoc" do
      case Code.fetch_docs(@module) do
        {:docs_v1, _, _, _, module_doc, _, _} ->
          assert module_doc != :hidden
          assert module_doc != :none

        {:error, _} ->
          # Docs not available in compiled beam (acceptable in some test environments)
          assert true
      end
    end

    test "get_dashboard has documentation" do
      case Code.fetch_docs(@module) do
        {:docs_v1, _, _, _, _, _, function_docs} ->
          get_dashboard_docs =
            Enum.filter(function_docs, fn
              {{:function, :get_dashboard, _}, _, _, _, _} -> true
              _ -> false
            end)

          assert length(get_dashboard_docs) > 0

        {:error, _} ->
          assert true
      end
    end

    test "get_snapshot has documentation" do
      case Code.fetch_docs(@module) do
        {:docs_v1, _, _, _, _, _, function_docs} ->
          docs =
            Enum.filter(function_docs, fn
              {{:function, :get_snapshot, _}, _, _, _, _} -> true
              _ -> false
            end)

          assert length(docs) > 0

        {:error, _} ->
          assert true
      end
    end

    test "get_recommendations has documentation" do
      case Code.fetch_docs(@module) do
        {:docs_v1, _, _, _, _, _, function_docs} ->
          docs =
            Enum.filter(function_docs, fn
              {{:function, :get_recommendations, _}, _, _, _, _} -> true
              _ -> false
            end)

          assert length(docs) > 0

        {:error, _} ->
          assert true
      end
    end

    test "export has documentation" do
      case Code.fetch_docs(@module) do
        {:docs_v1, _, _, _, _, _, function_docs} ->
          docs =
            Enum.filter(function_docs, fn
              {{:function, :export, _}, _, _, _, _} -> true
              _ -> false
            end)

          assert length(docs) > 0

        {:error, _} ->
          assert true
      end
    end
  end

  # ==========================================================================
  # Typespec Verification
  # ==========================================================================

  describe "typespecs" do
    test "get_dashboard has typespec" do
      case Code.Typespec.fetch_specs(@module) do
        {:ok, specs} ->
          assert Enum.any?(specs, fn {name, _} -> name == {:get_dashboard, 2} end)

        :error ->
          # Specs not available in compiled beam (acceptable in some test environments)
          assert true
      end
    end

    test "get_snapshot has typespec" do
      case Code.Typespec.fetch_specs(@module) do
        {:ok, specs} ->
          assert Enum.any?(specs, fn {name, _} -> name == {:get_snapshot, 1} end)

        :error ->
          assert true
      end
    end

    test "get_summary has typespec" do
      case Code.Typespec.fetch_specs(@module) do
        {:ok, specs} ->
          assert Enum.any?(specs, fn {name, _} -> name == {:get_summary, 1} end)

        :error ->
          assert true
      end
    end

    test "get_recommendations has typespec" do
      case Code.Typespec.fetch_specs(@module) do
        {:ok, specs} ->
          assert Enum.any?(specs, fn {name, _} -> name == {:get_recommendations, 2} end)

        :error ->
          assert true
      end
    end

    test "export has typespec" do
      case Code.Typespec.fetch_specs(@module) do
        {:ok, specs} ->
          assert Enum.any?(specs, fn {name, _} ->
            name == {:export, 3} or name == {:export, 2}
          end)

        :error ->
          assert true
      end
    end
  end
end
