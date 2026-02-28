defmodule Mix.Tasks.Context.Chatgpt do
  @moduledoc """
  Generates a comprehensive context package for ChatGPT.

  This task creates a zip file containing all relevant documentation, source code,
  configuration files, and analysis reports to provide ChatGPT with complete
  context about the Prismatic Platform.

  ## Usage

      mix context.chatgpt
      mix context.chatgpt --output custom_name.zip
      mix context.chatgpt --max-size 50MB

  ## Options

    * `--output` - Custom output filename (default: prismatic_chatgpt_context.zip)
    * `--max-size` - Maximum size limit in MB (default: 95MB to stay under 100MB)
    * `--include-deps` - Include key dependency documentation (default: false)
    * `--include-tests` - Include test files for context (default: true)
    * `--verbose` - Show detailed progress (default: false)

  """

  use Mix.Task
  require Logger

  @shortdoc "Generates comprehensive context package for ChatGPT"

  @default_output "prismatic_chatgpt_context.zip"
  @default_max_size_mb 95
  @mb_to_bytes 1_048_576

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {options, _, _} =
      OptionParser.parse(args,
        switches: [
          output: :string,
          max_size: :string,
          include_deps: :boolean,
          include_tests: :boolean,
          verbose: :boolean
        ],
        aliases: [
          o: :output,
          s: :max_size,
          d: :include_deps,
          t: :include_tests,
          v: :verbose
        ]
      )

    output_file = Map.get(options, :output) || @default_output
    max_size_mb = parse_size(Map.get(options, :max_size)) || @default_max_size_mb
    max_size_bytes = max_size_mb * @mb_to_bytes
    include_deps = Map.get(options, :include_deps, false)
    include_tests = Map.get(options, :include_tests, true)
    verbose = Map.get(options, :verbose, false)

    Mix.shell().info("🎯 Creating comprehensive ChatGPT context package...")
    Mix.shell().info("📦 Output: #{output_file}")
    Mix.shell().info("📏 Max size: #{max_size_mb}MB")

    context_dir = "chatgpt_context_#{System.system_time(:second)}"

    try do
      # Create temporary directory
      File.mkdir_p!(context_dir)

      current_size = 0
      current_size = copy_core_files(context_dir, current_size, max_size_bytes, verbose)
      current_size = copy_documentation(context_dir, current_size, max_size_bytes, verbose)
      current_size = copy_source_code(context_dir, current_size, max_size_bytes, verbose)
      current_size = copy_configuration(context_dir, current_size, max_size_bytes, verbose)
      current_size = copy_analysis_context(context_dir, current_size, max_size_bytes, verbose)

      current_size =
        if include_tests do
          copy_test_files(context_dir, current_size, max_size_bytes, verbose)
        else
          current_size
        end

      _current_size =
        if include_deps do
          copy_key_dependencies(context_dir, current_size, max_size_bytes, verbose)
        else
          current_size
        end

      # Create the comprehensive summary
      create_comprehensive_summary(context_dir, verbose)

      # Create zip file
      create_zip_file(context_dir, output_file, verbose)

      # Report final statistics
      final_size = File.stat!(output_file).size
      compression_ratio = (current_size - final_size) / current_size * 100

      Mix.shell().info("✅ Context package created successfully!")
      Mix.shell().info("📊 Final size: #{format_size(final_size)}")
      Mix.shell().info("🗜️  Compression: #{Float.round(compression_ratio, 1)}%")
      Mix.shell().info("📁 Location: #{Path.absname(output_file)}")
    after
      # Clean up temporary directory
      File.rm_rf!(context_dir)
    end
  end

  defp copy_core_files(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("📄 Copying core documentation files...", verbose)

    core_files = [
      {"CLAUDE.md", "MAIN_PROJECT_DOCUMENTATION.md"},
      {"README.md", "PROJECT_README.md"},
      {"mix.exs", "PROJECT_CONFIGURATION.exs"},
      {"apps/prismatic_storage_core/CLAUDE.md", "STORAGE_CORE_DOCUMENTATION.md"},
      {"apps/prismatic/CLAUDE.md", "MAIN_API_DOCUMENTATION.md"},
      {"apps/prismatic_web/CLAUDE.md", "WEB_INTERFACE_DOCUMENTATION.md"},
      {"apps/prismatic_storage_ets/CLAUDE.md", "ETS_ADAPTER_DOCUMENTATION.md"}
    ]

    Enum.reduce(core_files, current_size, fn {source, dest}, acc_size ->
      if acc_size >= max_size,
        do: acc_size,
        else:
          copy_file_if_exists(source, Path.join(context_dir, dest), acc_size, max_size, verbose)
    end)
  end

  defp copy_documentation(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("📚 Copying all documentation files...", verbose)

    # Find all markdown files
    markdown_files =
      find_files(".", ["**/*.md"], [
        "deps/**",
        "**/node_modules/**",
        "**/_build/**",
        "**/assets/node_modules/**"
      ])

    docs_dir = Path.join(context_dir, "documentation")
    File.mkdir_p!(docs_dir)

    Enum.reduce(markdown_files, current_size, fn file, acc_size ->
      if acc_size >= max_size do
        acc_size
      else
        relative_path = Path.relative_to_cwd(file)
        dest_path = Path.join(docs_dir, String.replace(relative_path, "/", "_"))
        copy_file_if_exists(file, dest_path, acc_size, max_size, verbose)
      end
    end)
  end

  defp copy_source_code(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("💻 Copying source code files...", verbose)

    source_patterns = [
      "apps/*/lib/**/*.ex",
      "apps/*/lib/**/*.exs",
      "lib/**/*.ex",
      "lib/**/*.exs"
    ]

    source_files =
      find_files(".", source_patterns, [
        "**/_build/**",
        "**/deps/**"
      ])

    source_dir = Path.join(context_dir, "source_code")
    File.mkdir_p!(source_dir)

    # Group by application for better organization
    grouped_files =
      Enum.group_by(source_files, fn file ->
        cond do
          String.contains?(file, "apps/prismatic_web") -> "web_interface"
          String.contains?(file, "apps/prismatic_storage_core") -> "storage_core"
          String.contains?(file, "apps/prismatic/") -> "main_api"
          String.contains?(file, "apps/prismatic_storage_") -> "storage_adapters"
          String.contains?(file, "lib/") -> "root_lib"
          true -> "other"
        end
      end)

    Enum.reduce(grouped_files, current_size, fn {category, files}, acc_size ->
      if acc_size >= max_size do
        acc_size
      else
        category_dir = Path.join(source_dir, category)
        File.mkdir_p!(category_dir)

        Enum.reduce(files, acc_size, fn file, file_acc_size ->
          if file_acc_size >= max_size do
            file_acc_size
          else
            filename = Path.basename(file)
            dest_path = Path.join(category_dir, filename)
            copy_file_if_exists(file, dest_path, file_acc_size, max_size, verbose)
          end
        end)
      end
    end)
  end

  defp copy_configuration(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("⚙️ Copying configuration files...", verbose)

    config_files = [
      "config/config.exs",
      "config/dev.exs",
      "config/prod.exs",
      "config/runtime.exs",
      "config/test.exs",
      "apps/prismatic_web/lib/prismatic_web/router.ex",
      "apps/prismatic_web/assets/tailwind.config.js",
      "apps/prismatic_web/assets/js/hooks.js",
      "apps/prismatic_web/assets/js/*.js"
    ]

    config_dir = Path.join(context_dir, "configuration")
    File.mkdir_p!(config_dir)

    Enum.reduce(config_files, current_size, fn pattern, acc_size ->
      if acc_size >= max_size do
        acc_size
      else
        files =
          if String.contains?(pattern, "*") do
            Path.wildcard(pattern)
          else
            [pattern]
          end

        Enum.reduce(files, acc_size, fn file, file_acc_size ->
          if file_acc_size >= max_size do
            file_acc_size
          else
            if File.exists?(file) do
              filename = Path.basename(file)
              dest_path = Path.join(config_dir, filename)
              copy_file_if_exists(file, dest_path, file_acc_size, max_size, verbose)
            else
              file_acc_size
            end
          end
        end)
      end
    end)
  end

  defp copy_analysis_context(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("📊 Copying analysis and context files...", verbose)

    if File.exists?("tmp/self") do
      analysis_dir = Path.join(context_dir, "analysis_context")
      copy_directory("tmp/self", analysis_dir, current_size, max_size, verbose)
    else
      current_size
    end
  end

  defp copy_test_files(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("🧪 Copying key test files...", verbose)

    test_patterns = [
      "test/**/*.exs",
      "apps/*/test/**/*.exs"
    ]

    test_files = find_files(".", test_patterns, ["**/_build/**"])

    # Only copy important test files (not all)
    important_tests =
      Enum.filter(test_files, fn file ->
        basename = Path.basename(file)

        String.contains?(basename, ["live", "storage", "core", "adapter"]) or
          String.ends_with?(file, "_test.exs")
      end)

    test_dir = Path.join(context_dir, "tests")
    File.mkdir_p!(test_dir)

    Enum.reduce(Enum.take(important_tests, 20), current_size, fn file, acc_size ->
      if acc_size >= max_size do
        acc_size
      else
        filename = Path.basename(file)
        dest_path = Path.join(test_dir, filename)
        copy_file_if_exists(file, dest_path, acc_size, max_size, verbose)
      end
    end)
  end

  defp copy_key_dependencies(context_dir, current_size, max_size, verbose) do
    if current_size >= max_size, do: return_size_limit(current_size)

    log_verbose("📦 Copying key dependency documentation...", verbose)

    key_deps = [
      "deps/phoenix/README.md",
      "deps/phoenix_live_view/README.md",
      "deps/ecto/README.md",
      "deps/jason/README.md",
      "deps/gen_stage/README.md"
    ]

    deps_dir = Path.join(context_dir, "key_dependencies")
    File.mkdir_p!(deps_dir)

    Enum.reduce(key_deps, current_size, fn dep_file, acc_size ->
      if acc_size >= max_size do
        acc_size
      else
        if File.exists?(dep_file) do
          filename = dep_file |> Path.dirname() |> Path.basename() |> Kernel.<>("_README.md")
          dest_path = Path.join(deps_dir, filename)
          copy_file_if_exists(dep_file, dest_path, acc_size, max_size, verbose)
        else
          acc_size
        end
      end
    end)
  end

  defp create_comprehensive_summary(context_dir, verbose) do
    log_verbose("📋 Creating comprehensive summary...", verbose)

    summary_content = """
    # Prismatic Platform - Comprehensive Context for ChatGPT

    ## 📖 Package Contents

    This context package contains comprehensive documentation and source code for the Prismatic Platform, designed to give ChatGPT complete understanding of the system.

    ### 📁 Directory Structure

    - **`MAIN_PROJECT_DOCUMENTATION.md`** - Primary project overview and architecture
    - **`documentation/`** - All markdown documentation files from the project
    - **`source_code/`** - Organized source code by application/domain
      - `web_interface/` - Phoenix LiveView components and pages
      - `storage_core/` - Core storage trait system
      - `main_api/` - Primary API and coordination layer
      - `storage_adapters/` - ETS, PostgreSQL, Meilisearch adapters
    - **`configuration/`** - Key configuration files and routing
    - **`analysis_context/`** - Self-analysis and strategic assessments
    - **`tests/`** - Key test files for understanding patterns
    - **`key_dependencies/`** - Important dependency documentation

    ## 🎯 Key System Overview

    **Prismatic Platform** is an enterprise-grade, trait-based storage abstraction layer with OSINT capabilities:

    ### 🏗️ Architecture Highlights
    - **Rust-inspired trait system** for Elixir with compile-time verification
    - **Multi-backend storage** (ETS, PostgreSQL, Meilisearch, KuzuDB, Redis)
    - **Phoenix LiveView** real-time web interface with Flowbite design system
    - **Agent coordination** for specialized AI operations

    ### 🔧 Technology Stack
    - **Backend**: Elixir 1.15+, Phoenix Framework, OTP
    - **Frontend**: Phoenix LiveView, Flowbite + TailwindCSS, Chart.js
    - **Storage**: Trait-based multi-backend abstraction
    - **Intelligence**: OSINT, financial analytics, business intelligence

    ### ✅ Recent Achievements
    - Generic enterprise system (removed company-specific UI)
    - Persistent OSINT reports with full CRUD operations
    - Enterprise-grade financial analytics dashboards
    - Clean compilation and comprehensive testing

    ## 🚀 Key Features

    ### Storage Abstraction
    ```elixir
    # Unified API across all backends
    PrismaticStorage.put(:cache, "key", data)
    PrismaticStorage.put(:database, "key", data)
    PrismaticStorage.put(:search_index, "key", data)
    ```

    ### OSINT Intelligence
    - **Persistent reports** with versioning and audit trails
    - **Email investigation** with comprehensive analysis
    - **Domain/IP analysis** with threat intelligence
    - **Social media intelligence** gathering
    - **Export capabilities** with security classifications

    ### Enterprise Analytics
    - **Financial dashboards** with real-time Chart.js visualization
    - **Revenue forecasting** and performance tracking
    - **Risk assessment** and market intelligence
    - **Business consolidation** tools

    ### Web Interface
    - **Phoenix LiveView** for real-time updates
    - **Flowbite design system** for professional UI
    - **Responsive design** with mobile-first approach
    - **Dark mode support** and accessibility

    ## 🧠 Development Patterns

    ### Agent Coordination
    - Specialized agents for different domains
    - `@agent-archer-coordinator` for system integration
    - `@agent-ui-flowbite-specialist` for UI/UX
    - `@agent-storage-architecture-expert` for data layer

    ### Code Quality
    - Comprehensive CLAUDE.md documentation
    - Property-based testing with ExUnit
    - Contract testing for storage adapters
    - Telemetry integration for monitoring

    ## 📊 Current Status

    ### ✅ Completed Features
    1. **Storage trait system** - Rust-inspired compile-time verification
    2. **Multi-backend support** - ETS, PostgreSQL, Meilisearch, KuzuDB
    3. **OSINT platform** - Persistent reports, analysis tools
    4. **Enterprise dashboards** - Financial, revenue, risk analytics
    5. **Generic UI system** - Removed company-specific references
    6. **Real-time interface** - LiveView with Chart.js integration

    ### 🔄 Development Areas
    - Prismatic Prompt Library implementation
    - Advanced export formats (PDF, Excel)
    - Multi-region replication
    - AI/ML integration for analytics

    ## 💡 Key Design Decisions

    1. **Trait-based architecture** for compile-time safety
    2. **Multi-backend strategy** for optimal storage per use case
    3. **LiveView-first** for real-time without complex JS
    4. **Flowbite design system** for professional, accessible UI
    5. **Enterprise security** with classifications and audit trails

    ## 🎲 Use Cases

    ### OSINT Operations
    - Threat intelligence gathering
    - Digital forensics investigation
    - Corporate due diligence
    - Security assessments

    ### Enterprise Analytics
    - Financial performance monitoring
    - Business intelligence dashboards
    - Risk assessment and management
    - Market analysis and positioning

    ### Storage Abstraction
    - Multi-backend data management
    - Seamless migration between storage systems
    - Performance optimization per use case
    - Vendor-agnostic architecture

    ---

    This comprehensive context provides ChatGPT with deep understanding of the Prismatic Platform's architecture, implementation, and capabilities for informed technical discussions and development guidance.

    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
    """

    summary_path = Path.join(context_dir, "COMPREHENSIVE_SUMMARY.md")
    File.write!(summary_path, summary_content)
  end

  defp create_zip_file(context_dir, output_file, verbose) do
    log_verbose("🗜️ Creating zip file...", verbose)

    # Remove existing zip file if it exists
    if File.exists?(output_file) do
      File.rm!(output_file)
    end

    # Create zip file
    case System.cmd("zip", ["-r", output_file, context_dir], stderr_to_stdout: true) do
      {_output, 0} ->
        :ok

      {error, _} ->
        Mix.raise("Failed to create zip file: #{error}")
    end
  end

  # Helper functions

  defp copy_file_if_exists(source, dest, current_size, max_size, verbose) do
    if current_size >= max_size do
      current_size
    else
      if File.exists?(source) do
        file_size = File.stat!(source).size

        if current_size + file_size <= max_size do
          File.cp!(source, dest)
          log_verbose("  ✓ #{source} -> #{dest}", verbose)
          current_size + file_size
        else
          log_verbose("  ⚠️ Skipping #{source} (size limit reached)", verbose)
          current_size
        end
      else
        current_size
      end
    end
  end

  defp copy_directory(source_dir, dest_dir, current_size, max_size, verbose) do
    if current_size >= max_size do
      current_size
    else
      File.mkdir_p!(dest_dir)

      source_dir
      |> File.ls!()
      |> Enum.reduce(current_size, fn item, acc_size ->
        if acc_size >= max_size do
          acc_size
        else
          source_path = Path.join(source_dir, item)
          dest_path = Path.join(dest_dir, item)

          if File.dir?(source_path) do
            copy_directory(source_path, dest_path, acc_size, max_size, verbose)
          else
            copy_file_if_exists(source_path, dest_path, acc_size, max_size, verbose)
          end
        end
      end)
    end
  end

  defp find_files(base_path, include_patterns, exclude_patterns) do
    include_patterns
    |> Enum.flat_map(fn pattern ->
      full_pattern = Path.join(base_path, pattern)
      Path.wildcard(full_pattern)
    end)
    |> Enum.filter(fn file ->
      not Enum.any?(exclude_patterns, fn exclude ->
        Path.wildcard(exclude) |> Enum.member?(file) or String.contains?(file, exclude)
      end)
    end)
    |> Enum.uniq()
  end

  defp parse_size(nil), do: nil

  defp parse_size(size_str) do
    case Integer.parse(size_str) do
      {size, "MB"} -> size
      {size, "mb"} -> size
      {size, ""} -> size
      _ -> nil
    end
  end

  defp format_size(bytes) when bytes >= @mb_to_bytes do
    mb = bytes / @mb_to_bytes
    "#{Float.round(mb, 1)}MB"
  end

  defp format_size(bytes) when bytes >= 1024 do
    kb = bytes / 1024
    "#{Float.round(kb, 1)}KB"
  end

  defp format_size(bytes), do: "#{bytes}B"

  defp log_verbose(message, true), do: Mix.shell().info(message)
  defp log_verbose(_, false), do: :ok

  defp return_size_limit(current_size) do
    Mix.shell().info("⚠️ Size limit reached, skipping remaining files...")
    current_size
  end
end
