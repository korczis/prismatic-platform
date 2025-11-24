defmodule Credo.Check.Regression.UndefinedModuleReferenceTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UndefinedModuleReference

  @moduletag :regression_check

  describe "AIAD.JSON detection" do
    test "detects AIAD.JSON.encode usage" do
      code = """
      defmodule MyModule do
        def encode_data(data) do
          AIAD.JSON.encode(data)
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "AIAD.JSON"
      assert List.first(issues).message =~ "Reference to undefined module AIAD.JSON"
      assert List.first(issues).message =~ "Use Jason instead"
    end

    test "detects AIAD.JSON.decode usage" do
      code = """
      defmodule MyModule do
        def decode_data(json) do
          case AIAD.JSON.decode(json) do
            {:ok, data} -> data
            _ -> nil
          end
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "AIAD.JSON"
    end

    test "detects multiple AIAD.JSON usages" do
      code = """
      defmodule MyModule do
        def process(data) do
          encoded = AIAD.JSON.encode(data)
          decoded = AIAD.JSON.decode(encoded)
          {encoded, decoded}
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 2
      assert Enum.all?(issues, &(&1.trigger == "AIAD.JSON"))
    end

    test "detects AIAD.JSON in different contexts" do
      code = """
      defmodule MyModule do
        alias AIAD.JSON, as: JSON

        def with_alias(data) do
          JSON.encode(data)
        end

        def with_full_name(data) do
          AIAD.JSON.encode(data)
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      # Should detect both the alias and the full reference
      assert length(issues) == 2
      assert Enum.all?(issues, &(&1.trigger == "AIAD.JSON"))
    end

    test "detects AIAD.JSON in function calls and pattern matching" do
      code = """
      defmodule MyModule do
        def handle_response(response) do
          case AIAD.JSON.decode(response) do
            {:ok, %{"status" => status}} ->
              AIAD.JSON.encode(%{result: status})
            _ ->
              AIAD.JSON.encode(%{error: "invalid"})
          end
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 3
    end
  end

  describe "custom undefined modules" do
    test "detects custom undefined modules" do
      code = """
      defmodule MyModule do
        def use_missing do
          CustomUndefined.function()
          AnotherMissing.call()
        end
      end
      """

      issues =
        run_check(UndefinedModuleReference, code,
          known_undefined: ["CustomUndefined", "AnotherMissing"]
        )

      assert length(issues) == 2
      triggers = Enum.map(issues, & &1.trigger) |> Enum.sort()
      assert triggers == ["AnotherMissing", "CustomUndefined"]
    end

    test "combines default and custom undefined modules" do
      code = """
      defmodule MyModule do
        def mixed_usage do
          AIAD.JSON.encode(data)  # Default undefined
          CustomMissing.call()   # Custom undefined
        end
      end
      """

      issues =
        run_check(UndefinedModuleReference, code, known_undefined: ["AIAD.JSON", "CustomMissing"])

      assert length(issues) == 2
      triggers = Enum.map(issues, & &1.trigger) |> Enum.sort()
      assert triggers == ["AIAD.JSON", "CustomMissing"]
    end

    test "respects configuration override" do
      code = """
      defmodule MyModule do
        def test_override do
          AIAD.JSON.encode(data)
          OnlyThis.call()
        end
      end
      """

      # Only check for OnlyThis, ignore AIAD.JSON
      issues = run_check(UndefinedModuleReference, code, known_undefined: ["OnlyThis"])

      assert length(issues) == 1
      assert List.first(issues).trigger == "OnlyThis"
    end
  end

  describe "valid module references" do
    test "ignores valid standard library modules" do
      code = """
      defmodule MyModule do
        def use_valid do
          Jason.encode(data)
          Enum.map(list, fn x -> x end)
          String.trim(text)
          Process.send_after(pid, msg, 1000)
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 0
    end

    test "ignores user-defined modules" do
      code = """
      defmodule MyApp.UserModule do
        def call do
          MyApp.OtherModule.function()
          SomeExternalLib.call()
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      # These won't be flagged unless explicitly in known_undefined
      assert length(issues) == 0
    end

    test "ignores local module calls" do
      code = """
      defmodule MyModule do
        def public_function do
          private_function()
          MyModule.other_function()
        end

        defp private_function, do: :ok
        def other_function, do: :ok
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "handles nested module references" do
      code = """
      defmodule MyModule do
        def nested_usage do
          case some_condition do
            true ->
              AIAD.JSON.encode(data)
            false ->
              if other_condition do
                AIAD.JSON.decode(json)
              end
          end
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 2
    end

    test "handles module references in guards" do
      code = """
      defmodule MyModule do
        def function(data) when is_binary(data) do
          AIAD.JSON.encode(data)
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 1
    end

    test "handles module references in comprehensions" do
      code = """
      defmodule MyModule do
        def process_list(items) do
          for item <- items do
            AIAD.JSON.encode(item)
          end
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      assert length(issues) == 1
    end

    test "handles complex AST structures" do
      code = """
      defmodule MyModule do
        @default_encoder AIAD.JSON

        def process(data, encoder \\\\ @default_encoder) do
          encoder.encode(data)
        end

        def batch_process(items) do
          items
          |> Enum.map(&AIAD.JSON.encode/1)
          |> Enum.join(",")
        end
      end
      """

      issues = run_check(UndefinedModuleReference, code)

      # Should find AIAD.JSON in @default_encoder and in the map function
      assert length(issues) == 2
    end
  end

  describe "message quality" do
    test "provides helpful message for AIAD.JSON" do
      code = """
      defmodule Test do
        def encode(data), do: AIAD.JSON.encode(data)
      end
      """

      [issue] = run_check(UndefinedModuleReference, code)

      assert issue.message == "Reference to undefined module AIAD.JSON. Use Jason instead"
      assert issue.trigger == "AIAD.JSON"
    end

    test "provides generic message for other undefined modules" do
      code = """
      defmodule Test do
        def call, do: SomeMissing.function()
      end
      """

      [issue] = run_check(UndefinedModuleReference, code, known_undefined: ["SomeMissing"])

      assert issue.message == "Reference to undefined module SomeMissing. Verify module exists"
      assert issue.trigger == "SomeMissing"
    end

    test "includes line number information" do
      code = """
      defmodule Test do
        def line_2, do: :ok

        def line_4_call do
          AIAD.JSON.encode(data)
        end
      end
      """

      [issue] = run_check(UndefinedModuleReference, code)

      # The line with AIAD.JSON.encode
      assert issue.line_no == 5
    end
  end
end
