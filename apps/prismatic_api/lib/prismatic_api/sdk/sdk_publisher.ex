defmodule PrismaticApi.SDK.Publisher do
  @moduledoc """
  SDK publishing automation for NPM, PyPI, and Hex registries.

  Handles the complete publishing workflow including version bumping,
  changelog generation, and registry publication.

  ## Features

  - **Multi-Registry Support**: Publishes to NPM, PyPI, and Hex
  - **Version Management**: Semantic versioning with auto-bump
  - **Changelog Integration**: Auto-generates release notes
  - **Dry Run Mode**: Preview publishing without actual upload
  - **CI/CD Integration**: Designed for automated pipelines

  ## Required Environment Variables

  - `NPM_TOKEN` - NPM authentication token
  - `PYPI_TOKEN` - PyPI API token
  - `HEX_API_KEY` - Hex.pm API key
  """

  alias PrismaticApi.AI.ChangelogGenerator
  alias PrismaticApi.SDK.ElixirGenerator
  alias PrismaticApi.SDK.PythonGenerator
  alias PrismaticApi.SDK.TypeScriptGenerator

  @type registry :: :npm | :pypi | :hex
  @type version_bump :: :major | :minor | :patch
  @type publish_result :: {:ok, map()} | {:error, term()}

  @type publish_options :: %{
          version_bump: version_bump(),
          dry_run: boolean(),
          skip_tests: boolean(),
          skip_build: boolean(),
          changelog: boolean()
        }

  @default_options %{
    version_bump: :patch,
    dry_run: false,
    skip_tests: false,
    skip_build: false,
    changelog: true
  }

  # Public API

  @doc """
  Publishes SDKs to all registries.
  """
  @spec publish_all(publish_options()) :: %{
          npm: publish_result(),
          pypi: publish_result(),
          hex: publish_result()
        }
  def publish_all(options \\ %{}) do
    opts = Map.merge(@default_options, options)

    %{
      npm: publish(:npm, opts),
      pypi: publish(:pypi, opts),
      hex: publish(:hex, opts)
    }
  end

  @doc """
  Publishes SDK to a specific registry.
  """
  @spec publish(registry(), publish_options()) :: publish_result()
  def publish(registry, options \\ %{}) do
    opts = Map.merge(@default_options, options)

    with {:ok, sdk_files} <- generate_sdk(registry),
         {:ok, version} <- determine_version(registry, opts.version_bump),
         {:ok, changelog} <- maybe_generate_changelog(opts),
         {:ok, build_dir} <- prepare_build(registry, sdk_files, version),
         :ok <- run_tests(registry, build_dir, opts),
         :ok <- build_package(registry, build_dir, opts),
         {:ok, result} <- do_publish(registry, build_dir, opts) do
      {:ok,
       %{
         registry: registry,
         version: version,
         changelog: changelog,
         result: result
       }}
    end
  end

  @doc """
  Returns the current version for a registry.
  """
  @spec current_version(registry()) :: {:ok, String.t()} | {:error, term()}
  def current_version(:npm) do
    case System.cmd("npm", ["view", "@prismatic/api-client", "version"], stderr_to_stdout: true) do
      {version, 0} -> {:ok, String.trim(version)}
      {_, _} -> {:ok, "0.0.0"}
    end
  end

  def current_version(:pypi) do
    case System.cmd("pip", ["index", "versions", "prismatic-api-client"], stderr_to_stdout: true) do
      {output, 0} ->
        version =
          output
          |> String.split("\n")
          |> Enum.find(&String.contains?(&1, "LATEST"))
          |> case do
            nil -> "0.0.0"
            line -> line |> String.split() |> List.last()
          end

        {:ok, version}

      {_, _} ->
        {:ok, "0.0.0"}
    end
  end

  def current_version(:hex) do
    # NMSC:SUBPROCESS_OK - on-demand HTTP handler, user-triggered version lookup
    case System.cmd("mix", ["hex.info", "prismatic_api_client"], stderr_to_stdout: true) do
      {output, 0} ->
        version =
          output
          |> String.split("\n")
          |> Enum.find(&String.contains?(&1, "Latest version"))
          |> case do
            nil -> "0.0.0"
            line -> line |> String.split(":") |> List.last() |> String.trim()
          end

        {:ok, version}

      {_, _} ->
        {:ok, "0.0.0"}
    end
  end

  @doc """
  Bumps a semantic version.
  """
  @spec bump_version(String.t(), version_bump()) :: String.t()
  def bump_version(version, bump_type) do
    [major, minor, patch] =
      version
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)

    case bump_type do
      :major -> "#{major + 1}.0.0"
      :minor -> "#{major}.#{minor + 1}.0"
      :patch -> "#{major}.#{minor}.#{patch + 1}"
    end
  end

  @doc """
  Validates registry credentials are available.
  """
  @spec validate_credentials(registry()) :: :ok | {:error, String.t()}
  def validate_credentials(:npm) do
    if System.get_env("NPM_TOKEN") do
      :ok
    else
      {:error, "NPM_TOKEN environment variable not set"}
    end
  end

  def validate_credentials(:pypi) do
    if System.get_env("PYPI_TOKEN") do
      :ok
    else
      {:error, "PYPI_TOKEN environment variable not set"}
    end
  end

  def validate_credentials(:hex) do
    if System.get_env("HEX_API_KEY") do
      :ok
    else
      {:error, "HEX_API_KEY environment variable not set"}
    end
  end

  @doc """
  Returns publishing status for all registries.
  """
  @spec status() :: map()
  def status do
    %{
      npm: get_status(:npm),
      pypi: get_status(:pypi),
      hex: get_status(:hex)
    }
  end

  # Private Functions - SDK Generation

  defp generate_sdk(:npm) do
    TypeScriptGenerator.generate()
  end

  defp generate_sdk(:pypi) do
    PythonGenerator.generate()
  end

  defp generate_sdk(:hex) do
    ElixirGenerator.generate()
  end

  # Private Functions - Version Management

  defp determine_version(registry, bump_type) do
    with {:ok, current} <- current_version(registry) do
      {:ok, bump_version(current, bump_type)}
    end
  end

  # Private Functions - Changelog

  defp maybe_generate_changelog(%{changelog: false}), do: {:ok, nil}

  defp maybe_generate_changelog(_opts) do
    changelog = ChangelogGenerator.generate_current()
    {:ok, ChangelogGenerator.export(changelog, :markdown)}
  end

  # Private Functions - Build Preparation

  defp prepare_build(registry, sdk_files, version) do
    build_dir = Path.join(System.tmp_dir!(), "prismatic_sdk_#{registry}_#{version}")
    File.rm_rf!(build_dir)
    File.mkdir_p!(build_dir)

    # Write all SDK files
    Enum.each(sdk_files, fn {file_path, content} ->
      full_path = Path.join(build_dir, file_path)
      dir = Path.dirname(full_path)
      File.mkdir_p!(dir)

      # Update version in content if needed
      updated_content = update_version_in_content(content, version, registry)
      File.write!(full_path, updated_content)
    end)

    {:ok, build_dir}
  rescue
    error in [RuntimeError, ArgumentError, File.Error] -> {:error, error}
  end

  defp update_version_in_content(content, version, :npm) do
    String.replace(content, ~r/"version":\s*"[^"]+"/, ~s("version": "#{version}"))
  end

  defp update_version_in_content(content, version, :pypi) do
    String.replace(content, ~r/version\s*=\s*"[^"]+"/, ~s(version = "#{version}"))
  end

  defp update_version_in_content(content, version, :hex) do
    String.replace(content, ~r/@version\s*"[^"]+"/, ~s(@version "#{version}"))
  end

  # Private Functions - Testing

  defp run_tests(_registry, _build_dir, %{skip_tests: true}), do: :ok

  defp run_tests(:npm, build_dir, _opts) do
    case System.cmd("npm", ["test"], cd: build_dir, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, "NPM tests failed: #{output}"}
    end
  end

  defp run_tests(:pypi, build_dir, _opts) do
    case System.cmd("python", ["-m", "pytest"], cd: build_dir, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, "Python tests failed: #{output}"}
    end
  end

  defp run_tests(:hex, build_dir, _opts) do
    # NMSC:SUBPROCESS_OK - on-demand SDK publish, runs in isolated build_dir
    case System.cmd("mix", ["test"], cd: build_dir, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, "Elixir tests failed: #{output}"}
    end
  end

  # Private Functions - Building

  defp build_package(_registry, _build_dir, %{skip_build: true}), do: :ok

  defp build_package(:npm, build_dir, _opts) do
    with {_, 0} <- System.cmd("npm", ["install"], cd: build_dir, stderr_to_stdout: true),
         {_, 0} <- System.cmd("npm", ["run", "build"], cd: build_dir, stderr_to_stdout: true) do
      :ok
    else
      {output, _} -> {:error, "NPM build failed: #{output}"}
    end
  end

  defp build_package(:pypi, build_dir, _opts) do
    case System.cmd("python", ["-m", "build"], cd: build_dir, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, "Python build failed: #{output}"}
    end
  end

  defp build_package(:hex, build_dir, _opts) do
    # NMSC:SUBPROCESS_OK - on-demand SDK publish, runs in isolated build_dir
    case System.cmd("mix", ["compile"], cd: build_dir, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, "Elixir build failed: #{output}"}
    end
  end

  # Private Functions - Publishing

  defp do_publish(_registry, _build_dir, %{dry_run: true}) do
    {:ok, %{status: :dry_run, message: "Dry run - no actual publish performed"}}
  end

  defp do_publish(:npm, build_dir, _opts) do
    with :ok <- validate_credentials(:npm) do
      token = System.get_env("NPM_TOKEN")

      # Write .npmrc with token
      npmrc_path = Path.join(build_dir, ".npmrc")
      File.write!(npmrc_path, "//registry.npmjs.org/:_authToken=#{token}\n")

      case System.cmd("npm", ["publish", "--access", "public"],
             cd: build_dir,
             stderr_to_stdout: true
           ) do
        {output, 0} -> {:ok, %{status: :published, output: output}}
        {output, _} -> {:error, "NPM publish failed: #{output}"}
      end
    end
  end

  defp do_publish(:pypi, build_dir, _opts) do
    with :ok <- validate_credentials(:pypi) do
      token = System.get_env("PYPI_TOKEN")

      case System.cmd(
             "python",
             ["-m", "twine", "upload", "--username", "__token__", "--password", token, "dist/*"],
             cd: build_dir,
             stderr_to_stdout: true
           ) do
        {output, 0} -> {:ok, %{status: :published, output: output}}
        {output, _} -> {:error, "PyPI publish failed: #{output}"}
      end
    end
  end

  defp do_publish(:hex, build_dir, _opts) do
    with :ok <- validate_credentials(:hex) do
      System.put_env("HEX_API_KEY", System.get_env("HEX_API_KEY"))

      # NMSC:SUBPROCESS_OK - on-demand SDK publish, isolated build_dir, user-triggered
      case System.cmd("mix", ["hex.publish", "--yes"], cd: build_dir, stderr_to_stdout: true) do
        {output, 0} -> {:ok, %{status: :published, output: output}}
        {output, _} -> {:error, "Hex publish failed: #{output}"}
      end
    end
  end

  # Private Functions - Status

  defp get_status(registry) do
    %{
      credentials: validate_credentials(registry) == :ok,
      current_version: current_version(registry) |> elem(1)
    }
  end
end
