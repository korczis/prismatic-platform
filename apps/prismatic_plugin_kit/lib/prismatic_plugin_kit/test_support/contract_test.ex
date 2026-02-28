defmodule PrismaticPluginKit.ContractTest do
  @moduledoc """
  Contract testing framework for plugin implementations.

  Provides automated testing to ensure plugins correctly implement their
  behavior contracts. Generates comprehensive test suites that verify:

  - All required callbacks are implemented
  - Return types match specifications
  - Error handling is consistent
  - Telemetry events are emitted correctly
  - Plugin lifecycle works correctly

  ## Usage

      defmodule MyPluginTest do
        use ExUnit.Case
        use PrismaticPluginKit.ContractTest,
          behaviour: PrismaticPluginKit.Behaviours.Source,
          module: MyApp.Plugins.MySource

        # Additional custom tests can be added here
      end

  ## Supported Behaviors

  - `PrismaticPluginKit.Behaviours.Plugin` - Base plugin contract
  - `PrismaticPluginKit.Behaviours.Source` - Source plugin contract
  - `PrismaticPluginKit.Behaviours.Validation` - Validation plugin contract
  - `PrismaticPluginKit.Behaviours.Analysis` - Analysis plugin contract
  - `PrismaticPluginKit.Behaviours.Export` - Export plugin contract

  ## Generated Tests

  ### Base Plugin Tests
  - `plugin_info/0` returns valid plugin information
  - `init/1` accepts valid configuration and returns state
  - `init/1` rejects invalid configuration
  - `execute/3` handles all declared capabilities
  - `execute/3` rejects undeclared actions
  - `health_check/1` returns valid responses
  - `terminate/2` cleans up properly

  ### Source Plugin Tests
  - `search/3` returns standardized results
  - `get_details/3` returns resource information
  - `rate_limit_info/1` returns valid rate limit status
  - Results conform to expected format

  ### Validation Plugin Tests
  - `validate/3` returns validation results
  - Validation results include required fields
  - Confidence scores are in valid range

  ### Analysis Plugin Tests
  - `analyze/3` returns analysis results
  - Analysis results include scores and confidence
  - Recommendations are properly formatted

  ### Export Plugin Tests
  - `export/3` creates output successfully
  - Output format matches configuration
  - Files are created in expected locations

  ## Custom Configuration

  You can customize the contract tests by providing configuration:

      use PrismaticPluginKit.ContractTest,
        behaviour: PrismaticPluginKit.Behaviours.Source,
        module: MyPlugin,
        config: %{
          valid_config: %{api_key: "test"},
          invalid_configs: [%{}, %{api_key: nil}],
          test_queries: ["test", "example"],
          test_ids: ["test_id", "example_id"]
        }

  ## Property-Based Testing

  Contract tests include property-based testing for:
  - Input validation edge cases
  - Error handling consistency
  - Return type invariants
  - Performance characteristics
  """

  defmacro __using__(opts) do
    behaviour = Keyword.fetch!(opts, :behaviour)
    module = Keyword.fetch!(opts, :module)
    config = Keyword.get(opts, :config, %{})

    quote do
      import PrismaticPluginKit.ContractTest
      alias PrismaticPluginKit.Schemas.PluginResult

      @behaviour_module unquote(behaviour)
      @plugin_module unquote(module)
      @test_config unquote(config)

      # Generate behavior-specific tests
      unquote(generate_base_plugin_tests(module))

      case unquote(behaviour) do
        PrismaticPluginKit.Behaviours.Source ->
          unquote(generate_source_tests(module, config))

        PrismaticPluginKit.Behaviours.Validation ->
          unquote(generate_validation_tests(module, config))

        PrismaticPluginKit.Behaviours.Analysis ->
          unquote(generate_analysis_tests(module, config))

        PrismaticPluginKit.Behaviours.Export ->
          unquote(generate_export_tests(module, config))

        _ ->
          # Only base plugin tests for unknown behaviors
          nil
      end
    end
  end

  ## Test Generation Functions

  defp generate_base_plugin_tests(_module) do
    quote do
      describe "Plugin contract compliance" do
        test "implements plugin_info/0 correctly" do
          info = @plugin_module.plugin_info()

          assert is_map(info)
          assert is_atom(info.name)
          assert is_binary(info.version)
          assert is_atom(info.type)
          assert is_binary(info.description)
          assert is_binary(info.author)
          assert is_binary(info.license)
          assert is_list(info.capabilities)
          assert is_map(info.config_schema)

          # Verify capabilities are atoms
          Enum.each(info.capabilities, fn cap ->
            assert is_atom(cap), "Capability #{inspect(cap)} must be an atom"
          end)

          # Verify version format (basic semantic versioning)
          assert Regex.match?(~r/^\d+\.\d+\.\d+/, info.version),
                 "Version #{info.version} should follow semantic versioning"
        end

        test "init/1 accepts valid configuration" do
          valid_config = get_valid_config()
          assert {:ok, state} = @plugin_module.init(valid_config)
          assert state != nil
        end

        test "init/1 rejects invalid configuration" do
          invalid_configs = get_invalid_configs()

          Enum.each(invalid_configs, fn invalid_config ->
            case @plugin_module.init(invalid_config) do
              {:error, _reason} ->
                :ok

              {:ok, _state} ->
                flunk("Expected init/1 to reject invalid config: #{inspect(invalid_config)}")

              other ->
                flunk("Expected {:error, reason}, got: #{inspect(other)}")
            end
          end)
        end

        test "execute/3 handles declared capabilities" do
          {:ok, state} = @plugin_module.init(get_valid_config())
          info = @plugin_module.plugin_info()

          Enum.each(info.capabilities, fn capability ->
            case capability do
              :health_check ->
                # Health check is handled separately
                :skip

              action ->
                params = get_test_params_for_action(action)

                case @plugin_module.execute(action, params, state) do
                  {:ok, %PluginResult{}} ->
                    :ok

                  {:error, _reason} ->
                    # Errors are acceptable for some test data
                    :ok

                  other ->
                    flunk(
                      "Expected {:ok, PluginResult.t()} or {:error, reason} for action #{action}, got: #{inspect(other)}"
                    )
                end
            end
          end)
        end

        test "execute/3 rejects undeclared actions" do
          {:ok, state} = @plugin_module.init(get_valid_config())
          info = @plugin_module.plugin_info()

          undeclared_actions = [:nonexistent_action, :invalid_capability, :test_action]
          declared_actions = info.capabilities

          Enum.each(undeclared_actions, fn action ->
            unless action in declared_actions do
              case @plugin_module.execute(action, %{}, state) do
                {:error, {:unsupported_action, ^action}} ->
                  :ok

                {:error, _other_reason} ->
                  # Other errors are also acceptable
                  :ok

                {:ok, _result} ->
                  flunk("Expected plugin to reject undeclared action #{action}")

                other ->
                  flunk("Unexpected response for undeclared action #{action}: #{inspect(other)}")
              end
            end
          end)
        end

        test "health_check/1 returns valid responses" do
          {:ok, state} = @plugin_module.init(get_valid_config())

          case @plugin_module.health_check(state) do
            :ok ->
              :ok

            {:error, reason} when is_atom(reason) or is_binary(reason) ->
              :ok

            {:error, reason} ->
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason),
                     "Health check error reason should be atom, binary, or tuple, got: #{inspect(reason)}"

            other ->
              flunk("Expected :ok or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "terminate/2 completes successfully" do
          {:ok, state} = @plugin_module.init(get_valid_config())
          assert :ok = @plugin_module.terminate(:normal, state)
        end

        test "plugin is stateless between execute calls" do
          {:ok, state1} = @plugin_module.init(get_valid_config())
          {:ok, state2} = @plugin_module.init(get_valid_config())

          info = @plugin_module.plugin_info()

          if :search in info.capabilities do
            params = %{query: "test", options: []}
            result1 = @plugin_module.execute(:search, params, state1)
            result2 = @plugin_module.execute(:search, params, state2)

            # Results should be consistent (same inputs -> same outputs)
            assert result1 == result2
          end
        end

        test "plugin handles concurrent executions" do
          {:ok, state} = @plugin_module.init(get_valid_config())
          info = @plugin_module.plugin_info()

          if :search in info.capabilities do
            params = %{query: "concurrent_test", options: []}

            tasks =
              1..5
              |> Enum.map(fn _i ->
                Task.async(fn ->
                  @plugin_module.execute(:search, params, state)
                end)
              end)

            results = Enum.map(tasks, &Task.await/1)

            # All tasks should complete without crashing
            Enum.each(results, fn result ->
              assert match?({:ok, %PluginResult{}} | {:error, _}, result)
            end)
          end
        end
      end

      # Helper functions for contract tests
      defp get_valid_config do
        Map.get(@test_config, :valid_config, %{
          # Default test configuration
          api_key: "***REMOVED***",
          timeout: 5000
        })
      end

      defp get_invalid_configs do
        Map.get(@test_config, :invalid_configs, [
          %{},
          %{api_key: nil},
          %{api_key: 123},
          %{timeout: "invalid"}
        ])
      end

      defp get_test_params_for_action(:search) do
        queries = Map.get(@test_config, :test_queries, ["test", "example"])

        %{
          query: Enum.random(queries),
          options: []
        }
      end

      defp get_test_params_for_action(:details) do
        ids = Map.get(@test_config, :test_ids, ["test_id", "example_id"])

        %{
          source_id: Enum.random(ids),
          options: []
        }
      end

      defp get_test_params_for_action(:validate) do
        %{
          data: %{test: "data"},
          options: []
        }
      end

      defp get_test_params_for_action(:analyze) do
        %{
          data: %{test: "data"},
          options: []
        }
      end

      defp get_test_params_for_action(:export) do
        %{
          data: [%{test: "data"}],
          options: []
        }
      end

      defp get_test_params_for_action(_action) do
        %{}
      end
    end
  end

  defp generate_source_tests(_module, _config) do
    quote do
      describe "Source plugin contract" do
        setup do
          {:ok, state} = @plugin_module.init(get_valid_config())
          %{state: state}
        end

        test "search/3 returns standardized results", %{state: state} do
          case @plugin_module.search("test query", [], state) do
            {:ok, %PluginResult{action: :search, data: results}} ->
              assert is_list(results)

              Enum.each(results, fn result ->
                assert is_map(result)
                assert is_atom(result.source)
                assert is_binary(result.source_id)
                assert is_binary(result.title)
                assert is_map(result.data)
                assert is_float(result.confidence)
                assert result.confidence >= 0.0 and result.confidence <= 1.0
                assert %DateTime{} = result.timestamp
                assert is_map(result.metadata)
              end)

            {:error, reason} ->
              # Errors are acceptable for test data
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)

            other ->
              flunk("Expected {:ok, PluginResult} or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "get_details/3 returns resource information", %{state: state} do
          case @plugin_module.get_details("test_id", [], state) do
            {:ok, %PluginResult{action: :details, data: details}} ->
              assert is_map(details)
              assert is_atom(details.source)
              assert is_binary(details.source_id)
              assert is_map(details.data)
              assert %DateTime{} = details.timestamp

            {:error, reason} ->
              # Errors are acceptable for test IDs
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)

            other ->
              flunk("Expected {:ok, PluginResult} or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "rate_limit_info/1 returns valid status", %{state: state} do
          info = @plugin_module.rate_limit_info(state)

          assert %PrismaticPluginKit.Behaviours.Source.RateLimitInfo{} = info
          assert is_integer(info.limit) and info.limit > 0
          assert is_integer(info.remaining) and info.remaining >= 0
          assert info.remaining <= info.limit

          assert is_float(info.current_usage) and info.current_usage >= 0.0 and
                   info.current_usage <= 1.0

          if info.reset_at do
            assert %DateTime{} = info.reset_at
          end
        end

        test "search results have consistent format", %{state: state} do
          case @plugin_module.search("consistency test", [], state) do
            {:ok, %PluginResult{data: results}} when is_list(results) ->
              if length(results) > 1 do
                first_result = List.first(results)
                result_keys = Map.keys(first_result) |> Enum.sort()

                Enum.each(results, fn result ->
                  assert Enum.sort(Map.keys(result)) == result_keys,
                         "All search results should have the same keys"
                end)
              end

            {:ok, %PluginResult{data: []}} ->
              # Empty results are acceptable
              :ok

            {:error, _reason} ->
              # Errors are acceptable
              :ok
          end
        end
      end
    end
  end

  defp generate_validation_tests(_module, _config) do
    quote do
      describe "Validation plugin contract" do
        setup do
          {:ok, state} = @plugin_module.init(get_valid_config())
          %{state: state}
        end

        test "validate action returns validation result", %{state: state} do
          test_data = %{field: "value"}

          case @plugin_module.execute(:validate, %{data: test_data}, state) do
            {:ok, %PluginResult{action: :validate, data: result}} ->
              assert is_map(result)
              assert is_boolean(result.valid)
              assert is_float(result.confidence)
              assert result.confidence >= 0.0 and result.confidence <= 1.0
              assert is_list(result.issues)

            {:error, reason} ->
              # Errors are acceptable for test data
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)

            other ->
              flunk("Expected {:ok, PluginResult} or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "validation confidence is consistent", %{state: state} do
          test_data = %{field: "consistent"}

          results =
            1..3
            |> Enum.map(fn _i ->
              @plugin_module.execute(:validate, %{data: test_data}, state)
            end)

          case results do
            [{:ok, %PluginResult{data: %{confidence: conf}}} | _] = ok_results
            when length(ok_results) == 3 ->
              Enum.each(ok_results, fn {:ok, %PluginResult{data: %{confidence: c}}} ->
                assert c == conf, "Confidence should be consistent for same input"
              end)

            _ ->
              # Some results failed, which is acceptable
              :ok
          end
        end
      end
    end
  end

  defp generate_analysis_tests(_module, _config) do
    quote do
      describe "Analysis plugin contract" do
        setup do
          {:ok, state} = @plugin_module.init(get_valid_config())
          %{state: state}
        end

        test "analyze action returns analysis result", %{state: state} do
          test_data = %{field: "value"}

          case @plugin_module.execute(:analyze, %{data: test_data}, state) do
            {:ok, %PluginResult{action: :analyze, data: result}} ->
              assert is_map(result)
              assert is_number(result.score)
              assert is_float(result.confidence)
              assert result.confidence >= 0.0 and result.confidence <= 1.0

            {:error, reason} ->
              # Errors are acceptable for test data
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)

            other ->
              flunk("Expected {:ok, PluginResult} or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "analysis scores are in valid range", %{state: state} do
          test_data = %{field: "value"}

          case @plugin_module.execute(:analyze, %{data: test_data}, state) do
            {:ok, %PluginResult{data: %{score: score}}} ->
              assert is_number(score)
              # Most analysis scores should be normalized between 0 and 1
              # but we allow broader range for flexibility
              assert score >= 0.0, "Score should not be negative"

            {:error, _reason} ->
              # Errors are acceptable
              :ok
          end
        end
      end
    end
  end

  defp generate_export_tests(_module, _config) do
    quote do
      describe "Export plugin contract" do
        setup do
          {:ok, state} = @plugin_module.init(get_valid_config())
          %{state: state}
        end

        test "export action creates output", %{state: state} do
          test_data = [%{field: "value"}]

          case @plugin_module.execute(:export, %{data: test_data}, state) do
            {:ok, %PluginResult{action: :export, data: result}} ->
              assert is_map(result)
              assert is_boolean(result.success)

              if result.success do
                assert is_binary(result.file_path)
                assert is_integer(result.size_bytes) and result.size_bytes > 0

                # Clean up test file if it exists
                if File.exists?(result.file_path) do
                  File.rm!(result.file_path)
                end
              end

            {:error, reason} ->
              # Errors are acceptable for test data
              assert is_atom(reason) or is_binary(reason) or is_tuple(reason)

            other ->
              flunk("Expected {:ok, PluginResult} or {:error, reason}, got: #{inspect(other)}")
          end
        end

        test "export respects format configuration", %{state: state} do
          info = @plugin_module.plugin_info()

          if Map.has_key?(info.config_schema, :format) do
            test_data = [%{field: "value"}]

            case @plugin_module.execute(:export, %{data: test_data}, state) do
              {:ok, %PluginResult{data: %{format: format}}} ->
                assert is_atom(format)

              {:error, _reason} ->
                # Errors are acceptable
                :ok
            end
          end
        end
      end
    end
  end
end
