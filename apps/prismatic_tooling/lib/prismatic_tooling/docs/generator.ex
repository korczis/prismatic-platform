defmodule PrismaticTooling.Docs.Generator do
  @moduledoc """
  Documentation template generation for Prismatic Platform applications.

  This module generates README.md and CLAUDE.md files for applications
  that are missing them, using intelligent templates based on app analysis.
  """

  @apps_path "apps"

  @doc """
  Generates missing documentation files for all applications.

  ## Options

  - `:apps` - Specific apps to generate for (default: all missing)
  - `:dry_run` - Preview what would be generated (default: false)
  - `:overwrite` - Replace existing files (default: false)

  ## Returns

  - `{:ok, generated_files}` - List of generated file paths
  """
  @spec generate_missing(keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def generate_missing(opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    overwrite = Keyword.get(opts, :overwrite, false)
    apps = Keyword.get(opts, :apps, nil)

    target_apps =
      if apps do
        apps
      else
        list_apps_with_missing_docs()
      end

    generated =
      target_apps
      |> Enum.flat_map(fn app_name ->
        generate_for_app(app_name, dry_run, overwrite)
      end)

    {:ok, generated}
  end

  @doc """
  Generates documentation for a specific application.

  ## Parameters

  - `app_name` - Name of the application
  - `dry_run` - Preview what would be generated
  - `overwrite` - Replace existing files

  ## Returns

  - List of generated file paths
  """
  @spec generate_for_app(String.t(), boolean(), boolean()) :: [String.t()]
  def generate_for_app(app_name, dry_run \\ false, overwrite \\ false) do
    app_path = Path.join(@apps_path, app_name)
    generated = []

    # Generate README.md if missing or overwrite enabled
    readme_path = Path.join(app_path, "README.md")

    generated =
      if overwrite or not File.exists?(readme_path) do
        content = generate_readme(app_name, app_path)

        if dry_run do
          IO.puts("Would generate: #{readme_path}")
        else
          File.write!(readme_path, content)
        end

        [readme_path | generated]
      else
        generated
      end

    # Generate CLAUDE.md if missing or overwrite enabled
    claude_path = Path.join(app_path, "CLAUDE.md")

    generated =
      if overwrite or not File.exists?(claude_path) do
        content = generate_claude_md(app_name, app_path)

        if dry_run do
          IO.puts("Would generate: #{claude_path}")
        else
          File.write!(claude_path, content)
        end

        [claude_path | generated]
      else
        generated
      end

    Enum.reverse(generated)
  end

  @doc """
  Generates a README.md template for an application.

  Analyzes the application's mix.exs and source files to create
  a context-aware template.
  """
  @spec generate_readme(String.t(), String.t()) :: String.t()
  def generate_readme(app_name, app_path) do
    app_info = analyze_app(app_name, app_path)
    module_name = app_info.module_name

    """
    # #{module_name}

    #{app_info.description}

    ## Overview

    `#{app_name}` is part of the Prismatic Platform umbrella application.
    #{generate_overview_content(app_info)}

    ## Installation

    This application is part of the Prismatic Platform umbrella. To use it:

    1. Add as a dependency in your app's `mix.exs`:

    ```elixir
    defp deps do
      [
        {:#{app_name}, in_umbrella: true}
      ]
    end
    ```

    2. Ensure it's started in your application:

    ```elixir
    def application do
      [
        extra_applications: [:logger, :#{app_name}]
      ]
    end
    ```

    ## Usage

    #{generate_usage_section(app_info)}

    ## Configuration

    #{generate_config_section(app_name)}

    ## Dependencies

    #{generate_deps_section(app_info)}

    ## Testing

    ```bash
    # Run tests for this app
    mix test apps/#{app_name}/test

    # Run with coverage
    mix test apps/#{app_name}/test --cover
    ```

    ## Documentation

    - [CLAUDE.md](CLAUDE.md) - Developer guide
    - [Platform CLAUDE.md](../../CLAUDE.md) - Platform documentation

    ## License

    Copyright (c) #{Date.utc_today().year} Prismatic Platform. All rights reserved.
    """
  end

  @doc """
  Generates a CLAUDE.md developer guide for an application.

  Provides detailed developer documentation including architecture,
  code patterns, and integration guidance.
  """
  @spec generate_claude_md(String.t(), String.t()) :: String.t()
  def generate_claude_md(app_name, app_path) do
    app_info = analyze_app(app_name, app_path)
    module_name = app_info.module_name

    """
    # CLAUDE.md - #{module_name}

    ## Overview

    `#{app_name}` provides #{app_info.purpose_guess} for the Prismatic Platform.

    ## Purpose

    This application serves as:

    #{generate_purpose_list(app_info)}

    ## Architecture

    ### Key Components

    #{generate_architecture_section(app_info)}

    ### Directory Structure

    ```
    #{app_name}/
    ├── lib/
    │   ├── #{app_name}.ex           # Main module
    │   └── #{app_name}/             # Implementation modules
    ├── test/
    │   └── #{app_name}_test.exs     # Test files
    ├── mix.exs                       # Project configuration
    ├── README.md                     # User documentation
    └── CLAUDE.md                     # This file
    ```

    ## Code Patterns

    ### Module Naming

    All modules in this application follow the pattern:

    ```elixir
    defmodule #{module_name}.Component do
      @moduledoc \"\"\"
      Description of the component.
      \"\"\"
    end
    ```

    ### Error Handling

    This application uses the standard Prismatic error handling pattern:

    ```elixir
    {:ok, result} | {:error, reason}
    ```

    ### Testing

    Tests should follow the pattern:

    ```elixir
    defmodule #{module_name}Test do
      use ExUnit.Case, async: true

      describe "function_name/arity" do
        test "expected behavior" do
          # Test implementation
        end
      end
    end
    ```

    ## Integration

    ### With Other Prismatic Apps

    #{generate_integration_section(app_info)}

    ### API Reference

    #{generate_api_reference(app_info)}

    ## Development

    ### Running Locally

    ```bash
    # Start IEx with the app
    iex -S mix

    # Run specific tests
    mix test apps/#{app_name}/test/#{app_name}_test.exs
    ```

    ### Common Tasks

    ```bash
    # Format code
    mix format apps/#{app_name}/**/*.ex

    # Check for issues
    mix credo apps/#{app_name}

    # Generate documentation
    mix docs
    ```

    ## Related Documentation

    - [README.md](README.md) - User documentation
    - [Platform CLAUDE.md](../../CLAUDE.md) - Platform-wide guidelines
    - [Quality Gates](../../.claude/protocols/CANONICAL-ENFORCEMENT-PROTOCOL.md) - Quality enforcement

    ---

    **Last Updated**: #{Date.utc_today() |> Date.to_iso8601()}
    **Version**: 1.0.0
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp list_apps_with_missing_docs do
    @apps_path
    |> File.ls!()
    |> Enum.filter(fn name ->
      path = Path.join(@apps_path, name)

      File.dir?(path) and
        File.exists?(Path.join(path, "mix.exs")) and
        (not File.exists?(Path.join(path, "README.md")) or
           not File.exists?(Path.join(path, "CLAUDE.md")))
    end)
  end

  defp analyze_app(app_name, app_path) do
    mix_exs_path = Path.join(app_path, "mix.exs")

    mix_config =
      if File.exists?(mix_exs_path) do
        parse_mix_exs(mix_exs_path)
      else
        %{}
      end

    # Analyze source files
    lib_path = Path.join(app_path, "lib")
    source_files = list_source_files(lib_path)
    modules = extract_modules(source_files)
    exports = extract_public_functions(source_files)

    # Determine app category
    category = categorize_app(app_name)

    %{
      name: app_name,
      module_name: module_name_from_app(app_name),
      description: Map.get(mix_config, :description, "A Prismatic Platform application."),
      deps: Map.get(mix_config, :deps, []),
      umbrella_deps: extract_umbrella_deps(Map.get(mix_config, :deps, [])),
      source_files: source_files,
      modules: modules,
      exports: exports,
      category: category,
      purpose_guess: guess_purpose(app_name, category)
    }
  end

  defp parse_mix_exs(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          description: extract_mix_field(content, :description),
          deps: extract_deps_from_mix(content)
        }

      {:error, _} ->
        %{}
    end
  end

  defp extract_mix_field(content, :description) do
    case Regex.run(~r/description:\s*"([^"]+)"/, content) do
      [_, desc] -> desc
      _ -> nil
    end
  end

  defp extract_deps_from_mix(content) do
    case Regex.run(~r/defp deps do\s*\[(.*?)\]\s*end/s, content) do
      [_, deps_content] ->
        ~r/\{:(\w+),/
        |> Regex.scan(deps_content)
        |> Enum.map(fn [_, dep] -> dep end)

      _ ->
        []
    end
  end

  defp extract_umbrella_deps(deps) do
    deps
    |> Enum.filter(fn dep ->
      String.starts_with?(dep, "prismatic_") or String.starts_with?(dep, "social_")
    end)
  end

  defp list_source_files(lib_path) do
    if File.dir?(lib_path) do
      Path.wildcard(Path.join(lib_path, "**/*.ex"))
    else
      []
    end
  end

  defp extract_modules(source_files) do
    source_files
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          ~r/defmodule\s+([\w.]+)/
          |> Regex.scan(content)
          |> Enum.map(fn [_, module] -> module end)

        {:error, _} ->
          []
      end
    end)
    |> Enum.uniq()
  end

  defp extract_public_functions(source_files) do
    source_files
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          ~r/def\s+(\w+)\(/
          |> Regex.scan(content)
          |> Enum.map(fn [_, func] -> func end)
          |> Enum.reject(&String.starts_with?(&1, "_"))

        {:error, _} ->
          []
      end
    end)
    |> Enum.uniq()
    |> Enum.take(10)
  end

  defp module_name_from_app(app_name) do
    app_name
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join()
  end

  defp categorize_app(app_name) do
    cond do
      String.contains?(app_name, "storage") -> :storage
      String.contains?(app_name, "osint") -> :osint
      String.contains?(app_name, "web") -> :web
      String.contains?(app_name, "crawler") -> :crawler
      String.contains?(app_name, "agent") -> :agents
      String.contains?(app_name, "core") -> :core
      String.contains?(app_name, "detection") -> :detection
      String.contains?(app_name, "social") -> :social
      String.contains?(app_name, "lean") or String.contains?(app_name, "logic") -> :verification
      String.contains?(app_name, "mcp") or String.contains?(app_name, "claude") -> :ai
      String.contains?(app_name, "audit") or String.contains?(app_name, "compliance") -> :compliance
      true -> :general
    end
  end

  defp guess_purpose(app_name, category) do
    case category do
      :storage -> "storage and persistence capabilities"
      :osint -> "open source intelligence gathering and analysis"
      :web -> "web interface and LiveView components"
      :crawler -> "web crawling and data extraction"
      :agents -> "autonomous agent capabilities"
      :core -> "foundational shared functionality"
      :detection -> "pattern detection and analysis"
      :social -> "social media integration"
      :verification -> "formal verification and logic"
      :ai -> "AI and LLM integration"
      :compliance -> "compliance and audit functionality"
      _ -> "specialized functionality for #{String.replace(app_name, "_", " ")}"
    end
  end

  defp generate_overview_content(app_info) do
    case app_info.category do
      :storage -> "It provides data persistence and retrieval capabilities."
      :osint -> "It enables open source intelligence gathering from various sources."
      :web -> "It provides the web interface and user interactions."
      :crawler -> "It handles web crawling and data extraction tasks."
      :agents -> "It implements autonomous agent behaviors and coordination."
      :core -> "It contains shared functionality used across the platform."
      _ -> "It provides #{app_info.purpose_guess}."
    end
  end

  defp generate_usage_section(app_info) do
    module = app_info.module_name

    if length(app_info.exports) > 0 do
      funcs =
        app_info.exports
        |> Enum.take(3)
        |> Enum.map(fn f -> "#{module}.#{f}(...)" end)
        |> Enum.join("\n")

      """
      ```elixir
      # Basic usage
      alias #{module}

      #{funcs}
      ```

      See the module documentation for detailed API reference.
      """
    else
      """
      ```elixir
      # Basic usage
      alias #{module}

      # Refer to module documentation for available functions
      ```
      """
    end
  end

  defp generate_config_section(app_name) do
    """
    Configuration can be set in `config/config.exs`:

    ```elixir
    config :#{app_name},
      option: :value
    ```

    See the application module documentation for available options.
    """
  end

  defp generate_deps_section(app_info) do
    if length(app_info.umbrella_deps) > 0 do
      deps =
        app_info.umbrella_deps
        |> Enum.map(fn d -> "- `#{d}`" end)
        |> Enum.join("\n")

      """
      ### Umbrella Dependencies

      #{deps}
      """
    else
      "No umbrella dependencies."
    end
  end

  defp generate_purpose_list(app_info) do
    purposes =
      case app_info.category do
        :storage ->
          [
            "Data persistence layer",
            "Storage adapter implementations",
            "Query optimization"
          ]

        :osint ->
          [
            "Intelligence gathering from open sources",
            "Data normalization and enrichment",
            "Source-specific adapters"
          ]

        :web ->
          [
            "Phoenix LiveView components",
            "User interface rendering",
            "WebSocket handling"
          ]

        :core ->
          [
            "Shared schemas and types",
            "Common behaviors and protocols",
            "Utility functions"
          ]

        _ ->
          [
            "Core functionality for #{app_info.purpose_guess}",
            "Integration with platform services",
            "Domain-specific logic"
          ]
      end

    purposes
    |> Enum.map(fn p -> "- #{p}" end)
    |> Enum.join("\n")
  end

  defp generate_architecture_section(app_info) do
    if length(app_info.modules) > 0 do
      modules =
        app_info.modules
        |> Enum.take(5)
        |> Enum.map(fn m ->
          """
          #### `#{m}`

          Primary module providing core functionality.
          """
        end)
        |> Enum.join("\n")

      modules
    else
      """
      #### `#{app_info.module_name}`

      Main module providing the primary interface.
      """
    end
  end

  defp generate_integration_section(app_info) do
    if length(app_info.umbrella_deps) > 0 do
      integrations =
        app_info.umbrella_deps
        |> Enum.take(3)
        |> Enum.map(fn dep ->
          "- `#{dep}` - #{guess_integration_purpose(dep)}"
        end)
        |> Enum.join("\n")

      """
      This application integrates with:

      #{integrations}
      """
    else
      "This is a standalone application with minimal dependencies."
    end
  end

  defp guess_integration_purpose(dep) do
    cond do
      String.contains?(dep, "core") -> "Core functionality and types"
      String.contains?(dep, "storage") -> "Data persistence"
      String.contains?(dep, "web") -> "Web interface"
      String.contains?(dep, "agent") -> "Agent coordination"
      true -> "Shared functionality"
    end
  end

  defp generate_api_reference(app_info) do
    if length(app_info.exports) > 0 do
      funcs =
        app_info.exports
        |> Enum.take(5)
        |> Enum.map(fn f -> "- `#{app_info.module_name}.#{f}/N` - Function description" end)
        |> Enum.join("\n")

      """
      ### Primary Functions

      #{funcs}

      See `mix docs` for complete API documentation.
      """
    else
      "See module documentation for API reference."
    end
  end
end
