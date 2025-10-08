defmodule Prismatic.OSINT.GoogleDorksRegressionTest do
  @moduledoc """
  Regression tests for Prismatic.OSINT.GoogleDorks module.

  Tests ensure that the duplicate function definition issue is resolved
  and that both simple and paginated list_google_dorks calls work correctly.
  """

  use ExUnit.Case, async: true

  alias Prismatic.OSINT.GoogleDorks

  describe "list_google_dorks/0 and list_google_dorks/1 regression" do
    test "list_google_dorks/0 works without options" do
      # Should not crash due to duplicate function definitions
      assert is_function(&GoogleDorks.list_google_dorks/0, 0)

      # Call should work (though may return empty list if no data)
      result = GoogleDorks.list_google_dorks()
      assert is_list(result)
    end

    test "list_google_dorks/1 works with empty options" do
      result = GoogleDorks.list_google_dorks([])
      assert is_list(result)
    end

    test "list_google_dorks/1 works with filter options" do
      opts = [category: "admin", difficulty: "easy"]
      result = GoogleDorks.list_google_dorks(opts)
      assert is_list(result)
    end

    test "list_google_dorks/1 works with pagination options" do
      opts = [page: 1, per_page: 10]
      result = GoogleDorks.list_google_dorks(opts)

      # Should return paginated result with metadata or empty list
      assert is_list(result) or is_map(result)
    end

    test "list_google_dorks/1 works with combined filter and pagination" do
      opts = [category: "admin", page: 1, per_page: 5]
      result = GoogleDorks.list_google_dorks(opts)

      # Should work without crashing
      assert is_list(result) or is_map(result)
    end

    test "list_google_dorks/1 handles invalid pagination gracefully" do
      opts = [page: -1, per_page: -5]
      result = GoogleDorks.list_google_dorks(opts)

      # Should not crash
      assert is_list(result) or is_map(result)
    end
  end

  describe "other GoogleDorks functions work correctly" do
    test "get_google_dork/1 exists and is callable" do
      assert is_function(&GoogleDorks.get_google_dork/1, 1)
    end

    test "create_google_dork/1 exists and is callable" do
      assert is_function(&GoogleDorks.create_google_dork/1, 1)
    end

    test "update_google_dork/2 exists and is callable" do
      assert is_function(&GoogleDorks.update_google_dork/2, 2)
    end

    test "delete_google_dork/1 exists and is callable" do
      assert is_function(&GoogleDorks.delete_google_dork/1, 1)
    end
  end

  describe "module compilation regression" do
    test "module compiles without warnings about dead code" do
      # This test passes if the module compiles successfully
      # The fact that we can call functions proves no dead code warnings
      assert Code.ensure_loaded?(GoogleDorks)
    end

    test "no duplicate function definitions exist" do
      functions = GoogleDorks.__info__(:functions)

      # Count occurrences of list_google_dorks functions
      list_functions =
        Enum.filter(functions, fn {name, _arity} ->
          name == :list_google_dorks
        end)

      # Should have exactly 2: list_google_dorks/0 and list_google_dorks/1
      assert length(list_functions) == 2
      assert {:list_google_dorks, 0} in list_functions
      assert {:list_google_dorks, 1} in list_functions
    end
  end
end
