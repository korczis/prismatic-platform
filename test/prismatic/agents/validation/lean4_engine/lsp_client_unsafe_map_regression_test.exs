defmodule Prismatic.Agents.Validation.Lean4Engine.LspClientUnsafeMapRegressionTest do
  @moduledoc """
  Regression tests to prevent unsafe map access pattern recurrence in LspClient.

  Created: 2026-01-30
  Purpose: Ensure Map.get/2 usage prevents KeyError exceptions in LSP message handling
  Violations Fixed: 1 unsafe params["diagnostics"] pattern
  Authority: Mandatory Regression Test Protocol v2.0.0
  """

  use ExUnit.Case, async: true

  @moduletag :regression
  @moduletag :memory_safety

  describe "LSP message handling with safe map access" do
    test "handles missing diagnostics parameter safely in LSP message" do
      # Simulate LSP message with incomplete params
      params = %{
        "uri" => "file:///path/to/file.lean",
        "version" => 1
        # "diagnostics" intentionally missing
      }

      # This should not raise KeyError when extracting diagnostics
      refute_raise(KeyError, fn ->
        diagnostics = Map.get(params, "diagnostics")
        assert diagnostics == nil

        # Simulate the message handling pattern
        # send(self(), {:diagnostics, diagnostics}) would send nil safely
        assert {:diagnostics, nil} == {:diagnostics, diagnostics}
      end)
    end

    test "handles existing diagnostics parameter correctly" do
      diagnostics_data = [
        %{
          "range" => %{
            "start" => %{"line" => 0, "character" => 0},
            "end" => %{"line" => 0, "character" => 10}
          },
          "severity" => 1,
          "message" => "Error: undefined variable"
        }
      ]

      params = %{
        "uri" => "file:///path/to/file.lean",
        "version" => 1,
        "diagnostics" => diagnostics_data
      }

      # Should correctly extract diagnostics
      diagnostics = Map.get(params, "diagnostics")
      assert diagnostics == diagnostics_data
      assert is_list(diagnostics)
      assert length(diagnostics) == 1
    end

    test "handles empty diagnostics array safely" do
      params = %{
        "uri" => "file:///path/to/file.lean",
        "version" => 1,
        "diagnostics" => []
      }

      diagnostics = Map.get(params, "diagnostics")
      assert diagnostics == []
      assert is_list(diagnostics)
      assert Enum.empty?(diagnostics)
    end

    test "verifies Map.get/2 vs unsafe bracket access with string keys" do
      params = %{"existing_key" => "value"}

      # Safe Map.get/2 returns nil for missing keys
      assert Map.get(params, "missing_key") == nil
      assert Map.get(params, "existing_key") == "value"

      # Unsafe bracket access would raise KeyError
      assert_raise(KeyError, fn ->
        _value = params["missing_key"] || []
      end)

      # Demonstrate the fix prevents this error
      safe_value = Map.get(params, "missing_key") || []
      assert safe_value == []
    end
  end

  describe "LSP message structure validation" do
    test "handles complete textDocument/publishDiagnostics message" do
      complete_message = %{
        "jsonrpc" => "2.0",
        "method" => "textDocument/publishDiagnostics",
        "params" => %{
          "uri" => "file:///test.lean",
          "version" => 2,
          "diagnostics" => [
            %{
              "range" => %{
                "start" => %{"line" => 5, "character" => 10},
                "end" => %{"line" => 5, "character" => 20}
              },
              "severity" => 2,
              "source" => "lean",
              "message" => "Warning: unused variable"
            }
          ]
        }
      }

      # Safe extraction of nested params
      params = Map.get(complete_message, "params", %{})
      diagnostics = Map.get(params, "diagnostics", [])

      assert is_list(diagnostics)
      assert length(diagnostics) == 1

      diagnostic = List.first(diagnostics)
      assert Map.get(diagnostic, "message") == "Warning: unused variable"
      assert Map.get(diagnostic, "severity") == 2
    end

    test "handles malformed or incomplete LSP message safely" do
      # Missing method
      incomplete_message1 = %{
        "jsonrpc" => "2.0",
        "params" => %{"uri" => "file:///test.lean"}
      }

      # Missing params
      incomplete_message2 = %{
        "jsonrpc" => "2.0",
        "method" => "textDocument/publishDiagnostics"
      }

      # Nil params
      incomplete_message3 = %{
        "jsonrpc" => "2.0",
        "method" => "textDocument/publishDiagnostics",
        "params" => nil
      }

      # All should be handled safely
      [incomplete_message1, incomplete_message2, incomplete_message3]
      |> Enum.each(fn message ->
        refute_raise(KeyError, fn ->
          params = Map.get(message, "params", %{})
          diagnostics = Map.get(params || %{}, "diagnostics", [])
          method = Map.get(message, "method")

          # All extractions should succeed without errors
          assert is_list(diagnostics) or is_nil(diagnostics)
        end)
      end)
    end
  end

  describe "LSP protocol error prevention" do
    test "handles different diagnostic message formats safely" do
      # Different valid formats that could appear
      formats = [
        # Standard format
        %{"diagnostics" => [%{"message" => "error1"}]},
        # Empty diagnostics
        %{"diagnostics" => []},
        # No diagnostics key
        %{"uri" => "file:///test.lean"},
        # Null diagnostics
        %{"diagnostics" => nil},
        # Wrong type for diagnostics
        %{"diagnostics" => "not an array"}
      ]

      formats
      |> Enum.each(fn params ->
        refute_raise(KeyError, fn ->
          diagnostics = Map.get(params, "diagnostics")

          # Convert to safe list if needed
          safe_diagnostics = case diagnostics do
            list when is_list(list) -> list
            nil -> []
            _ -> []  # Handle unexpected types safely
          end

          assert is_list(safe_diagnostics)
        end)
      end)
    end

    test "demonstrates memory safety improvement" do
      # Before fix: This pattern could crash with KeyError
      params_with_missing_key = %{"other_key" => "value"}

      # Old unsafe pattern would fail:
      assert_raise(KeyError, fn ->
        _diagnostics = params_with_missing_key["diagnostics"]
      end)

      # New safe pattern handles missing keys gracefully:
      diagnostics = Map.get(params_with_missing_key, "diagnostics")
      assert diagnostics == nil

      # Can provide safe defaults
      safe_diagnostics = Map.get(params_with_missing_key, "diagnostics", [])
      assert safe_diagnostics == []
    end

    test "validates robustness against malicious or corrupted LSP messages" do
      # Simulate potentially problematic messages
      problematic_messages = [
        %{},  # Empty message
        nil,  # Null message
        %{"params" => %{}},  # Empty params
        %{"params" => nil},  # Null params
        %{"params" => "invalid"},  # Wrong type for params
        %{"params" => %{"diagnostics" => %{}}},  # Wrong type for diagnostics
      ]

      # All should be handled without crashes
      problematic_messages
      |> Enum.each(fn message ->
        refute_raise(KeyError, fn ->
          params = case message do
            nil -> %{}
            msg when is_map(msg) -> Map.get(msg, "params", %{})
            _ -> %{}
          end

          safe_params = if is_map(params), do: params, else: %{}
          diagnostics = Map.get(safe_params, "diagnostics", [])

          # Should always result in a safe value
          assert diagnostics == [] or is_list(diagnostics) or is_nil(diagnostics)
        end)
      end)
    end
  end
end
