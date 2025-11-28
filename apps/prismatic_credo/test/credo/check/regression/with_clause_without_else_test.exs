defmodule Credo.Check.Regression.WithClauseWithoutElseTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.WithClauseWithoutElse

  @moduletag :regression_check

  describe "with clause detection" do
    test "detects with statement with multiple clauses and no else" do
      code = """
      defmodule MyLib do
        def process_user(user_id) do
          with {:ok, user} <- get_user(user_id),
               {:ok, posts} <- get_posts(user) do
            {:ok, posts}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == "with"
    end

    test "detects with statement with 3+ clauses and no else" do
      code = """
      defmodule MyLib do
        def complex_operation(id) do
          with {:ok, user} <- get_user(id),
               {:ok, account} <- get_account(user),
               {:ok, balance} <- get_balance(account) do
            {:ok, balance}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 1
    end
  end

  describe "allowed patterns" do
    test "allows with statement with else clause" do
      code = """
      defmodule MyLib do
        def process_user(user_id) do
          with {:ok, user} <- get_user(user_id),
               {:ok, posts} <- get_posts(user) do
            {:ok, posts}
          else
            {:error, reason} -> {:error, reason}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 0
    end

    test "allows with statement with single clause (no else needed)" do
      code = """
      defmodule MyLib do
        def process_user(user_id) do
          with {:ok, user} <- get_user(user_id) do
            {:ok, user}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 0
    end

    test "allows with statement with catch-all else" do
      code = """
      defmodule MyLib do
        def process_user(user_id) do
          with {:ok, user} <- get_user(user_id),
               {:ok, posts} <- get_posts(user) do
            {:ok, posts}
          else
            error -> error
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 0
    end
  end

  describe "multiple detections" do
    test "detects multiple with statements without else" do
      code = """
      defmodule MyLib do
        def process_user(user_id) do
          with {:ok, user} <- get_user(user_id),
               {:ok, posts} <- get_posts(user) do
            {:ok, posts}
          end
        end

        def process_order(order_id) do
          with {:ok, order} <- get_order(order_id),
               {:ok, items} <- get_items(order) do
            {:ok, items}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = WithClauseWithoutElse.run(source)

      assert length(issues) == 2
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyLib do
        def process(id) do
          with {:ok, a} <- get_a(id),
               {:ok, b} <- get_b(a) do
            {:ok, b}
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      [issue] = WithClauseWithoutElse.run(source)

      assert issue.message =~ "with"
      assert issue.message =~ "else"
    end
  end
end
