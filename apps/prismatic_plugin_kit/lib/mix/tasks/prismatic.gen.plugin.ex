defmodule Mix.Tasks.Prismatic.Gen.Plugin do
  @moduledoc """
  Generates a new plugin for the Prismatic Plugin Kit framework.

  ## Usage

      mix prismatic.gen.plugin MySource --type source
      mix prismatic.gen.plugin MyValidator --type validation --app my_app
      mix prismatic.gen.plugin MyAnalyzer --type analysis --module MyApp.Plugins.CustomAnalyzer

  ## Options

  - `--type` - Plugin type: source, validation, analysis, export (required)
  - `--app` - Target application name (default: current app or :my_plugin_app)
  - `--module` - Full module name (default: generated from plugin name and app)
  - `--author` - Plugin author (default: from git config)
  - `--license` - License identifier (default: MIT)
  - `--force` - Overwrite existing files

  ## Plugin Types

  - **source** - Data collection plugins (APIs, databases, files)
  - **validation** - Data validation and transformation plugins
  - **analysis** - Data analysis and risk assessment plugins
  - **export** - Data export and formatting plugins

  ## Generated Files

  For plugin `MySource`:
  ```
  lib/my_app/plugins/my_source.ex          # Main plugin module
  test/my_app/plugins/my_source_test.exs   # Plugin tests with contract testing
  examples/my_source_example.exs           # Usage example
  ```

  ## Examples

      # Generate source plugin for API integration
      mix prismatic.gen.plugin GitHubSource --type source --author "John Doe"

      # Generate validation plugin with custom module
      mix prismatic.gen.plugin EmailValidator --type validation --module MyApp.Validators.Email

      # Generate analysis plugin for existing app
      mix prismatic.gen.plugin RiskScorer --type analysis --app risk_assessment
  """

  use Mix.Task

  alias PrismaticPluginKit.Generator.{PluginTemplate, ModuleNaming}

  @shortdoc "Generates a new Prismatic plugin"

  @plugin_types [:source, :validation, :analysis, :export]

  @switches [
    type: :string,
    app: :string,
    module: :string,
    author: :string,
    license: :string,
    force: :boolean
  ]

  @aliases [
    t: :type,
    a: :app,
    m: :module,
    f: :force
  ]

  @impl Mix.Task
  def run(args) do
    {opts, [plugin_name | _], _} =
      OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if plugin_name do
      generate_plugin(plugin_name, opts)
    else
      Mix.shell().error("Plugin name is required")
      show_help()
    end
  end

  defp generate_plugin(plugin_name, opts) do
    with :ok <- validate_options(opts),
         {:ok, config} <- build_config(plugin_name, opts),
         :ok <- ensure_directories(config),
         :ok <- generate_files(config) do
      show_success_message(config)
    else
      {:error, reason} -> Mix.shell().error("Error: #{reason}")
    end
  end

  defp validate_options(opts) do
    case Keyword.get(opts, :type) do
      nil ->
        {:error,
         "Plugin type is required. Use --type with one of: #{Enum.join(@plugin_types, ", ")}"}

      type_str ->
        try do
          type = String.to_existing_atom(type_str)

          if type in @plugin_types do
            :ok
          else
            {:error,
             "Invalid plugin type '#{type}'. Must be one of: #{Enum.join(@plugin_types, ", ")}"}
          end
        rescue
          ArgumentError ->
            {:error,
             "Invalid plugin type '#{type_str}'. Must be one of: #{Enum.join(@plugin_types, ", ")}"}
        end
    end
  end

  defp build_config(plugin_name, opts) do
    type = String.to_existing_atom(Keyword.fetch!(opts, :type))
    app_name = determine_app_name(opts)
    module_name = determine_module_name(plugin_name, app_name, opts)

    config = %{
      plugin_name: plugin_name,
      type: type,
      app_name: app_name,
      module_name: module_name,
      module_path: ModuleNaming.module_to_path(module_name),
      test_path: ModuleNaming.module_to_test_path(module_name),
      example_path: ModuleNaming.module_to_example_path(plugin_name),
      author: determine_author(opts),
      license: Keyword.get(opts, :license, "MIT"),
      force: Keyword.get(opts, :force, false),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, config}
  end

  defp determine_app_name(opts) do
    case Keyword.get(opts, :app) do
      nil ->
        # Try to determine from current context
        case Mix.Project.get() do
          nil -> :my_plugin_app
          project -> project.project()[:app] || :my_plugin_app
        end

      app_str ->
        String.to_existing_atom(app_str)
    end
  end

  defp determine_module_name(plugin_name, app_name, opts) do
    case Keyword.get(opts, :module) do
      nil ->
        app_module = ModuleNaming.app_to_module(app_name)
        plugin_module = ModuleNaming.name_to_module(plugin_name)
        "#{app_module}.Plugins.#{plugin_module}"

      module_str ->
        module_str
    end
  end

  defp determine_author(opts) do
    case Keyword.get(opts, :author) do
      nil ->
        # Try to get from git config
        case System.cmd("git", ["config", "user.name"], stderr_to_stdout: true) do
          {name, 0} -> String.trim(name)
          _ -> "Plugin Developer"
        end

      author ->
        author
    end
  end

  defp ensure_directories(config) do
    directories = [
      Path.dirname(config.module_path),
      Path.dirname(config.test_path),
      Path.dirname(config.example_path)
    ]

    Enum.each(directories, &File.mkdir_p!/1)

    :ok
  end

  defp generate_files(config) do
    files = [
      {config.module_path, PluginTemplate.generate_plugin_module(config)},
      {config.test_path, PluginTemplate.generate_test_module(config)},
      {config.example_path, PluginTemplate.generate_example_module(config)}
    ]

    Enum.each(files, fn {path, content} ->
      if File.exists?(path) and not config.force do
        Mix.shell().info("File #{path} already exists, skipping (use --force to overwrite)")
      else
        File.write!(path, content)
        Mix.shell().info("* creating #{path}")
      end
    end)

    :ok
  end

  defp show_success_message(config) do
    Mix.shell().info("""

    Plugin #{config.plugin_name} generated successfully!

    Generated files:
    * #{config.module_path}
    * #{config.test_path}
    * #{config.example_path}

    Next steps:
    1. Implement the required callbacks in #{config.module_name}
    2. Add your plugin-specific configuration schema
    3. Run tests: mix test #{config.test_path}
    4. Try the example: mix run #{config.example_path}

    Plugin type: #{config.type}
    Module: #{config.module_name}
    Author: #{config.author}
    License: #{config.license}

    For documentation, see:
    https://hexdocs.pm/prismatic_plugin_kit/PrismaticPluginKit.Behaviours.#{String.capitalize(to_string(config.type))}.html
    """)
  end

  defp show_help do
    Mix.shell().info("""
    Usage: mix prismatic.gen.plugin PLUGIN_NAME --type TYPE [OPTIONS]

    Required:
      PLUGIN_NAME     Name of the plugin (e.g., MySource, GitHubAdapter)
      --type TYPE     Plugin type: source, validation, analysis, export

    Options:
      --app APP       Target application name
      --module MODULE Full module name
      --author NAME   Plugin author name
      --license ID    License identifier (default: MIT)
      --force         Overwrite existing files

    Examples:
      mix prismatic.gen.plugin MySource --type source
      mix prismatic.gen.plugin EmailValidator --type validation --author "John Doe"
      mix prismatic.gen.plugin RiskAnalyzer --type analysis --app my_app --force
    """)
  end
end
