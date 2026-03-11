defmodule PrismaticPluginKit.Generator.PluginTemplate do
  @moduledoc """
  Template generator for plugin modules, tests, and examples.

  Generates complete plugin implementations based on type-specific templates
  with proper behavior implementations, documentation, and example usage.
  """

  alias PrismaticPluginKit.Generator.ModuleNaming

  @type plugin_config :: %{
          plugin_name: String.t(),
          type: atom(),
          app_name: atom(),
          module_name: String.t(),
          author: String.t(),
          license: String.t(),
          timestamp: DateTime.t()
        }

  @doc """
  Generate the main plugin module code.
  """
  @spec generate_plugin_module(plugin_config()) :: String.t()
  def generate_plugin_module(config) do
    case config.type do
      :source -> generate_source_plugin(config)
      :validation -> generate_validation_plugin(config)
      :analysis -> generate_analysis_plugin(config)
      :export -> generate_export_plugin(config)
    end
  end

  @doc """
  Generate plugin test module with contract testing.
  """
  @spec generate_test_module(plugin_config()) :: String.t()
  def generate_test_module(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    defmodule #{config.module_name}Test do
      use ExUnit.Case, async: true
      use PrismaticPluginKit.ContractTest,
        behaviour: PrismaticPluginKit.Behaviours.#{String.capitalize(to_string(config.type))},
        module: #{config.module_name}

      alias #{config.module_name}
      alias PrismaticPluginKit.Schemas.PluginResult

      describe "plugin_info/0" do
        test "returns valid plugin information" do
          info = #{config.module_name}.plugin_info()

          assert info.name == :#{plugin_atom}
          assert info.type == :#{config.type}
          assert is_binary(info.version)
          assert is_binary(info.description)
          assert is_list(info.capabilities)
          assert is_map(info.config_schema)
        end
      end

      describe "init/1" do
        test "initializes with valid configuration" do
          config = valid_test_config()
          assert {:ok, _state} = #{config.module_name}.init(config)
        end

        test "fails with invalid configuration" do
          invalid_config = %{}
          assert {:error, _reason} = #{config.module_name}.init(invalid_config)
        end
      end

      describe "#{test_action_name(config.type)}" do
        setup do
          config = valid_test_config()
          {:ok, state} = #{config.module_name}.init(config)
          %{state: state}
        end

        #{generate_type_specific_tests(config)}
      end

      describe "health_check/1" do
        test "returns ok for healthy plugin", %{state: state} do
          # Configure test dependencies for isolated verification
          assert :ok = #{config.module_name}.health_check(state)
        end
      end

      describe "terminate/2" do
        test "cleans up resources properly", %{state: state} do
          assert :ok = #{config.module_name}.terminate(:normal, state)
        end
      end

      ## Test Helpers

      defp valid_test_config do
        %{
          #{generate_test_config(config)}
        }
      end
    end
    """
  end

  @doc """
  Generate plugin example/demonstration code.
  """
  @spec generate_example_module(plugin_config()) :: String.t()
  def generate_example_module(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    # #{config.plugin_name} Plugin Example
    # Generated on #{DateTime.to_string(config.timestamp)}
    # Author: #{config.author}
    # License: #{config.license}

    # This example demonstrates how to use the #{config.plugin_name} plugin
    # Plugin type: #{config.type}
    # Module: #{config.module_name}

    alias PrismaticPluginKit
    alias #{config.module_name}

    # 1. Register the plugin
    config = %{
      #{generate_example_config(config)}
    }

    {:ok, :#{plugin_atom}} = PrismaticPluginKit.register_plugin(#{config.module_name}, config)

    # 2. Execute plugin actions
    #{generate_example_usage(config)}

    # 3. Check plugin status
    {:ok, status} = PrismaticPluginKit.plugin_status(:#{plugin_atom})
    IO.puts("Plugin status: \#{status.status}")

    # 4. Unregister when done
    :ok = PrismaticPluginKit.unregister_plugin(:#{plugin_atom})

    IO.puts("Example completed successfully!")
    """
  end

  ## Type-specific Plugin Generators

  defp generate_source_plugin(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    defmodule #{config.module_name} do
      @moduledoc \"\"\"
      #{config.plugin_name} - #{config.type} plugin for Prismatic Platform.

      #{generate_plugin_description(config)}

      Generated on #{DateTime.to_string(config.timestamp)} by #{config.author}
      License: #{config.license}
      \"\"\"

      @behaviour PrismaticPluginKit.Behaviours.Source

      alias PrismaticPluginKit.Behaviours.Source
      alias PrismaticPluginKit.Schemas.PluginResult

      require Logger

      @impl Source
      def plugin_info do
        %{
          name: :#{plugin_atom},
          version: "1.0.0",
          type: :source,
          description: "#{config.plugin_name} data source plugin",
          author: "#{config.author}",
          license: "#{config.license}",
          capabilities: [:search, :details, :health_check],
          config_schema: %{
            # IMPLEMENTATION: Replace with your API configuration requirements
            api_key: {:string, required: true},
            base_url: {:string, default: "https://api.example.com"},
            timeout: {:integer, default: 30_000, min: 1000, max: 60_000},
            retry_attempts: {:integer, default: 3, min: 0, max: 5}
          }
        }
      end

      @impl Source
      def init(config) do
        # IMPLEMENTATION: Add your plugin initialization logic here
        api_key = Map.fetch!(config, :api_key)
        base_url = Map.get(config, :base_url, "https://api.example.com")
        timeout = Map.get(config, :timeout, 30_000)
        retry_attempts = Map.get(config, :retry_attempts, 3)

        # Validate API key or connection here
        state = %{
          api_key: api_key,
          base_url: base_url,
          timeout: timeout,
          retry_attempts: retry_attempts
        }

        Logger.info("#{config.plugin_name} plugin initialized")
        {:ok, state}
      end

      @impl Source
      def search(query, options, state) do
        # IMPLEMENTATION: Replace with your search API integration
        Logger.debug("Searching for: \#{query} with options: \#{inspect(options)}")

        try do
          # Example implementation - replace with your API calls
          results = perform_search(query, options, state)

          formatted_results = Enum.map(results, fn result ->
            %{
              source: :#{plugin_atom},
              source_id: result[:id] || generate_id(),
              title: result[:title] || "Untitled",
              url: Map.get(result, :url),
              data: result,
              confidence: Map.get(result, :confidence, 1.0),
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              metadata: %{
                search_query: query,
                search_options: options
              }
            }
          end)

          result = PluginResult.new(
            action: :search,
            data: formatted_results,
            metadata: %{
              query: query,
              count: length(formatted_results),
              source: :#{plugin_atom}
            }
          )

          {:ok, result}
        rescue
          error ->
            Logger.error("Search failed: \#{inspect(error)}")
            {:error, :search_failed}
        end
      end

      @impl Source
      def get_details(source_id, options, state) do
        # IMPLEMENTATION: Replace with your details API integration
        Logger.debug("Getting details for: \#{source_id} with options: \#{inspect(options)}")

        try do
          # Example implementation - replace with your API calls
          details = fetch_details(source_id, options, state)

          result_data = %{
            source: :#{plugin_atom},
            source_id: source_id,
            data: details,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{retrieved_at: DateTime.utc_now()}
          }

          result = PluginResult.new(
            action: :details,
            data: result_data,
            metadata: %{source_id: source_id, source: :#{plugin_atom}}
          )

          {:ok, result}
        rescue
          error ->
            Logger.error("Details fetch failed: \#{inspect(error)}")
            {:error, :resource_not_found}
        end
      end

      @impl Source
      def rate_limit_info(state) do
        # IMPLEMENTATION: Replace with your API rate limit status
        # Return current rate limit status from your API
        %Source.RateLimitInfo{
          limit: 100,
          remaining: 95,  # Get from API or state
          reset_at: DateTime.add(DateTime.utc_now(), 3600),  # 1 hour from now
          current_usage: 0.05
        }
      end

      @impl PrismaticPluginKit.Behaviours.Plugin
      def execute(action, params, state) do
        case action do
          :search ->
            search(params[:query], params[:options] || [], state)

          :details ->
            get_details(params[:source_id], params[:options] || [], state)

          _ ->
            {:error, {:unsupported_action, action}}
        end
      end

      @impl PrismaticPluginKit.Behaviours.Plugin
      def health_check(state) do
        # IMPLEMENTATION: Replace with your API health verification
        try do
          # Example: ping your API endpoint
          case perform_health_check(state) do
            :ok -> :ok
            _ -> {:error, :api_unavailable}
          end
        rescue
          _ -> {:error, :api_unavailable}
        end
      end

      @impl PrismaticPluginKit.Behaviours.Plugin
      def terminate(_reason, _state) do
        # IMPLEMENTATION: Add cleanup logic for your resources
        Logger.info("#{config.plugin_name} plugin terminated")
        :ok
      end

      ## Private Implementation Functions

      defp perform_search(query, options, state) do
        # IMPLEMENTATION: Replace with your search algorithm
        # This is a placeholder - replace with your API integration
        limit = Keyword.get(options, :limit, 10)

        # Example mock results
        1..limit
        |> Enum.map(fn i ->
          %{
            id: "result_\#{i}",
            title: "Sample Result \#{i} for '\#{query}'",
            url: "\#{state.base_url}/resource/\#{i}",
            confidence: 0.8 + (:rand.uniform() * 0.2)
          }
        end)
      end

      defp fetch_details(source_id, _options, state) do
        # IMPLEMENTATION: Replace with your details retrieval logic
        # This is a placeholder - replace with your API integration
        %{
          id: source_id,
          title: "Detailed information for \#{source_id}",
          description: "This would contain detailed information from your data source",
          url: "\#{state.base_url}/resource/\#{source_id}",
          retrieved_at: DateTime.utc_now(),
          additional_data: %{
            # Add source-specific fields here
          }
        }
      end

      defp perform_health_check(state) do
        # IMPLEMENTATION: Replace with your health verification logic
        # Example: HTTP GET to a health endpoint
        # For now, just return :ok
        :ok
      end

      defp generate_id do
        :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
      end
    end
    """
  end

  defp generate_validation_plugin(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    defmodule #{config.module_name} do
      @moduledoc \"\"\"
      #{config.plugin_name} - validation plugin for Prismatic Platform.

      #{generate_plugin_description(config)}

      Generated on #{DateTime.to_string(config.timestamp)} by #{config.author}
      License: #{config.license}
      \"\"\"

      @behaviour PrismaticPluginKit.Behaviours.Plugin

      alias PrismaticPluginKit.Schemas.PluginResult

      require Logger

      @impl true
      def plugin_info do
        %{
          name: :#{plugin_atom},
          version: "1.0.0",
          type: :validation,
          description: "#{config.plugin_name} validation plugin",
          author: "#{config.author}",
          license: "#{config.license}",
          capabilities: [:validate, :health_check],
          config_schema: %{
            # IMPLEMENTATION: Replace with your validation parameters
            strict_mode: {:boolean, default: false},
            timeout: {:integer, default: 5_000, min: 1000, max: 30_000}
          }
        }
      end

      @impl true
      def init(config) do
        # IMPLEMENTATION: Add validation plugin initialization logic here
        strict_mode = Map.get(config, :strict_mode, false)
        timeout = Map.get(config, :timeout, 5_000)

        state = %{
          strict_mode: strict_mode,
          timeout: timeout
        }

        Logger.info("#{config.plugin_name} validation plugin initialized")
        {:ok, state}
      end

      @impl true
      def execute(:validate, params, state) do
        # IMPLEMENTATION: Replace with your validation algorithms
        data = Map.get(params, :data)
        options = params[:options] || []

        try do
          validation_result = perform_validation(data, options, state)

          result = PluginResult.new(
            action: :validate,
            data: validation_result,
            metadata: %{
              validated_at: DateTime.utc_now(),
              validator: :#{plugin_atom}
            }
          )

          {:ok, result}
        rescue
          error ->
            Logger.error("Validation failed: \#{inspect(error)}")
            {:error, :validation_failed}
        end
      end

      @impl true
      def execute(action, _params, _state) do
        {:error, {:unsupported_action, action}}
      end

      @impl true
      def health_check(_state) do
        # IMPLEMENTATION: Replace with validation system health check
        :ok
      end

      @impl true
      def terminate(_reason, _state) do
        Logger.info("#{config.plugin_name} validation plugin terminated")
        :ok
      end

      ## Private Implementation Functions

      defp perform_validation(data, options, state) do
        # IMPLEMENTATION: Replace with your validation rules and checks
        # This is a placeholder - replace with your validation rules
        issues = []
        confidence = 1.0

        %{
          valid: length(issues) == 0,
          confidence: confidence,
          issues: issues,
          data: data,
          validation_rules_applied: get_applied_rules(options, state)
        }
      end

      defp get_applied_rules(_options, _state) do
        # IMPLEMENTATION: Replace with your validation rules tracking
        ["placeholder_rule"]
      end
    end
    """
  end

  defp generate_analysis_plugin(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    defmodule #{config.module_name} do
      @moduledoc \"\"\"
      #{config.plugin_name} - analysis plugin for Prismatic Platform.

      #{generate_plugin_description(config)}

      Generated on #{DateTime.to_string(config.timestamp)} by #{config.author}
      License: #{config.license}
      \"\"\"

      @behaviour PrismaticPluginKit.Behaviours.Plugin

      alias PrismaticPluginKit.Schemas.PluginResult

      require Logger

      @impl true
      def plugin_info do
        %{
          name: :#{plugin_atom},
          version: "1.0.0",
          type: :analysis,
          description: "#{config.plugin_name} analysis plugin",
          author: "#{config.author}",
          license: "#{config.license}",
          capabilities: [:analyze, :health_check],
          config_schema: %{
            # IMPLEMENTATION: Replace with your analysis algorithm settings
            algorithm: {:atom, default: :default, in: [:default, :advanced]},
            confidence_threshold: {:float, default: 0.7, min: 0.0, max: 1.0}
          }
        }
      end

      @impl true
      def init(config) do
        # IMPLEMENTATION: Add analysis plugin initialization logic here
        algorithm = Map.get(config, :algorithm, :default)
        confidence_threshold = Map.get(config, :confidence_threshold, 0.7)

        state = %{
          algorithm: algorithm,
          confidence_threshold: confidence_threshold
        }

        Logger.info("#{config.plugin_name} analysis plugin initialized")
        {:ok, state}
      end

      @impl true
      def execute(:analyze, params, state) do
        # IMPLEMENTATION: Replace with your analysis algorithms
        data = Map.get(params, :data)
        options = params[:options] || []

        try do
          analysis_result = perform_analysis(data, options, state)

          result = PluginResult.new(
            action: :analyze,
            data: analysis_result,
            metadata: %{
              analyzed_at: DateTime.utc_now(),
              analyzer: :#{plugin_atom}
            }
          )

          {:ok, result}
        rescue
          error ->
            Logger.error("Analysis failed: \#{inspect(error)}")
            {:error, :analysis_failed}
        end
      end

      @impl true
      def execute(action, _params, _state) do
        {:error, {:unsupported_action, action}}
      end

      @impl true
      def health_check(_state) do
        # IMPLEMENTATION: Replace with analysis system health check
        :ok
      end

      @impl true
      def terminate(_reason, _state) do
        Logger.info("#{config.plugin_name} analysis plugin terminated")
        :ok
      end

      ## Private Implementation Functions

      defp perform_analysis(data, options, state) do
        # IMPLEMENTATION: Replace with your analysis processing
        # This is a placeholder - replace with your analysis algorithms
        score = calculate_score(data, state)
        confidence = calculate_confidence(data, state)

        %{
          score: score,
          confidence: confidence,
          algorithm_used: state.algorithm,
          findings: get_findings(data, state),
          recommendations: get_recommendations(data, score, state)
        }
      end

      defp calculate_score(_data, _state) do
        # IMPLEMENTATION: Replace with your scoring algorithm
        :rand.uniform()
      end

      defp calculate_confidence(_data, state) do
        # IMPLEMENTATION: Replace with your confidence metrics
        max(state.confidence_threshold, :rand.uniform())
      end

      defp get_findings(_data, _state) do
        # IMPLEMENTATION: Replace with your findings extraction logic
        []
      end

      defp get_recommendations(_data, _score, _state) do
        # IMPLEMENTATION: Replace with your recommendation engine
        []
      end
    end
    """
  end

  defp generate_export_plugin(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    """
    defmodule #{config.module_name} do
      @moduledoc \"\"\"
      #{config.plugin_name} - export plugin for Prismatic Platform.

      #{generate_plugin_description(config)}

      Generated on #{DateTime.to_string(config.timestamp)} by #{config.author}
      License: #{config.license}
      \"\"\"

      @behaviour PrismaticPluginKit.Behaviours.Plugin

      alias PrismaticPluginKit.Schemas.PluginResult

      require Logger

      @impl true
      def plugin_info do
        %{
          name: :#{plugin_atom},
          version: "1.0.0",
          type: :export,
          description: "#{config.plugin_name} export plugin",
          author: "#{config.author}",
          license: "#{config.license}",
          capabilities: [:export, :health_check],
          config_schema: %{
            # IMPLEMENTATION: Replace with your export format options
            format: {:atom, default: :json, in: [:json, :csv, :xml]},
            output_dir: {:string, default: "/tmp/exports"}
          }
        }
      end

      @impl true
      def init(config) do
        # IMPLEMENTATION: Add export plugin initialization logic here
        format = Map.get(config, :format, :json)
        output_dir = Map.get(config, :output_dir, "/tmp/exports")

        # Ensure output directory exists
        File.mkdir_p!(output_dir)

        state = %{
          format: format,
          output_dir: output_dir
        }

        Logger.info("#{config.plugin_name} export plugin initialized")
        {:ok, state}
      end

      @impl true
      def execute(:export, params, state) do
        # IMPLEMENTATION: Replace with your export algorithms
        data = Map.get(params, :data)
        options = params[:options] || []

        try do
          export_result = perform_export(data, options, state)

          result = PluginResult.new(
            action: :export,
            data: export_result,
            metadata: %{
              exported_at: DateTime.utc_now(),
              exporter: :#{plugin_atom}
            }
          )

          {:ok, result}
        rescue
          error ->
            Logger.error("Export failed: \#{inspect(error)}")
            {:error, :export_failed}
        end
      end

      @impl true
      def execute(action, _params, _state) do
        {:error, {:unsupported_action, action}}
      end

      @impl true
      def health_check(state) do
        # IMPLEMENTATION: Replace with export system health check
        if File.exists?(state.output_dir) do
          :ok
        else
          {:error, :output_directory_missing}
        end
      end

      @impl true
      def terminate(_reason, _state) do
        Logger.info("#{config.plugin_name} export plugin terminated")
        :ok
      end

      ## Private Implementation Functions

      defp perform_export(data, options, state) do
        # IMPLEMENTATION: Replace with your export processing
        filename = generate_filename(options, state)
        file_path = Path.join(state.output_dir, filename)

        formatted_data = format_data(data, state.format)
        File.write!(file_path, formatted_data)

        %{
          format: state.format,
          file_path: file_path,
          size_bytes: byte_size(formatted_data),
          records_exported: get_record_count(data),
          success: true
        }
      end

      defp generate_filename(options, state) do
        base_name = Keyword.get(options, :filename, "export")
        timestamp = DateTime.utc_now() |> DateTime.to_unix()
        extension = get_file_extension(state.format)

        "\#{base_name}_\#{timestamp}.\#{extension}"
      end

      defp format_data(data, :json), do: Jason.encode!(data, pretty: true)
      defp format_data(data, :csv), do: format_as_csv(data)
      defp format_data(data, :xml), do: format_as_xml(data)

      defp get_file_extension(:json), do: "json"
      defp get_file_extension(:csv), do: "csv"
      defp get_file_extension(:xml), do: "xml"

      defp get_record_count(data) when is_list(data), do: length(data)
      defp get_record_count(_data), do: 1

      defp format_as_csv(data) do
        # IMPLEMENTATION: Replace with your CSV formatting logic
        "CSV format not implemented yet"
      end

      defp format_as_xml(data) do
        # IMPLEMENTATION: Replace with your XML formatting logic
        "XML format not implemented yet"
      end
    end
    """
  end

  ## Helper Functions

  defp generate_plugin_description(config) do
    case config.type do
      :source -> "Data source plugin for collecting information from external APIs or services."
      :validation -> "Data validation plugin for checking data quality and compliance."
      :analysis -> "Data analysis plugin for processing and scoring information."
      :export -> "Data export plugin for formatting and outputting data to various formats."
    end
  end

  defp test_action_name(:source), do: "search and get_details"
  defp test_action_name(:validation), do: "validate"
  defp test_action_name(:analysis), do: "analyze"
  defp test_action_name(:export), do: "export"

  defp generate_type_specific_tests(config) do
    case config.type do
      :source ->
        """
        test "search returns valid results", %{state: state} do
          {:ok, result} = #{config.module_name}.search("test query", [], state)
          assert %PluginResult{action: :search} = result
          assert is_list(result.data)
        end

        test "get_details returns resource information", %{state: state} do
          {:ok, result} = #{config.module_name}.get_details("test_id", [], state)
          assert %PluginResult{action: :details} = result
          assert is_map(result.data)
        end
        """

      :validation ->
        """
        test "validate returns validation result", %{state: state} do
          test_data = %{field: "value"}
          {:ok, result} = #{config.module_name}.execute(:validate, %{data: test_data}, state)
          assert %PluginResult{action: :validate} = result
          assert is_boolean(result.data.valid)
          assert is_float(result.data.confidence)
        end
        """

      :analysis ->
        """
        test "analyze returns analysis result", %{state: state} do
          test_data = %{field: "value"}
          {:ok, result} = #{config.module_name}.execute(:analyze, %{data: test_data}, state)
          assert %PluginResult{action: :analyze} = result
          assert is_number(result.data.score)
          assert is_float(result.data.confidence)
        end
        """

      :export ->
        """
        test "export creates output file", %{state: state} do
          test_data = [%{field: "value"}]
          {:ok, result} = #{config.module_name}.execute(:export, %{data: test_data}, state)
          assert %PluginResult{action: :export} = result
          assert result.data.success
          assert File.exists?(result.data.file_path)

          # Clean up test file
          File.rm!(result.data.file_path)
        end
        """
    end
  end

  defp generate_test_config(config) do
    case config.type do
      :source ->
        """
        api_key: "test-api-key-123",
          base_url: "https://api.test.example.com",
          timeout: 5000
        """

      :validation ->
        """
        strict_mode: false,
          timeout: 3000
        """

      :analysis ->
        """
        algorithm: :default,
          confidence_threshold: 0.8
        """

      :export ->
        """
        format: :json,
          output_dir: System.tmp_dir!()
        """
    end
  end

  defp generate_example_config(config) do
    case config.type do
      :source ->
        """
        # CONFIGURATION: Replace with your actual API configuration
        api_key: "***REMOVED***",
        base_url: "https://api.example.com",
        timeout: 30_000
        """

      :validation ->
        """
        strict_mode: true,
        timeout: 5_000
        """

      :analysis ->
        """
        algorithm: :advanced,
        confidence_threshold: 0.85
        """

      :export ->
        """
        format: :json,
        output_dir: "./exports"
        """
    end
  end

  defp generate_example_usage(config) do
    plugin_atom = ModuleNaming.plugin_atom(config.plugin_name, config.type)

    case config.type do
      :source ->
        """
        # Search for data
        {:ok, search_result} = PrismaticPluginKit.execute_plugin(
          :#{plugin_atom},
          :search,
          %{query: "test query", options: %{limit: 5}}
        )

        IO.puts("Found \#{length(search_result.data)} results")

        # Get details for first result
        if length(search_result.data) > 0 do
          first_result = List.first(search_result.data)
          {:ok, details_result} = PrismaticPluginKit.execute_plugin(
            :#{plugin_atom},
            :details,
            %{source_id: first_result.source_id}
          )

          IO.puts("Retrieved details: \#{details_result.data.title}")
        end
        """

      :validation ->
        """
        # Validate some data
        test_data = %{email: "user@example.com", age: 25}
        {:ok, result} = PrismaticPluginKit.execute_plugin(
          :#{plugin_atom},
          :validate,
          %{data: test_data}
        )

        IO.puts("Validation result: \#{result.data.valid}")
        IO.puts("Confidence: \#{result.data.confidence}")
        """

      :analysis ->
        """
        # Analyze some data
        test_data = %{value: 42, category: "test"}
        {:ok, result} = PrismaticPluginKit.execute_plugin(
          :#{plugin_atom},
          :analyze,
          %{data: test_data}
        )

        IO.puts("Analysis score: \#{result.data.score}")
        IO.puts("Confidence: \#{result.data.confidence}")
        """

      :export ->
        """
        # Export some data
        test_data = [
          %{name: "Item 1", value: 100},
          %{name: "Item 2", value: 200}
        ]

        {:ok, result} = PrismaticPluginKit.execute_plugin(
          :#{plugin_atom},
          :export,
          %{data: test_data}
        )

        IO.puts("Exported to: \#{result.data.file_path}")
        IO.puts("File size: \#{result.data.size_bytes} bytes")
        """
    end
  end
end
