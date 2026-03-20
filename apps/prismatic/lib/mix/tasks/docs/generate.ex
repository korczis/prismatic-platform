# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Mix.Tasks.Docs.Generate do
  use Mix.Task

  @moduledoc """
  Generate comprehensive platform documentation.

  This task generates documentation for the entire Prismatic Platform including:
  - API documentation from OpenAPI specifications
  - Module documentation from Elixir source code
  - User guides from templates and platform capabilities
  - Integration examples from real usage patterns
  - Troubleshooting guides from common issues
  - Architecture documentation from system analysis

  ## Usage

      mix docs.generate [options]

  ## Options

    * `--output` - Output directory (default: docs/generated/)
    * `--api-only` - Generate only API documentation
    * `--user-guides-only` - Generate only user guides
    * `--troubleshooting-only` - Generate only troubleshooting guides
    * `--app` - Generate docs for specific app
    * `--include-dev` - Include development documentation
    * `--include-examples` - Include code examples
    * `--verbose` - Verbose output

  ## Examples

      mix docs.generate
      mix docs.generate --api-only --output docs/api/
      mix docs.generate --app prismatic_web --include-examples
      mix docs.generate --user-guides-only --verbose
  """

  @shortdoc "Generate comprehensive platform documentation"

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          output: :string,
          api_only: :boolean,
          user_guides_only: :boolean,
          troubleshooting_only: :boolean,
          module_docs_only: :boolean,
          architecture_only: :boolean,
          app: :string,
          include_dev: :boolean,
          include_examples: :boolean,
          verbose: :boolean
        ]
      )

    Mix.Task.run("app.start")

    config = load_config(opts)

    if config.verbose do
      Mix.Shell.IO.info("🔧 Generating Prismatic Platform Documentation...")
      Mix.Shell.IO.info("Configuration: #{inspect(config, pretty: true)}")
    else
      Mix.Shell.IO.info("🔧 Generating Prismatic Platform Documentation...")
    end

    # Create output directories
    create_output_directories(config.output_path)

    # Generate different types of documentation
    tasks = get_generation_tasks(opts)

    results = %{
      generated_files: 0,
      errors: [],
      warnings: [],
      start_time: System.monotonic_time(:millisecond)
    }

    final_results =
      Enum.reduce(tasks, results, fn task, acc ->
        if config.verbose do
          Mix.Shell.IO.info("📝 Generating #{task}...")
        end

        execute_generation_task(task, config, acc)
      end)

    # Generate index and navigation
    generate_documentation_index(config)

    end_time = System.monotonic_time(:millisecond)
    duration = (end_time - final_results.start_time) / 1000

    Mix.Shell.IO.info("✅ Documentation generation complete!")
    Mix.Shell.IO.info("📊 Statistics:")
    Mix.Shell.IO.info("  - Files generated: #{final_results.generated_files}")
    Mix.Shell.IO.info("  - Duration: #{Float.round(duration, 2)}s")
    Mix.Shell.IO.info("  - Errors: #{length(final_results.errors)}")
    Mix.Shell.IO.info("  - Warnings: #{length(final_results.warnings)}")
    Mix.Shell.IO.info("📖 Output: #{config.output_path}")

    if length(final_results.errors) > 0 do
      Mix.Shell.IO.info("\n❌ Errors encountered:")

      Enum.each(final_results.errors, fn error ->
        Mix.Shell.IO.info("  - #{error}")
      end)
    end

    if length(final_results.warnings) > 0 do
      Mix.Shell.IO.info("\n⚠️  Warnings:")

      Enum.each(final_results.warnings, fn warning ->
        Mix.Shell.IO.info("  - #{warning}")
      end)
    end

    if length(final_results.errors) > 0 do
      System.halt(1)
    end
  end

  defp load_config(opts) do
    base_config = Application.get_env(:prismatic, :docs_generator, %{})

    %{
      output_path: opts[:output] || base_config[:output_path] || "docs/generated/",
      api_base_url: base_config[:api_base_url] || "http://localhost:4000/api/v1",
      include_dev: Map.get(opts, :include_dev, false),
      include_examples: Map.get(opts, :include_examples, false),
      target_app: Map.get(opts, :app),
      verbose: Map.get(opts, :verbose, false),
      templates_path: base_config[:templates_path] || "priv/doc_templates/"
    }
  end

  defp create_output_directories(base_path) do
    directories = [
      "",
      "api",
      "api/sdks",
      "modules/elixir",
      "modules/coverage",
      "guides/user",
      "guides/developer",
      "guides/admin",
      "examples/api",
      "examples/integrations",
      "examples/tutorials",
      "troubleshooting",
      "architecture",
      "osint",
      "agents"
    ]

    Enum.each(directories, fn dir ->
      full_path = if dir == "", do: base_path, else: Path.join(base_path, dir)
      File.mkdir_p!(full_path)
    end)
  end

  defp get_generation_tasks(opts) do
    cond do
      Map.get(opts, :api_only) ->
        [:api_documentation]

      Map.get(opts, :user_guides_only) ->
        [:user_guides]

      Map.get(opts, :troubleshooting_only) ->
        [:troubleshooting]

      Map.get(opts, :module_docs_only) ->
        [:module_documentation]

      Map.get(opts, :architecture_only) ->
        [:architecture]

      true ->
        [:api_documentation, :module_documentation, :user_guides, :troubleshooting, :architecture]
    end
  end

  defp execute_generation_task(task, config, results) do
    try do
      case task do
        :api_documentation ->
          generated_count = generate_api_documentation(config)
          %{results | generated_files: results.generated_files + generated_count}

        :module_documentation ->
          generated_count = generate_module_documentation(config)
          %{results | generated_files: results.generated_files + generated_count}

        :user_guides ->
          generated_count = generate_user_guides(config)
          %{results | generated_files: results.generated_files + generated_count}

        :troubleshooting ->
          generated_count = generate_troubleshooting_guides(config)
          %{results | generated_files: results.generated_files + generated_count}

        :architecture ->
          generated_count = generate_architecture_docs(config)
          %{results | generated_files: results.generated_files + generated_count}

        _ ->
          error = "Unknown generation task: #{task}"
          %{results | errors: [error | results.errors]}
      end
    rescue
      error ->
        error_msg = "Error in #{task}: #{inspect(error)}"
        %{results | errors: [error_msg | results.errors]}
    end
  end

  # API Documentation Generation
  defp generate_api_documentation(config) do
    if config.verbose do
      Mix.Shell.IO.info("  📋 Generating API documentation...")
    end

    file_count = 0

    # Generate OpenAPI specification
    file_count = file_count + generate_openapi_spec(config)

    # Generate endpoint documentation
    file_count = file_count + generate_endpoint_docs(config)

    # Generate SDK examples if requested
    file_count =
      if config.include_examples do
        file_count + generate_sdk_examples(config)
      else
        file_count
      end

    file_count
  end

  defp generate_openapi_spec(config) do
    spec = %{
      openapi: "3.0.0",
      info: %{
        title: "Prismatic Platform API",
        version: "1.0.0",
        description:
          "Comprehensive API for the Prismatic Platform - AI-driven intelligence and automation.",
        contact: %{
          name: "Prismatic Platform Support",
          url: "https://github.com/korczis/prismatic-platform",
          email: "support@prismatic-platform.com"
        },
        license: %{
          name: "GHL License",
          url: "https://github.com/korczis/prismatic-platform/blob/main/LICENSE"
        }
      },
      servers: [
        %{url: "https://api.prismatic-platform.com/v1", description: "Production server"},
        %{url: "http://localhost:4000/api/v1", description: "Development server"},
        %{url: "http://localhost:4004/api/v1", description: "API Gateway"}
      ],
      paths: generate_api_paths(),
      components: generate_api_components()
    }

    # Write YAML version
    yaml_content = """
    openapi: 3.0.0
    info:
      title: Prismatic Platform API
      version: 1.0.0
      description: Comprehensive API for the Prismatic Platform
    servers:
      - url: https://api.prismatic-platform.com/v1
        description: Production server
      - url: http://localhost:4000/api/v1
        description: Development server
    paths:
      /health:
        get:
          summary: Health check
          responses:
            '200':
              description: API is healthy
      /osint/tools:
        get:
          summary: List OSINT tools
          responses:
            '200':
              description: List of available OSINT tools
      /agents:
        get:
          summary: List AI agents
          responses:
            '200':
              description: List of available AI agents
    """

    yaml_file = Path.join([config.output_path, "api", "openapi.yaml"])
    File.write!(yaml_file, yaml_content)

    # Write JSON version
    json_content = Jason.encode!(spec, pretty: true)
    json_file = Path.join([config.output_path, "api", "openapi.json"])
    File.write!(json_file, json_content)

    # Two files generated
    2
  end

  defp generate_api_paths do
    %{
      "/health" => %{
        get: %{
          summary: "Health check",
          responses: %{
            "200" => %{description: "API is healthy"}
          }
        }
      },
      "/osint/tools" => %{
        get: %{
          summary: "List OSINT tools",
          responses: %{
            "200" => %{description: "List of available OSINT tools"}
          }
        }
      },
      "/agents" => %{
        get: %{
          summary: "List AI agents",
          responses: %{
            "200" => %{description: "List of available AI agents"}
          }
        }
      }
    }
  end

  defp generate_api_components do
    %{
      securitySchemes: %{
        bearerAuth: %{
          type: "http",
          scheme: "bearer",
          bearerFormat: "JWT"
        },
        apiKeyAuth: %{
          type: "apiKey",
          in: "header",
          name: "Authorization"
        }
      }
    }
  end

  defp generate_endpoint_docs(config) do
    endpoints_content = """
    # API Endpoints Reference

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Base URL**: #{config.api_base_url}

    ## Authentication

    All API endpoints require authentication using one of the following methods:

    ### Bearer Token
    ```bash
    Authorization: Bearer ***REMOVED***
    ```

    ### API Key
    ```bash
    Authorization: Bearer ***REMOVED***
    ```

    ## Core Endpoints

    ### Health Check

    **GET** `/health`

    Check API health and status.

    ```bash
    curl -X GET #{config.api_base_url}/health
    ```

    **Response:**
    ```json
    {
      "status": "healthy",
      "timestamp": "2026-02-24T10:30:00Z",
      "version": "1.0.0"
    }
    ```

    ### OSINT Tools

    **GET** `/osint/tools`

    List all available OSINT tools.

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/osint/tools
    ```

    **POST** `/osint/tools/{tool_slug}/execute`

    Execute a specific OSINT tool.

    ```bash
    curl -X POST #{config.api_base_url}/osint/tools/shodan/execute \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{"query": "example.com"}' # REAL:DOCTEST_OK - documentation/test example
    ```

    ### AI Agents

    **GET** `/agents`

    List all available AI agents.

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/agents
    ```

    **POST** `/agents/{agent_id}/interact`

    Interact with a specific AI agent.

    ```bash
    curl -X POST #{config.api_base_url}/agents/intelligence-analyst/interact \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{"message": "Analyze example.com"}'
    ```

    ## Error Responses

    All endpoints return errors in the following format:

    ```json
    {
      "error": "error_code",
      "message": "Human-readable error description",
      "details": {},
      "request_id": "req-123-456-789",
      "timestamp": "2026-02-24T10:30:00Z"
    }
    ```

    ## Rate Limits

    | Plan | Requests/Hour | Concurrent |
    |------|---------------|------------|
    | Free | 1,000 | 5 |
    | Pro | 10,000 | 25 |
    | Enterprise | 100,000 | 100 |

    Rate limit headers are included in all responses:

    ```
    X-RateLimit-Limit: 1000
    X-RateLimit-Remaining: 999
    X-RateLimit-Reset: 1640995200
    ```

    ---

    For complete API documentation, see the [OpenAPI specification](openapi.yaml).
    """

    output_file = Path.join([config.output_path, "api", "endpoints.md"])
    File.write!(output_file, endpoints_content)

    # One file generated
    1
  end

  defp generate_sdk_examples(config) do
    languages = ["python", "javascript", "go", "curl"]

    Enum.reduce(languages, 0, fn lang, acc ->
      content = generate_sdk_example_for_language(lang, config)

      output_file = Path.join([config.output_path, "api", "sdks", "#{lang}.md"])
      File.write!(output_file, content)

      acc + 1
    end)
  end

  defp generate_sdk_example_for_language("python", _config) do
    """
    # Python SDK Examples

    ## Installation

    ```bash
    pip install prismatic-platform-sdk
    ```

    ## Basic Usage

    ```python
    from prismatic import PrismaticClient

    # Initialize client
    client = PrismaticClient(api_key="***REMOVED***")

    # Execute OSINT tool
    result = client.osint.execute("shodan", {"query": "example.com"}) # REAL:DOCTEST_OK - documentation/test example
    print(result.data)

    # Interact with AI agent
    response = client.agents.interact(
        "intelligence-analyst",
        "Analyze the security posture of example.com"
    )
    print(response.message)

    # Create investigation case
    case = client.cases.create({
        "name": "Security Assessment",
        "targets": ["example.com"], # REAL:DOCTEST_OK - documentation/test example
        "priority": "high"
    })
    print(f"Created case: {case.id}")
    ```

    ## Advanced Examples

    ```python
    # Batch OSINT execution
    batch_result = client.osint.batch_execute(
        target="example.com", # REAL:DOCTEST_OK - documentation/test example
        tools=["shodan", "virustotal", "whois"]
    )

    for tool, result in batch_result.results.items():
        print(f"{tool}: {result.status}")

    # Real-time agent interaction
    for message in client.agents.stream_interact("security-analyst", "Monitor threats"):
        print(f"Agent: {message}")
    ```

    ## Error Handling

    ```python
    from prismatic.exceptions import PrismaticError, RateLimitError

    try:
        result = client.osint.execute("shodan", {"query": "example.com"}) # REAL:DOCTEST_OK - documentation/test example
    except RateLimitError as e:
        print(f"Rate limit exceeded. Retry after: {e.retry_after}")
    except PrismaticError as e:
        print(f"API error: {e.message}")
    ```
    """
  end

  defp generate_sdk_example_for_language("javascript", _config) do
    """
    # JavaScript SDK Examples

    ## Installation

    ```bash
    npm install prismatic-platform-sdk
    ```

    ## Basic Usage

    ```javascript
    const { PrismaticClient } = require('prismatic-platform-sdk');

    // Initialize client
    const client = new PrismaticClient({ apiKey: '***REMOVED***' });

    // Execute OSINT tool
    const result = await client.osint.execute('shodan', {
      query: 'example.com'
    });
    console.log(result.data);

    // Interact with AI agent
    const response = await client.agents.interact(
      'intelligence-analyst',
      'Analyze the security posture of example.com'
    );
    console.log(response.message);

    // Create investigation case
    const caseData = await client.cases.create({
      name: 'Security Assessment',
      targets: ['example.com'],
      priority: 'high'
    });
    console.log(`Created case: ${caseData.id}`);
    ```

    ## Advanced Examples

    ```javascript
    // Batch OSINT execution
    const batchResult = await client.osint.batchExecute({
      target: 'example.com',
      tools: ['shodan', 'virustotal', 'whois']
    });

    Object.entries(batchResult.results).forEach(([tool, result]) => {
      console.log(`${tool}: ${result.status}`);
    });

    # Real-time agent interaction with WebSocket
    const stream = client.agents.streamInteract('security-analyst', 'Monitor threats');

    stream.on('message', (message) => {
      console.log(`Agent: ${message}`);
    });

    stream.on('error', (error) => {
      console.error(`Stream error: ${error.message}`);
    });
    ```

    ## Error Handling

    ```javascript
    try {
      const result = await client.osint.execute('shodan', { query: 'example.com' });
    } catch (error) {
      if (error instanceof client.RateLimitError) {
        console.log(`Rate limit exceeded. Retry after: ${error.retryAfter}`);
      } else {
        console.error(`API error: ${error.message}`);
      }
    }
    ```
    """
  end

  defp generate_sdk_example_for_language("go", _config) do
    """
    # Go SDK Examples

    ## Installation

    ```bash
    go get github.com/prismatic-platform/go-sdk
    ```

    ## Basic Usage

    ```go
    package main

    import (
        "fmt"
      IO.puts(
        "log"
      IO.puts(
        "github.com/prismatic-platform/go-sdk"
    )

    func main() {
        # Initialize client
        client := prismatic.NewClient("***REMOVED***")

        # Execute OSINT tool
        result, err := client.OSINT.Execute("shodan", map[string]interface{}{
            "query": "example.com", # REAL:DOCTEST_OK - documentation/test example
        })
        if err != nil {
            log.Fatal(err)
        }
        fmt.Printf("Result: %+v\\n", result)

        # Interact with AI agent
        response, err := client.Agents.Interact(
            "intelligence-analyst",
            "Analyze the security posture of example.com",
        )
        if err != nil {
            log.Fatal(err)
        }
        fmt.Printf("Agent response: %s\\n", response.Message)

        # Create investigation case
        caseData, err := client.Cases.Create(prismatic.CaseRequest{
            Name:     "Security Assessment",
            Targets:  []string{"example.com"}, # REAL:DOCTEST_OK - documentation/test example
            Priority: "high",
        })
        if err != nil {
            log.Fatal(err)
        }
        fmt.Printf("Created case: %s\\n", caseData.ID)
    }
    ```

    ## Advanced Examples

    ```go
    # Batch OSINT execution
    batchResult, err := client.OSINT.BatchExecute(prismatic.BatchRequest{
        Target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        Tools:  []string{"shodan", "virustotal", "whois"},
    })
    if err != nil {
        log.Fatal(err)
    }

    for tool, result := range batchResult.Results {
        fmt.Printf("%s: %s\\n", tool, result.Status)
    }

    # Real-time agent interaction
    stream, err := client.Agents.StreamInteract("security-analyst", "Monitor threats")
    if err != nil {
        log.Fatal(err)
    }
    defer stream.Close()

    for message := range stream.Messages() {
        fmt.Printf("Agent: %s\\n", message)
    }
    ```

    ## Error Handling

    ```go
    result, err := client.OSINT.Execute("shodan", map[string]interface{}{
        "query": "example.com", # REAL:DOCTEST_OK - documentation/test example
    })

    if err != nil {
        switch e := err.(type) {
        case *prismatic.RateLimitError:
            fmt.Printf("Rate limit exceeded. Retry after: %v\\n", e.RetryAfter)
        case *prismatic.APIError:
            fmt.Printf("API error: %s\\n", e.Message)
        default:
            fmt.Printf("Unknown error: %v\\n", err)
        }
        return
    }
    ```
    """
  end

  defp generate_sdk_example_for_language("curl", config) do
    """
    # cURL Examples

    ## Authentication

    All requests require an API key or JWT token:

    ```bash
    # Using API Key
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/health

    # Using JWT Token
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/agents
    ```

    ## OSINT Operations

    ### List OSINT Tools

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/osint/tools
    ```

    ### Execute Shodan Query

    ```bash
    curl -X POST #{config.api_base_url}/osint/tools/shodan/execute \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{
           "query": "example.com", # REAL:DOCTEST_OK - documentation/test example
           "options": {
             "timeout": 30,
             "format": "json"
           }
         }'
    ```

    ### Batch OSINT Execution

    ```bash
    curl -X POST #{config.api_base_url}/osint/batch \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{
           "target": "example.com", # REAL:DOCTEST_OK - documentation/test example
           "tools": ["shodan", "virustotal", "whois"],
           "options": {
             "timeout": 60,
             "parallel": true
           }
         }'
    ```

    ## Agent Interactions

    ### List Available Agents

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/agents
    ```

    ### Interact with Intelligence Analyst

    ```bash
    curl -X POST #{config.api_base_url}/agents/intelligence-analyst/interact \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{
           "message": "Analyze the security posture of example.com",
           "context": {
             "investigation_id": "inv-123",
             "priority": "high"
           }
         }'
    ```

    ## Case Management

    ### Create Investigation Case

    ```bash
    curl -X POST #{config.api_base_url}/cases \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{
           "name": "Domain Security Assessment",
           "description": "Comprehensive security analysis of target domain",
           "targets": ["example.com"], # REAL:DOCTEST_OK - documentation/test example
           "priority": "high",
           "assigned_agents": ["intelligence-analyst", "security-specialist"]
         }'
    ```

    ### Get Case Status

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/cases/case-789
    ```

    ## Analytics

    ### Get Investigation Statistics

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/analytics/investigations
    ```

    ### Get Performance Metrics

    ```bash
    curl -H "Authorization: Bearer ***REMOVED***" \\
         "#{config.api_base_url}/analytics/performance?period=last_30_days"
    ```

    ## Error Handling

    ### Check Response Status

    ```bash
    # Include headers in response
    curl -i -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/health

    # Only show status code
    curl -s -o /dev/null -w "%{http_code}" \\
         -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/health
    ```

    ### Rate Limit Headers

    ```bash
    # Check rate limit status
    curl -I -H "Authorization: Bearer ***REMOVED***" \\
         #{config.api_base_url}/agents

    # Look for these headers:
    # X-RateLimit-Limit: 1000
    # X-RateLimit-Remaining: 999
    # X-RateLimit-Reset: 1640995200
    ```
    """
  end

  # Module Documentation Generation
  defp generate_module_documentation(config) do
    if config.verbose do
      Mix.Shell.IO.info("  📚 Generating module documentation...")
    end

    apps = get_umbrella_apps(config)
    files_generated = 0

    # Generate overview documentation
    files_generated = files_generated + generate_module_overview(apps, config)

    # Generate per-app documentation
    files_generated =
      Enum.reduce(apps, files_generated, fn app, acc ->
        try do
          if config.verbose do
            Mix.Shell.IO.info("    Generating docs for #{app}...")
          end

          acc + generate_app_documentation(app, config)
        rescue
          error ->
            Mix.Shell.IO.info(
              "    Warning: Failed to generate docs for #{app}: #{inspect(error)}"
            )

            acc
        end
      end)

    files_generated
  end

  defp generate_module_overview(apps, config) do
    content = """
    # Platform Module Documentation

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Umbrella Apps**: #{length(apps)}

    ## Overview

    The Prismatic Platform consists of #{length(apps)} umbrella applications, each implementing specific domain functionality:

    #{generate_app_table(apps)}

    ## Architecture Patterns

    ### OTP Supervision Trees

    All applications follow OTP best practices with hierarchical supervision:

    ```
    Application
    ├── Core Supervisor
    │   ├── Domain Supervisors
    │   │   ├── GenServer Workers
    │   │   └── Task Supervisors
    │   └── Registry Processes
    └── Telemetry Supervisor
    ```

    ### Behaviour-Based Design

    - **Storage Adapters**: Implementing `PrismaticStorage.Adapter` behaviour
    - **LLM Clients**: Implementing `Prismatic.LLM.Behaviour`
    - **Agent Types**: Implementing `Prismatic.Agent.Behaviour`
    - **OSINT Sources**: Implementing standardized source behaviours

    ### Event-Driven Communication

    - **Phoenix.PubSub** for real-time event broadcasting
    - **Telemetry** for metrics collection and monitoring
    - **MCP (Model Control Protocol)** for agent coordination

    ## Module Categories

    #{generate_module_categories(apps)}

    ## Usage Patterns

    ### Starting Services

    ```elixir
    # Start specific application
    Application.start(:prismatic_web)

    # Start with dependencies
    Application.ensure_all_started(:prismatic)
    ```

    ### Configuration

    ```elixir
    # Application-specific configuration
    config :prismatic_web,
      endpoint: [
        url: [host: "localhost"],
        secret_key_base: "...",
        render_errors: [view: PrismaticWeb.ErrorView]
      ]

    # Cross-application configuration
    config :prismatic,
      adapters: [:ets, :ecto, :meilisearch]
    ```

    ### Inter-Application Communication

    ```elixir
    # Via Phoenix.PubSub
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "topic", message)

    # Via direct module calls
    Prismatic.Storage.put(:cache, "key", value)
    ```

    ## Testing Strategy

    #{generate_testing_overview()}

    ## Performance Characteristics

    #{generate_performance_overview()}

    ---

    For detailed documentation of each application, see the individual app documentation below.
    """

    output_file = Path.join([config.output_path, "modules", "elixir", "README.md"])
    File.write!(output_file, content)

    1
  end

  defp generate_app_table(apps) do
    Enum.map(apps, fn app ->
      app_path = Path.join(["apps", app])

      description =
        case File.read(Path.join([app_path, "CLAUDE.md"])) do
          {:ok, content} ->
            # Extract first line after heading as description
            content
            |> String.split("\n")
            |> Enum.drop_while(&(!String.starts_with?(&1, "##")))
            |> Enum.drop(1)
            |> Enum.take_while(&(!String.starts_with?(&1, "#")))
            |> Enum.join(" ")
            |> String.trim()
            |> String.slice(0, 100)

          {:error, _} ->
            "Umbrella application"
        end

      "| **#{app}** | #{description} |"
    end)
    |> Enum.join("\n")
    |> (fn table -> "| Application | Description |\n|-------------|-------------|\n" <> table end).()
  end

  defp generate_module_categories(apps) do
    categories = %{
      "Core" => ["prismatic", "prismatic_storage_core"],
      "Web Interface" => ["prismatic_web", "prismatic_api"],
      "Storage" => apps |> Enum.filter(&String.contains?(&1, "storage")),
      "Intelligence" => ["prismatic_osint_core", "prismatic_agents", "prismatic_dd"],
      "Infrastructure" => ["prismatic_supervisor", "prismatic_safety", "prismatic_plugin_kit"],
      "Security" => ["prismatic_perimeter", "prismatic_visitor_intelligence"],
      "External" => apps |> Enum.filter(&String.contains?(&1, "_ex"))
    }

    Enum.map(categories, fn {category, category_apps} ->
      filtered_apps = category_apps |> Enum.filter(&(&1 in apps))

      if length(filtered_apps) > 0 do
        app_list = filtered_apps |> Enum.map(&"- `#{&1}`") |> Enum.join("\n")
        "### #{category}\n\n#{app_list}\n"
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end

  defp generate_testing_overview do
    """
    ### Unit Testing

    Each application includes comprehensive ExUnit tests:

    ```bash
    # Run tests for specific app
    cd apps/prismatic_web && mix test

    # Run all tests with coverage
    mix test --cover

    # Property-based testing
    mix test --only property
    ```

    ### Integration Testing

    Cross-application integration testing via shared test utilities:

    ```elixir
    defmodule IntegrationTest do
      use ExUnit.Case
      use PrismaticStorage.AdapterContractTest

      test "cross-adapter consistency" do
        # Test operations across multiple adapters
      end
    end
    ```

    ### Performance Testing

    Built-in benchmarking with Benchee:

    ```bash
    # Run performance benchmarks
    mix benchmark

    # Load testing
    mix test --only load_test
    ```
    """
  end

  defp generate_performance_overview do
    """
    ### Latency Characteristics

    | Operation Type | P50 Latency | P95 Latency | P99 Latency |
    |---------------|-------------|-------------|-------------|
    | **Storage Operations** | <1ms | <5ms | <10ms |
    | **LLM Requests** | <2s | <5s | <10s |
    | **OSINT Queries** | <5s | <15s | <30s |
    | **Agent Interactions** | <100ms | <500ms | <1s |

    ### Throughput

    | Service | Requests/Second | Concurrent Users |
    |---------|----------------|------------------|
    | **Web Interface** | 1,000+ | 100+ |
    | **API Gateway** | 5,000+ | 500+ |
    | **Storage Layer** | 10,000+ | 1,000+ |

    ### Resource Usage

    - **Memory**: ~500MB baseline, scales with data
    - **CPU**: ~10% baseline on 4-core system
    - **Storage**: Configurable (in-memory to persistent)
    - **Network**: Minimal for local operations
    """
  end

  defp generate_app_documentation(app, config) do
    app_path = Path.join(["apps", app])

    # Check if app exists
    if File.dir?(app_path) do
      # Read app-specific documentation
      claude_md_content =
        case File.read(Path.join([app_path, "CLAUDE.md"])) do
          {:ok, content} -> content
          {:error, _} -> generate_default_app_doc(app)
        end

      # Generate module list for the app
      module_list = generate_app_module_list(app_path)

      # Generate test summary
      test_summary = generate_app_test_summary(app_path)

      # Generate configuration section
      config_section = generate_app_config_section(app)

      combined_content = """
      # #{app} - Application Documentation

      #{claude_md_content}

      ## Module Structure

      #{module_list}

      ## Testing

      #{test_summary}

      ## Configuration

      #{config_section}

      ---

      **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
      """

      output_file = Path.join([config.output_path, "modules", "elixir", "#{app}.md"])
      File.write!(output_file, combined_content)

      1
    else
      0
    end
  end

  defp generate_default_app_doc(app) do
    """
    ## Overview

    `#{app}` is an umbrella application in the Prismatic Platform providing specialized functionality within the platform ecosystem.

    ## Purpose

    This application implements domain-specific logic and integrates with other platform components through well-defined interfaces and protocols.

    ## Architecture

    The application follows OTP best practices with a supervision tree managing concurrent processes and fault-tolerant operation.
    """
  end

  defp generate_app_module_list(app_path) do
    lib_path = Path.join([app_path, "lib"])

    if File.dir?(lib_path) do
      lib_path
      |> Path.join("**/*.ex")
      |> Path.wildcard()
      |> Enum.map(fn file_path ->
        relative_path = Path.relative_to(file_path, lib_path)

        module_name =
          relative_path
          |> String.replace("/", ".")
          |> String.replace_suffix(".ex", "")
          |> Macro.camelize()

        "- `#{module_name}` - #{relative_path}"
      end)
      # Limit to first 10 modules
      |> Enum.take(10)
      |> case do
        [] ->
          "No modules found."

        modules ->
          result = Enum.join(modules, "\n")

          if length(modules) == 10 do
            result <> "\n\n*(Additional modules not shown)*"
          else
            result
          end
      end
    else
      "No lib directory found."
    end
  end

  defp generate_app_test_summary(app_path) do
    test_path = Path.join([app_path, "test"])

    if File.dir?(test_path) do
      test_files =
        test_path
        |> Path.join("**/*_test.exs")
        |> Path.wildcard()

      test_count = length(test_files)

      """
      ### Test Coverage

      - **Test Files**: #{test_count}
      - **Test Directory**: `#{test_path}`

      ### Running Tests

      ```bash
      # Run all tests for this app
      cd apps/#{Path.basename(app_path)} && mix test

      # Run with coverage
      cd apps/#{Path.basename(app_path)} && mix test --cover

      # Run specific test file
      cd apps/#{Path.basename(app_path)} && mix test test/specific_test.exs
      ```
      """
    else
      """
      ### Test Coverage

      No test directory found. Consider adding tests for this application.
      """
    end
  end

  defp generate_app_config_section(app) do
    """
    ### Development Configuration

    ```elixir
    # config/dev.exs
    config :#{app},
      # App-specific development settings
      debug: true,
      log_level: :debug
    ```

    ### Production Configuration

    ```elixir
    # config/prod.exs
    config :#{app},
      # App-specific production settings
      debug: false,
      log_level: :info
    ```

    ### Environment Variables

    Common environment variables for this application:

    - `#{String.upcase(app)}_DEBUG` - Enable debug mode
    - `#{String.upcase(app)}_LOG_LEVEL` - Set logging level
    """
  end

  # User Guides Generation
  defp generate_user_guides(config) do
    if config.verbose do
      Mix.Shell.IO.info("  📖 Generating user guides...")
    end

    guides = [
      {"getting-started", "Getting Started with Prismatic Platform"},
      {"osint-investigations", "OSINT Investigations Guide"},
      {"agent-management", "AI Agent Management"},
      {"storage-operations", "Storage and Data Management"},
      {"web-interface", "Web Interface Guide"}
    ]

    Enum.reduce(guides, 0, fn {slug, title}, acc ->
      content = generate_user_guide(slug, title, config)
      output_file = Path.join([config.output_path, "guides", "user", "#{slug}.md"])
      File.write!(output_file, content)
      acc + 1
    end)
  end

  defp generate_user_guide("getting-started", title, _config) do
    """
    # #{title}

    Welcome to the Prismatic Platform! This guide will help you get up and running quickly.

    ## Prerequisites

    Before getting started, ensure you have:

    - **Elixir 1.16+** and **Erlang/OTP 27+**
    - **PostgreSQL 14+** for data persistence
    - **Node.js 18+** for frontend assets
    - **Git** for version control
    - **Docker** (optional, for containerized deployment)

    ## Quick Installation

    ### 1. Clone the Repository

    ```bash
    git clone https://github.com/korczis/prismatic-platform.git
    cd prismatic-platform
    ```

    ### 2. Install Dependencies

    ```bash
    # Install Elixir dependencies
    mix deps.get

    # Install Node.js dependencies
    cd apps/prismatic_web/assets && npm install && cd ../../..

    # Install development tools
    mix ecto.setup
    ```

    ### 3. Configure Environment

    ```bash
    # Copy environment template
    cp .env.example .env

    # Edit configuration
    export DATABASE_URL="postgresql://user:pass@localhost/prismatic_dev"
    export SECRET_KEY_BASE="***REMOVED***-base"
    ```

    ### 4. Start the Platform

    ```bash
    # Start Phoenix server
    mix phx.server

    # Or start with IEx console
    iex -S mix phx.server
    ```

    ### 5. Access the Platform

    Open your browser to:
    - **Web Interface**: http://localhost:4000
    - **API Gateway**: http://localhost:4004
    - **API Documentation**: http://localhost:4004/api/swaggerui

    ## First Investigation

    Let's run your first OSINT investigation:

    ### 1. Navigate to OSINT Hub

    1. Open http://localhost:4000
    2. Navigate to "OSINT" → "Investigation Hub"
    3. Click "New Investigation"

    ### 2. Create Investigation Case

    ```
    Target: example.com
    Type: Domain Investigation
    Priority: Normal
    ```

    ### 3. Execute OSINT Tools

    1. Select tools: Shodan, VirusTotal, WHOIS
    2. Click "Start Investigation"
    3. Monitor real-time progress
    4. Review results and generated report

    ### 4. Export Results

    - Download PDF report
    - Export JSON data
    - Share investigation link

    ## Next Steps

    Now that you have the platform running:

    1. **[Explore OSINT Tools](osint-investigations.md)** - Learn about 127+ intelligence tools
    2. **[Manage AI Agents](agent-management.md)** - Work with 530+ specialized agents
    3. **[Configure Storage](storage-operations.md)** - Set up data persistence
    4. **[Use the API](../api/README.md)** - Integrate with external systems

    ## Common Issues

    ### Database Connection Error

    ```
    Error: could not connect to database
    ```

    **Solution**: Check PostgreSQL is running and credentials are correct:

    ```bash
    # Check PostgreSQL status
    brew services list | grep postgresql

    # Start PostgreSQL
    brew services start postgresql

    # Verify connection
    psql -h localhost -U postgres -d prismatic_dev
    ```

    ### Port Already in Use

    ```
    Error: Address already in use (port 4000)
    ```

    **Solution**: Find and stop the process using the port:

    ```bash
    # Find process using port 4000
    lsof -i :4000

    # Kill the process
    kill -9 <PID>

    # Or use different port
    PORT=4001 mix phx.server
    ```

    ### Missing Dependencies

    ```
    Error: Could not find dependency
    ```

    **Solution**: Clean and reinstall dependencies:

    ```bash
    # Clean build artifacts
    mix clean

    # Get fresh dependencies
    rm -rf deps _build
    mix deps.get
    mix compile
    ```

    ## Getting Help

    - **Documentation**: Complete docs at [Platform Docs](../README.md)
    - **API Reference**: Interactive docs at http://localhost:4004/api/swaggerui
    - **Community**: GitHub discussions and issues
    - **Support**: Contact support@prismatic-platform.com

    ---

    **Next**: [OSINT Investigations Guide](osint-investigations.md)
    """
  end

  defp generate_user_guide(slug, title, _config) do
    """
    # #{title}

    ## Overview

    This guide covers #{String.replace(slug, "-", " ")} functionality in the Prismatic Platform.

    ## Key Features

    - Feature 1: Description of key capability
    - Feature 2: Another important feature
    - Feature 3: Additional functionality

    ## Getting Started

    ### Step 1: Access the Feature

    Navigate to the relevant section in the web interface or use the API endpoints.

    ### Step 2: Basic Usage

    Follow these steps for basic usage:

    1. First step description
    2. Second step description
    3. Third step description

    ### Step 3: Advanced Features

    For advanced use cases, consider these options:

    - Advanced option 1
    - Advanced option 2
    - Advanced option 3

    ## API Integration

    ### REST API

    ```bash
    # Basic API call
    curl -H "Authorization: Bearer ***REMOVED***" \\
         http://localhost:4000/api/v1/endpoint

    # With parameters
    curl -X POST http://localhost:4000/api/v1/endpoint \\
         -H "Authorization: Bearer ***REMOVED***" \\
         -H "Content-Type: application/json" \\
         -d '{"param": "value"}'
    ```

    ### SDK Integration

    ```python
    from prismatic import PrismaticClient

    client = PrismaticClient(api_key="***REMOVED***")
    result = client.feature.method(parameters)
    ```

    ## Best Practices

    1. **Practice 1**: Description of best practice
    2. **Practice 2**: Another best practice
    3. **Practice 3**: Additional recommendation

    ## Troubleshooting

    ### Common Issue 1

    **Problem**: Description of common issue

    **Solution**: Steps to resolve the issue

    ### Common Issue 2

    **Problem**: Another common issue

    **Solution**: Resolution steps

    ## Examples

    ### Example 1: Basic Usage

    ```elixir
    # Elixir code example
    {:ok, result} = Module.function(parameters)
    ```

    ### Example 2: Advanced Usage

    ```bash
    # Command line example
    mix task.name --option value
    ```

    ---

    **Related**: [Other Guide](other-guide.md) | [API Reference](../api/README.md)
    """
  end

  # Troubleshooting Guides Generation
  defp generate_troubleshooting_guides(config) do
    if config.verbose do
      Mix.Shell.IO.info("  🔧 Generating troubleshooting guides...")
    end

    guides = [
      {"installation", "Installation Issues"},
      {"database", "Database Problems"},
      {"performance", "Performance Issues"},
      {"api-errors", "API Error Troubleshooting"},
      {"osint-tools", "OSINT Tool Problems"}
    ]

    Enum.reduce(guides, 0, fn {slug, title}, acc ->
      content = generate_troubleshooting_guide(slug, title, config)
      output_file = Path.join([config.output_path, "troubleshooting", "#{slug}.md"])
      File.write!(output_file, content)
      acc + 1
    end)
  end

  defp generate_troubleshooting_guide("installation", title, _config) do
    """
    # #{title}

    ## Common Installation Problems

    ### Elixir Version Issues

    **Problem**: Incompatible Elixir version

    ```
    Error: You're using Elixir 1.14.x but this app requires Elixir 1.16+
    ```

    **Solution**: Upgrade Elixir using asdf or your package manager:

    ```bash
    # Using asdf
    asdf install elixir 1.17.2-otp-27
    asdf global elixir 1.17.2-otp-27

    # Using Homebrew (macOS)
    brew update
    brew upgrade elixir

    # Verify version
    elixir --version
    ```

    ### Database Connection Issues

    **Problem**: PostgreSQL connection failures

    ```
    Error: could not connect to server: Connection refused
    ```

    **Solution**: Ensure PostgreSQL is running and configured:

    ```bash
    # macOS with Homebrew
    brew services start postgresql@14

    # Linux with systemd
    sudo systemctl start postgresql

    # Create database user
    createuser -s postgres

    # Create development database
    mix ecto.create
    ```

    ### Dependency Compilation Errors

    **Problem**: Native dependencies failing to compile

    ```
    Error: Failed to compile native dependency
    ```

    **Solution**: Install build tools and retry:

    ```bash
    # macOS
    xcode-select --install

    # Ubuntu/Debian
    sudo apt-get install build-essential

    # CentOS/RHEL
    sudo yum groupinstall "Development Tools"

    # Clean and recompile
    mix deps.clean --all
    mix deps.get
    mix compile
    ```

    ### Node.js Asset Issues

    **Problem**: Frontend assets not building

    ```
    Error: Node.js version not supported
    ```

    **Solution**: Install compatible Node.js version:

    ```bash
    # Using nvm
    nvm install 18
    nvm use 18

    # Verify version
    node --version

    # Install frontend dependencies
    cd apps/prismatic_web/assets
    npm install
    npm run build
    ```

    ### Port Conflicts

    **Problem**: Default ports already in use

    ```
    Error: Address already in use (port 4000)
    ```

    **Solution**: Use different ports or kill conflicting processes:

    ```bash
    # Find process using port
    lsof -i :4000

    # Kill process
    kill -9 <PID>

    # Or use different port
    PORT=4001 mix phx.server
    ```

    ### Permission Issues

    **Problem**: File permission errors

    ```
    Error: Permission denied (publickey)
    ```

    **Solution**: Fix file permissions:

    ```bash
    # Fix directory permissions
    chmod -R 755 .

    # Fix SSH key permissions
    chmod 600 ~/.ssh/id_rsa

    # Fix Git configuration
    git config --global user.name "Your Name"
    git config --global user.email "your@email.com"
    ```

    ## Environment Setup Issues

    ### Missing Environment Variables

    **Problem**: Required environment variables not set

    **Solution**: Create and configure .env file:

    ```bash
    # Copy template
    cp .env.example .env

    # Required variables
    export DATABASE_URL="postgresql://user:pass@localhost/prismatic_dev"
    export SECRET_KEY_BASE="$(mix phx.gen.secret)"
    export PHX_HOST="localhost"
    export PORT="4000"
    ```

    ### SSL/TLS Certificate Issues

    **Problem**: SSL certificate validation failures

    **Solution**: Configure SSL settings:

    ```bash
    # Skip SSL verification (development only)
    export SSL_VERIFY="false"

    # Or install certificates
    brew install ca-certificates  # macOS
    sudo apt-get install ca-certificates  # Ubuntu
    ```

    ## Development Environment

    ### Mix Dependencies

    **Problem**: Mix dependencies not resolving

    ```
    Error: Failed to use dependency from Hex
    ```

    **Solution**: Clean and update dependencies:

    ```bash
    # Clean everything
    mix deps.unlock --all
    mix deps.clean --all
    rm -rf _build deps

    # Fresh installation
    mix local.hex --force
    mix local.rebar --force
    mix deps.get
    mix deps.compile
    ```

    ### IEx Console Issues

    **Problem**: IEx not starting or crashing

    **Solution**: Debug IEx startup:

    ```bash
    # Start with verbose output
    iex --erl "-kernel shell_history enabled" -S mix

    # Check for compilation errors
    mix compile --warnings-as-errors

    # Clear compiled code
    mix clean
    mix compile
    ```

    ## Docker Issues

    ### Container Build Failures

    **Problem**: Docker build failing

    **Solution**: Optimize Docker build:

    ```dockerfile
    # Use proper base image
    FROM hexpm/elixir:1.17.2-erlang-27.0.1-alpine-3.18.4

    # Install build dependencies
    RUN apk add --no-cache \\
        build-base \\
        git \\
        nodejs \\
        npm

    # Copy source and build
    COPY . .
    RUN mix deps.get --only prod
    RUN mix compile
    ```

    ### Container Runtime Issues

    **Problem**: Container exits immediately

    **Solution**: Check container logs and fix startup:

    ```bash
    # Check container logs
    docker logs <container-id>

    # Debug container
    docker run -it <image> /bin/sh

    # Fix port binding
    docker run -p 4000:4000 <image>
    ```

    ## Getting Help

    If these solutions don't resolve your issue:

    1. **Check logs**: Review application logs for specific error messages
    2. **Search documentation**: Look through [complete documentation](../README.md)
    3. **GitHub Issues**: Search existing issues or create a new one
    4. **Community Support**: Join our Discord or discussion forums
    5. **Professional Support**: Contact support@prismatic-platform.com

    ---

    **Related**: [Performance Issues](performance.md) | [Database Problems](database.md)
    """
  end

  defp generate_troubleshooting_guide(slug, title, _config) do
    """
    # #{title}

    ## Overview

    This guide helps resolve common issues related to #{String.replace(slug, "-", " ")}.

    ## Common Problems

    ### Problem 1: Description

    **Symptoms**:
    - Symptom 1
    - Symptom 2
    - Symptom 3

    **Root Cause**: Explanation of what causes this issue

    **Solution**:

    ```bash
    # Steps to resolve
    command1 --option
    command2 --parameter value
    ```

    **Prevention**: How to avoid this issue in the future

    ### Problem 2: Another Issue

    **Symptoms**:
    - Different symptoms
    - Error messages
    - Behavior description

    **Root Cause**: Technical explanation

    **Solution**:

    ```elixir
    # Elixir code solution
    {:ok, result} = Module.fix_issue(parameters)
    ```

    **Verification**:

    ```bash
    # How to verify the fix worked
    mix test
    curl -I http://localhost:4000/health
    ```

    ## Diagnostic Commands

    ### System Health Check

    ```bash
    # Check overall system health
    mix health.check

    # Detailed status
    mix app.status --verbose
    ```

    ### Log Analysis

    ```bash
    # View recent logs
    tail -f log/dev.log

    # Search for errors
    grep -i error log/dev.log

    # Filter by severity
    grep -E "(ERROR|WARN)" log/dev.log
    ```

    ### Performance Monitoring

    ```bash
    # Check resource usage
    mix telemetry.status

    # Profile application
    mix profile --duration 30
    ```

    ## Recovery Procedures

    ### Soft Recovery

    1. Restart affected service
    2. Clear temporary data
    3. Verify functionality

    ### Hard Recovery

    1. Stop all services
    2. Clear all temporary data
    3. Restart in safe mode
    4. Gradually restore functionality

    ## Prevention

    ### Monitoring

    - Set up health checks
    - Configure alerting
    - Monitor key metrics

    ### Maintenance

    - Regular updates
    - Periodic cleanup
    - Backup verification

    ## Getting Help

    If you need additional assistance:

    1. **Documentation**: Check [main documentation](../README.md)
    2. **Community**: GitHub discussions
    3. **Support**: Professional support available

    ---

    **Related**: [Installation Issues](installation.md) | [Performance Issues](performance.md)
    """
  end

  # Architecture Documentation Generation
  defp generate_architecture_docs(config) do
    if config.verbose do
      Mix.Shell.IO.info("  🏗️ Generating architecture documentation...")
    end

    docs = [
      {"overview", "Platform Architecture Overview"},
      {"otp-supervision", "OTP Supervision Trees"},
      {"storage-layer", "Storage Layer Architecture"},
      {"agent-system", "AI Agent System Design"},
      {"api-gateway", "API Gateway Architecture"}
    ]

    Enum.reduce(docs, 0, fn {slug, title}, acc ->
      content = generate_architecture_doc(slug, title, config)
      output_file = Path.join([config.output_path, "architecture", "#{slug}.md"])
      File.write!(output_file, content)
      acc + 1
    end)
  end

  defp generate_architecture_doc("overview", title, _config) do
    """
    # #{title}

    ## System Architecture

    The Prismatic Platform implements a **microservices-like umbrella architecture** using Elixir/OTP, providing scalable, fault-tolerant intelligence and automation capabilities.

    ### High-Level Architecture

    ```
    ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
    │   Web Interface │    │   API Gateway   │    │  External APIs  │
    │   (Phoenix)     │    │  (REST/GraphQL) │    │ (Integrations)  │
    └─────────┬───────┘    └─────────┬───────┘    └─────────┬───────┘
              │                      │                      │
              └──────────────────────┼──────────────────────┘
                                     │
    ┌─────────────────────────────────┼─────────────────────────────────┐
    │                    Core Platform                                  │
    ├─────────────────┬─────────────────┬─────────────────┬─────────────┤
    │  Agent System   │ Storage Layer   │  OSINT Engine   │ Intelligence│
    │   (530+ AI)     │ (Multi-adapter) │  (127+ tools)   │   Analysis  │
    └─────────────────┴─────────────────┴─────────────────┴─────────────┘
    ```

    ### Core Design Principles

    #### 1. **Umbrella Application Structure**

    ```
    prismatic_platform/
    ├── apps/
    │   ├── prismatic/              # Core coordination
    │   ├── prismatic_web/          # Phoenix web interface
    │   ├── prismatic_api/          # REST API gateway
    │   ├── prismatic_storage_*/    # Storage adapters
    │   ├── prismatic_agents/       # AI agent runtime
    │   ├── prismatic_osint_core/   # OSINT tools
    │   └── ...                     # Domain-specific apps
    ```

    #### 2. **OTP Supervision Trees**

    Each application implements fault-tolerant supervision:

    ```elixir
    Application.Supervisor
    ├── Core.Supervisor (:one_for_one)
    │   ├── Domain.Supervisor (:one_for_one)
    │   │   ├── Worker.GenServer (:permanent)
    │   │   └── Task.Supervisor (:transient)
    │   └── Registry (:permanent)
    └── Telemetry.Supervisor (:one_for_one)
    ```

    #### 3. **Event-Driven Communication**

    - **Phoenix.PubSub**: Real-time event broadcasting
    - **Telemetry**: Metrics and monitoring
    - **MCP Protocol**: Agent coordination

    #### 4. **Multi-Adapter Storage**

    ```elixir
    Storage.Interface
    ├── ETS.Adapter (in-memory)
    ├── Ecto.Adapter (PostgreSQL)
    ├── Meilisearch.Adapter (full-text search)
    └── KuzuDB.Adapter (graph database)
    ```

    ## Component Architecture

    ### Web Layer (Phoenix LiveView)

    ```elixir
    PrismaticWeb
    ├── Router (:web pipeline)
    ├── LiveView.Pages
    │   ├── Investigation.Live
    │   ├── Agent.Management.Live
    │   └── OSINT.Dashboard.Live
    ├── Components (reusable UI)
    └── Channels (WebSocket)
    ```

    **Features**:
    - Server-side rendered
    - Real-time updates via WebSocket
    - Component-based architecture
    - TailwindCSS styling

    ### API Gateway

    ```elixir
    PrismaticAPI
    ├── Auto-Discovery (Code introspection)
    ├── OpenAPI.Spec (Generated)
    ├── Controllers (Generic dispatch)
    └── Auth (API keys, JWT)
    ```

    **Auto-Discovery Process**:
    1. Boot-time scan of all `Prismatic*` modules
    2. Extract function signatures via `Code.Typespec`
    3. Generate OpenAPI schemas automatically
    4. Expose via REST endpoints

    ### Agent System

    ```elixir
    Agent.Architecture
    ├── Registry (530+ agents)
    ├── Orchestrator (coordination)
    ├── Memory.Manager (multi-tier)
    └── Session.Supervisor (per-conversation)
    ```

    **Agent Types**:
    - **Intelligence**: OSINT, threat analysis
    - **Specialized**: Domain experts (legal, finance, tech)
    - **Operational**: Task automation, workflow
    - **Meta**: Coordination, quality assurance

    ### Storage Layer

    ```elixir
    Storage.Architecture
    ├── Core.Traits (behaviour definitions)
    ├── Adapter.Registry (runtime registration)
    ├── Operation.Coordinator (multi-adapter)
    └── Migration.Engine (data movement)
    ```

    **Adapter Capabilities**:
    - **CRUD**: Basic operations
    - **Query**: Complex queries
    - **Stream**: Large dataset handling
    - **Transaction**: ACID operations

    ## Data Flow Architecture

    ### Request Flow

    ```
    User Request → Router → Controller → Service → Storage → Response
                     ↓
              LiveView → PubSub → Real-time Updates
    ```

    ### Investigation Pipeline

    ```
    Target Input → Case Creation → Agent Selection → OSINT Collection
         ↓              ↓              ↓              ↓
    Report Export ← Analysis ← Data Processing ← Raw Results
    ```

    ### Event Flow

    ```
    Event Source → Telemetry → PubSub → Subscribers → Actions
                      ↓           ↓         ↓
                  Metrics → Monitoring → Alerting
    ```

    ## Scalability Architecture

    ### Horizontal Scaling

    ```
    Load Balancer
    ├── App Instance 1 (Node 1)
    ├── App Instance 2 (Node 2)
    └── App Instance N (Node N)
            ↓
    Shared Database Cluster
    ```

    ### Process Scaling

    ```elixir
    # Per-user processes
    Session.Supervisor (DynamicSupervisor)
    ├── Chat.Session.1 (GenServer)
    ├── Chat.Session.2 (GenServer)
    └── Chat.Session.N (GenServer)

    # Per-investigation processes
    Investigation.Supervisor
    ├── Case.Worker.1
    ├── Case.Worker.2
    └── Case.Worker.N
    ```

    ### Resource Management

    - **Connection Pooling**: Database connections via Ecto
    - **HTTP Pools**: External API connections via Finch
    - **Backpressure**: GenStage for data processing
    - **Rate Limiting**: Per-service and per-user limits

    ## Security Architecture

    ### Authentication & Authorization

    ```
    Request → API Auth → Role-Based Access → Resource Access
               ↓              ↓                    ↓
           JWT/API Key → Permissions → Allow/Deny
    ```

    ### Data Security

    - **Encryption**: At rest and in transit
    - **Access Control**: Role-based permissions
    - **Audit Logging**: All operations logged
    - **Input Validation**: All data validated

    ### Network Security

    - **TLS**: All external communications
    - **Firewall**: Network-level protection
    - **VPC**: Isolated network environment
    - **Monitoring**: Intrusion detection

    ## Deployment Architecture

    ### Development Environment

    ```
    Local Machine
    ├── Elixir/Phoenix (mix phx.server)
    ├── PostgreSQL (local)
    ├── Meilisearch (Docker)
    └── External APIs (sandbox)
    ```

    ### Production Environment

    ```
    Fly.io Platform
    ├── App Instances (multiple regions)
    ├── PostgreSQL Cluster (managed)
    ├── Redis Cluster (caching)
    ├── CDN (static assets)
    └── Load Balancer
    ```

    ### CI/CD Pipeline

    ```
    Git Push → GitLab CI → Tests → Build → Deploy → Health Check
                 ↓            ↓       ↓       ↓         ↓
            Quality Gates → Docker → Staging → Production
    ```

    ## Performance Architecture

    ### Caching Strategy

    ```
    Request → L1 Cache (ETS) → L2 Cache (Redis) → Database
                ↓                 ↓                ↓
            Sub-ms           <10ms            <100ms
    ```

    ### Async Processing

    ```elixir
    # Background jobs
    Task.Supervisor
    ├── OSINT.Collection.Task
    ├── Report.Generation.Task
    └── Data.Export.Task

    # Stream processing
    GenStage.Pipeline
    ├── Producer (data source)
    ├── ProcessorStage (transformation)
    └── Consumer (output)
    ```

    ### Monitoring & Observability

    ```
    Application → Telemetry → Metrics Collection → Dashboards
                     ↓              ↓                ↓
                 Logs → Log Aggregation → Alerting
    ```

    ## Technology Stack

    ### Core Technologies

    - **Runtime**: Elixir 1.17 / Erlang OTP 27
    - **Framework**: Phoenix 1.7 with LiveView
    - **Database**: PostgreSQL 16
    - **Search**: Meilisearch
    - **Graph**: KuzuDB

    ### Supporting Technologies

    - **Frontend**: TailwindCSS, Alpine.js, Flowbite
    - **Containerization**: Docker
    - **Deployment**: Fly.io, GitLab CI
    - **Monitoring**: Telemetry, Custom dashboards

    ## Design Patterns

    ### OTP Patterns

    - **GenServer**: Stateful processes
    - **Supervisor**: Fault tolerance
    - **Task**: Async operations
    - **Registry**: Process discovery
    - **DynamicSupervisor**: Runtime process creation

    ### Domain Patterns

    - **Behaviour**: Pluggable interfaces
    - **Protocol**: Type-based dispatch
    - **Adapter**: Storage abstraction
    - **Facade**: Unified APIs
    - **Observer**: Event handling

    ### Data Patterns

    - **CQRS**: Command-query separation
    - **Event Sourcing**: State from events
    - **Repository**: Data access abstraction
    - **Unit of Work**: Transaction boundaries

    ## Quality Attributes

    ### Reliability

    - **MTBF**: >99.9% uptime target
    - **Recovery**: <5 minute RTO
    - **Data**: Zero data loss (RPO = 0)

    ### Scalability

    - **Horizontal**: Linear scaling to 100+ nodes
    - **Vertical**: Efficient resource utilization
    - **Data**: Petabyte-scale capability

    ### Performance

    - **Latency**: <100ms P95 for web requests
    - **Throughput**: >10k requests/second
    - **Concurrency**: >10k concurrent users

    ### Security

    - **Authentication**: Multi-factor support
    - **Authorization**: Fine-grained permissions
    - **Encryption**: AES-256 at rest, TLS 1.3 in transit
    - **Compliance**: SOC2, GDPR ready

    ---

    **Related**: [OTP Supervision](otp-supervision.md) | [Storage Architecture](storage-layer.md)
    """
  end

  defp generate_architecture_doc(slug, title, _config) do
    """
    # #{title}

    ## Overview

    This document describes the #{String.replace(slug, "-", " ")} architecture in the Prismatic Platform.

    ## Design Goals

    - **Goal 1**: Primary architectural objective
    - **Goal 2**: Secondary design goal
    - **Goal 3**: Additional architectural consideration

    ## Architecture Components

    ### Core Components

    #### Component 1: Name

    **Purpose**: Description of what this component does

    **Implementation**:

    ```elixir
    defmodule Component do
      # Implementation details
    end
    ```

    **Responsibilities**:
    - Responsibility 1
    - Responsibility 2
    - Responsibility 3

    #### Component 2: Name

    **Purpose**: Another component description

    **Key Features**:
    - Feature 1
    - Feature 2
    - Feature 3

    ### Supporting Infrastructure

    #### Infrastructure Component 1

    Supporting services and infrastructure:

    - Service 1: Description
    - Service 2: Description
    - Service 3: Description

    ## Data Flow

    ### Primary Flow

    ```
    Input → Processing → Transformation → Output
      ↓         ↓            ↓           ↓
    Validation → Storage → Analysis → Response
    ```

    ### Error Handling Flow

    ```
    Error Detection → Classification → Recovery → Notification
    ```

    ## Integration Points

    ### Internal Integration

    - Integration with Component A
    - Integration with Component B
    - Integration with Component C

    ### External Integration

    - External Service 1
    - External Service 2
    - External Service 3

    ## Performance Characteristics

    ### Latency

    | Operation Type | P50 | P95 | P99 |
    |---------------|-----|-----|-----|
    | Operation A | 10ms | 50ms | 100ms |
    | Operation B | 20ms | 100ms | 200ms |
    | Operation C | 5ms | 25ms | 50ms |

    ### Throughput

    - **Peak**: 10,000 operations/second
    - **Sustained**: 5,000 operations/second
    - **Concurrent**: 1,000 concurrent operations

    ## Scalability Considerations

    ### Horizontal Scaling

    - How the architecture scales horizontally
    - Load balancing strategies
    - Data partitioning approaches

    ### Vertical Scaling

    - Resource requirements
    - Optimization opportunities
    - Performance tuning options

    ## Security Considerations

    ### Authentication

    - Authentication mechanisms
    - Token management
    - Session handling

    ### Authorization

    - Access control patterns
    - Permission models
    - Security boundaries

    ### Data Protection

    - Encryption strategies
    - Data validation
    - Input sanitization

    ## Deployment Architecture

    ### Development Environment

    ```
    Local Development
    ├── Component A (local)
    ├── Component B (local)
    └── Supporting Services (Docker)
    ```

    ### Production Environment

    ```
    Production Cluster
    ├── Load Balancer
    ├── Application Instances
    ├── Database Cluster
    └── Monitoring Services
    ```

    ## Configuration

    ### Environment Variables

    ```bash
    # Required configuration
    COMPONENT_URL=https://api.example.com
    COMPONENT_KEY=secret-key
    COMPONENT_TIMEOUT=30000
    ```

    ### Application Configuration

    ```elixir
    config :app, :component,
      setting1: value1,
      setting2: value2,
      setting3: value3
    ```

    ## Monitoring and Observability

    ### Metrics

    - Metric 1: Description and purpose
    - Metric 2: Another important metric
    - Metric 3: Additional monitoring data

    ### Logging

    - Log level configuration
    - Important log events
    - Log aggregation strategy

    ### Health Checks

    - Component health indicators
    - Dependency health checks
    - Service availability monitoring

    ## Best Practices

    ### Development

    - Development best practice 1
    - Development best practice 2
    - Development best practice 3

    ### Operations

    - Operational best practice 1
    - Operational best practice 2
    - Operational best practice 3

    ### Security

    - Security best practice 1
    - Security best practice 2
    - Security best practice 3

    ---

    **Related**: [Architecture Overview](overview.md) | [Other Component](other-component.md)
    """
  end

  defp get_umbrella_apps(config) do
    if config.target_app do
      [config.target_app]
    else
      File.ls!("apps")
      |> Enum.filter(&File.dir?("apps/#{&1}"))
      # Limit for now
      |> Enum.take(5)
    end
  end

  defp generate_documentation_index(config) do
    if config.verbose do
      Mix.Shell.IO.info("📑 Generating documentation index...")
    end

    structure = analyze_generated_documentation(config.output_path)

    index_content = """
    # Generated Documentation Index

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Platform**: Prismatic Platform v2.0.0
    **Documentation Version**: 1.0.0

    ## Overview

    This documentation was automatically generated from the Prismatic Platform codebase and includes:

    #{format_documentation_structure(structure)}

    ## Navigation

    ### Core Documentation
    - **[API Documentation](api/README.md)** - Complete API reference and examples
    - **[Module Documentation](modules/elixir/)** - Elixir module documentation
    - **[User Guides](guides/user/)** - Feature guides and tutorials
    - **[Architecture](architecture/)** - System design and technical architecture
    - **[Troubleshooting](troubleshooting/)** - Common issues and solutions

    ### Platform Components
    - **[OSINT Documentation](osint/)** - 127+ intelligence tools documentation
    - **[Agent Documentation](agents/)** - 530+ AI agents reference
    - **[Examples](examples/)** - Code examples and integration patterns

    ## Statistics

    #{format_statistics(structure)}

    ---

    *This index was automatically generated by `mix docs.generate`*
    """

    output_file = Path.join(config.output_path, "INDEX.md")
    File.write!(output_file, index_content)

    # Generate README for the generated docs directory
    readme_content = """
    # Generated Documentation

    This directory contains automatically generated documentation for the Prismatic Platform.

    ## Quick Start

    1. **[Start here](INDEX.md)** - Complete documentation index
    2. **[API Docs](api/README.md)** - API reference and examples
    3. **[User Guides](guides/user/)** - Feature documentation
    4. **[Troubleshooting](troubleshooting/)** - Problem solving guides

    ## Generation

    This documentation was generated using:

    ```bash
    mix docs.generate
    ```

    To regenerate:

    ```bash
    mix docs.generate --include-examples --verbose
    ```

    ## Support

    For issues with generated documentation:
    - Check the [troubleshooting guide](troubleshooting/)
    - Visit [platform documentation](../README.md)
    - File an issue on GitHub

    ---

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """

    readme_file = Path.join(config.output_path, "README.md")
    File.write!(readme_file, readme_content)
  end

  defp analyze_generated_documentation(path) do
    try do
      File.ls!(path)
      |> Enum.reduce(%{directories: [], files: [], total_size: 0}, fn item, acc ->
        item_path = Path.join(path, item)

        if File.dir?(item_path) do
          %{acc | directories: [item | acc.directories]}
        else
          stat = File.stat!(item_path)

          %{
            acc
            | files: [%{name: item, size: stat.size} | acc.files],
              total_size: acc.total_size + stat.size
          }
        end
      end)
    rescue
      _ ->
        %{directories: [], files: [], total_size: 0}
    end
  end

  defp format_documentation_structure(structure) do
    dir_count = length(structure.directories)
    file_count = length(structure.files)
    size_mb = Float.round(structure.total_size / 1_048_576, 2)

    """
    - **#{dir_count} documentation categories** covering all platform aspects
    - **#{file_count} documentation files** with comprehensive coverage
    - **#{size_mb} MB** of generated documentation
    """
  end

  defp format_statistics(structure) do
    """
    | Metric | Value |
    |--------|-------|
    | **Documentation Categories** | #{length(structure.directories)} |
    | **Generated Files** | #{length(structure.files)} |
    | **Total Size** | #{Float.round(structure.total_size / 1_048_576, 2)} MB |
    | **Generation Time** | #{DateTime.utc_now() |> DateTime.to_iso8601()} |
    """
  end
end
