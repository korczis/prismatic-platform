defmodule PrismaticReleaseManagement.VersionManager do
  @moduledoc """
  Semantic version management for the Prismatic Platform.

  Handles version parsing, bumping, validation, and persistence according to
  Semantic Versioning 2.0.0 specification. Integrates with Git tags and
  platform configuration files.

  ## Version Sources

  The version manager checks multiple sources in priority order:
  1. Git tags (highest priority)
  2. mix.exs files in umbrella root
  3. VERSION file in repository root
  4. Default version (0.1.0)

  ## Version Formats

  * Standard: `1.2.3`
  * Pre-release: `1.2.3-alpha.1`
  * With prefix: `v1.2.3`
  * Build metadata: `1.2.3+build.1`

  """
  use GenServer

  require Logger

  alias PrismaticReleaseManagement.Telemetry

  @type version :: %{
          major: non_neg_integer(),
          minor: non_neg_integer(),
          patch: non_neg_integer(),
          pre: String.t() | nil,
          build: String.t() | nil,
          string: String.t()
        }

  @type version_type :: :major | :minor | :patch | :pre

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the version manager GenServer.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.VersionManager.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the current version of the platform.

  ## Returns

  * `{:ok, version_string}` - Current semantic version
  * `{:error, reason}` - Error determining current version

  ## Examples

      iex> {:ok, version} = PrismaticReleaseManagement.VersionManager.current_version()
      iex> version
      "0.3.0"

  """
  @spec current_version() :: {:ok, String.t()} | {:error, term()}
  def current_version do
    GenServer.call(__MODULE__, :current_version)
  end

  @doc """
  Get the previous version before the current one.

  ## Returns

  * `{:ok, version_string}` - Previous semantic version
  * `{:error, :no_previous_version}` - No previous version exists
  * `{:error, reason}` - Error determining previous version

  ## Examples

      iex> {:ok, version} = PrismaticReleaseManagement.VersionManager.previous_version()
      iex> version
      "0.2.1"

  """
  @spec previous_version() :: {:ok, String.t()} | {:error, term()}
  def previous_version do
    GenServer.call(__MODULE__, :previous_version)
  end

  @doc """
  Bump version according to semantic versioning rules.

  ## Parameters

  * `version_type` - Type of version bump
  * `options` - Bumping options

  ## Options

  * `:pre_release` - Pre-release identifier (for :pre bumps)
  * `:build` - Build metadata to include
  * `:force` - Force version even if working tree is dirty

  ## Returns

  * `{:ok, new_version}` - Successfully bumped version
  * `{:error, reason}` - Version bump failed

  ## Examples

      # Patch bump
      {:ok, "1.0.1"} = VersionManager.bump_version(:patch)

      # Minor bump with pre-release
      {:ok, "1.1.0-alpha.1"} = VersionManager.bump_version(:minor, %{pre_release: "alpha.1"})

      # Major bump
      {:ok, "2.0.0"} = VersionManager.bump_version(:major)

  """
  @spec bump_version(version_type(), map()) :: {:ok, String.t()} | {:error, term()}
  def bump_version(version_type, options \\ %{}) do
    GenServer.call(__MODULE__, {:bump_version, version_type, options})
  end

  @doc """
  Parse a version string into structured version components.

  ## Parameters

  * `version_string` - Version string to parse

  ## Returns

  * `{:ok, version}` - Successfully parsed version
  * `{:error, reason}` - Parsing failed

  ## Examples

      iex> {:ok, version} = VersionManager.parse_version("1.2.3-alpha.1+build.5")
      iex> version.major
      1
      iex> version.pre
      "alpha.1"

  """
  @spec parse_version(String.t()) :: {:ok, version()} | {:error, term()}
  def parse_version(version_string) when is_binary(version_string) do
    GenServer.call(__MODULE__, {:parse_version, version_string})
  end

  @doc """
  Format a version structure into a string.

  ## Parameters

  * `version` - Version structure
  * `options` - Formatting options

  ## Options

  * `:include_prefix` - Include 'v' prefix (default: false)
  * `:include_build` - Include build metadata (default: true)

  ## Returns

  * `{:ok, version_string}` - Formatted version string
  * `{:error, reason}` - Formatting failed

  ## Examples

      iex> version = %{major: 1, minor: 2, patch: 3, pre: "alpha.1", build: nil}
      iex> {:ok, formatted} = VersionManager.format_version(version)
      iex> formatted
      "1.2.3-alpha.1"

  """
  @spec format_version(version(), map()) :: {:ok, String.t()} | {:error, term()}
  def format_version(version, options \\ %{}) when is_map(version) do
    GenServer.call(__MODULE__, {:format_version, version, options})
  end

  @doc """
  Get all available versions from Git tags sorted by semver.

  ## Returns

  * `{:ok, versions}` - List of version strings in descending order
  * `{:error, reason}` - Error retrieving versions

  ## Examples

      iex> {:ok, versions} = VersionManager.list_versions()
      iex> List.first(versions)
      "0.3.0"

  """
  @spec list_versions() :: {:ok, [String.t()]} | {:error, term()}
  def list_versions do
    GenServer.call(__MODULE__, :list_versions)
  end

  @doc """
  Validate that a version string conforms to semantic versioning.

  ## Parameters

  * `version_string` - Version string to validate

  ## Returns

  * `:ok` - Version is valid
  * `{:error, reason}` - Version is invalid

  ## Examples

      iex> VersionManager.validate_version("1.2.3")
      :ok

      iex> VersionManager.validate_version("1.2")
      {:error, :invalid_format}

  """
  @spec validate_version(String.t()) :: :ok | {:error, term()}
  def validate_version(version_string) when is_binary(version_string) do
    GenServer.call(__MODULE__, {:validate_version, version_string})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticReleaseManagement.VersionManager")

    state = %{
      current_version: nil,
      version_cache: %{},
      last_refresh: nil
    }

    # Perform initial version detection
    {:ok, refresh_version_cache(state)}
  end

  @impl true
  def handle_call(:current_version, _from, state) do
    case get_current_version_from_state(state) do
      {:ok, _version} = result ->
        {:reply, result, state}

      {:error, _} ->
        # Refresh cache and try again
        updated_state = refresh_version_cache(state)

        case get_current_version_from_state(updated_state) do
          {:ok, _version} = result ->
            {:reply, result, updated_state}

          err ->
            {:reply, err, updated_state}
        end
    end
  end

  @impl true
  def handle_call(:previous_version, _from, state) do
    case get_previous_version_from_state(state) do
      {:ok, _version} = result ->
        {:reply, result, state}

      {:error, _} ->
        # Refresh cache and try again
        updated_state = refresh_version_cache(state)
        result = get_previous_version_from_state(updated_state)
        {:reply, result, updated_state}
    end
  end

  @impl true
  def handle_call({:bump_version, version_type, options}, _from, state) do
    Telemetry.span(
      [:release, :version, :bump],
      %{version_type: version_type, options: options},
      fn ->
        case perform_version_bump(version_type, options, state) do
          {:ok, new_version} ->
            # Update version files and cache
            updated_state = update_version_everywhere(state, new_version)
            {{:ok, new_version}, updated_state}

          {:error, _reason} = error ->
            {error, state}
        end
      end
    )
    |> case do
      {result, updated_state} -> {:reply, result, updated_state}
    end
  end

  @impl true
  def handle_call({:parse_version, version_string}, _from, state) do
    result = parse_version_string(version_string)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:format_version, version, options}, _from, state) do
    result = format_version_struct(version, options)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:list_versions, _from, state) do
    case get_versions_from_git() do
      {:ok, versions} ->
        updated_state = %{state | version_cache: Map.put(state.version_cache, :all_versions, versions)}
        {:reply, {:ok, versions}, updated_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:validate_version, version_string}, _from, state) do
    result = validate_version_format(version_string)
    {:reply, result, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec get_current_version_from_state(map()) :: {:ok, String.t()} | {:error, term()}
  defp get_current_version_from_state(state) do
    case state.current_version do
      nil -> detect_current_version()
      version -> {:ok, version}
    end
  end

  @spec get_previous_version_from_state(map()) :: {:ok, String.t()} | {:error, term()}
  defp get_previous_version_from_state(state) do
    with {:ok, versions} <- get_versions_from_git(),
         {:ok, current} <- get_current_version_from_state(state) do
      case find_previous_version(versions, current) do
        nil -> {:error, :no_previous_version}
        prev -> {:ok, prev}
      end
    end
  end

  @spec refresh_version_cache(map()) :: map()
  defp refresh_version_cache(state) do
    case detect_current_version() do
      {:ok, current_version} ->
        %{
          state |
          current_version: current_version,
          last_refresh: DateTime.utc_now()
        }

      {:error, reason} ->
        Logger.warning("Failed to detect current version: #{inspect(reason)}")
        state
    end
  end

  @spec detect_current_version() :: {:ok, String.t()} | {:error, term()}
  defp detect_current_version do
    # Priority order: Git tags -> mix.exs -> VERSION file -> default
    with {:error, _} <- get_version_from_git_tags(),
         {:error, _} <- get_version_from_mix_exs(),
         {:error, _} <- get_version_from_version_file() do
      {:ok, "0.1.0"}  # Default version
    end
  end

  @spec get_version_from_git_tags() :: {:ok, String.t()} | {:error, term()}
  defp get_version_from_git_tags do
    case System.cmd("git", ["describe", "--tags", "--exact-match", "HEAD"], stderr_to_stdout: true) do
      {tag, 0} ->
        tag
        |> String.trim()
        |> normalize_version_tag()
        |> case do
          {:ok, version} -> {:ok, version}
          error -> error
        end

      {_output, _code} ->
        # No exact tag match, try latest tag
        case System.cmd("git", ["describe", "--tags", "--abbrev=0"], stderr_to_stdout: true) do
          {tag, 0} ->
            tag
            |> String.trim()
            |> normalize_version_tag()

          {_output, _code} ->
            {:error, :no_git_tags}
        end
    end
  end

  @spec get_version_from_mix_exs() :: {:ok, String.t()} | {:error, term()}
  defp get_version_from_mix_exs do
    mix_exs_path = Path.join(File.cwd!(), "mix.exs")

    if File.exists?(mix_exs_path) do
      case File.read(mix_exs_path) do
        {:ok, content} ->
          case Regex.run(~r/version:\s*"([^"]+)"/, content) do
            [_, version] -> {:ok, version}
            _ -> {:error, :version_not_found_in_mix_exs}
          end

        {:error, reason} ->
          {:error, {:file_read_error, reason}}
      end
    else
      {:error, :mix_exs_not_found}
    end
  end

  @spec get_version_from_version_file() :: {:ok, String.t()} | {:error, term()}
  defp get_version_from_version_file do
    version_file_path = Path.join(File.cwd!(), "VERSION")

    case File.read(version_file_path) do
      {:ok, content} ->
        version = String.trim(content)
        {:ok, version}

      {:error, :enoent} ->
        {:error, :version_file_not_found}

      {:error, reason} ->
        {:error, {:version_file_read_error, reason}}
    end
  end

  @spec normalize_version_tag(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp normalize_version_tag(tag) do
    # Remove common prefixes like "v", "version-", "release-"
    normalized =
      tag
      |> String.replace(~r/^v/, "")
      |> String.replace(~r/^version-/, "")
      |> String.replace(~r/^release-/, "")

    case validate_version_format(normalized) do
      :ok -> {:ok, normalized}
      error -> error
    end
  end

  @spec perform_version_bump(version_type(), map(), map()) :: {:ok, String.t()} | {:error, term()}
  defp perform_version_bump(version_type, options, state) do
    with {:ok, current_version_string} <- get_current_version_from_state(state),
         {:ok, current_version} <- parse_version_string(current_version_string),
         {:ok, bumped_version} <- bump_version_struct(current_version, version_type, options),
         {:ok, new_version_string} <- format_version_struct(bumped_version, %{}) do
      {:ok, new_version_string}
    end
  end

  @spec bump_version_struct(version(), version_type(), map()) :: {:ok, version()} | {:error, term()}
  defp bump_version_struct(version, :major, options) do
    new_version = %{
      version |
      major: version.major + 1,
      minor: 0,
      patch: 0,
      pre: Map.get(options, :pre_release),
      build: Map.get(options, :build)
    }
    {:ok, new_version}
  end

  defp bump_version_struct(version, :minor, options) do
    new_version = %{
      version |
      minor: version.minor + 1,
      patch: 0,
      pre: Map.get(options, :pre_release),
      build: Map.get(options, :build)
    }
    {:ok, new_version}
  end

  defp bump_version_struct(version, :patch, options) do
    new_version = %{
      version |
      patch: version.patch + 1,
      pre: Map.get(options, :pre_release),
      build: Map.get(options, :build)
    }
    {:ok, new_version}
  end

  defp bump_version_struct(version, :pre, options) do
    pre_release = Map.get(options, :pre_release, "alpha.1")

    new_version = %{
      version |
      pre: pre_release,
      build: Map.get(options, :build)
    }
    {:ok, new_version}
  end

  @spec parse_version_string(String.t()) :: {:ok, version()} | {:error, term()}
  defp parse_version_string(version_string) do
    # Remove 'v' prefix if present
    clean_version = String.replace(version_string, ~r/^v/, "")

    # Pattern for semantic versioning: MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]
    pattern = ~r/^(\d+)\.(\d+)\.(\d+)(?:-([a-zA-Z0-9\-.]+))?(?:\+([a-zA-Z0-9\-.]+))?$/

    case Regex.run(pattern, clean_version) do
      [_, major, minor, patch] ->
        {:ok, %{
          major: String.to_integer(major),
          minor: String.to_integer(minor),
          patch: String.to_integer(patch),
          pre: nil,
          build: nil,
          string: clean_version
        }}

      [_, major, minor, patch, pre] ->
        {:ok, %{
          major: String.to_integer(major),
          minor: String.to_integer(minor),
          patch: String.to_integer(patch),
          pre: pre,
          build: nil,
          string: clean_version
        }}

      [_, major, minor, patch, pre, build] ->
        {:ok, %{
          major: String.to_integer(major),
          minor: String.to_integer(minor),
          patch: String.to_integer(patch),
          pre: (if pre == "", do: nil, else: pre),
          build: (if build == "", do: nil, else: build),
          string: clean_version
        }}

      _ ->
        {:error, {:invalid_version_format, version_string}}
    end
  end

  @spec format_version_struct(version(), map()) :: {:ok, String.t()} | {:error, term()}
  defp format_version_struct(version, options) do
    include_prefix = Map.get(options, :include_prefix, false)
    include_build = Map.get(options, :include_build, true)

    base = "#{version.major}.#{version.minor}.#{version.patch}"

    with_pre = case version.pre do
      nil -> base
      pre -> "#{base}-#{pre}"
    end

    with_build = case {include_build, version.build} do
      {true, build} when is_binary(build) -> "#{with_pre}+#{build}"
      _ -> with_pre
    end

    final = case include_prefix do
      true -> "v#{with_build}"
      false -> with_build
    end

    {:ok, final}
  end

  @spec validate_version_format(String.t()) :: :ok | {:error, term()}
  defp validate_version_format(version_string) do
    case parse_version_string(version_string) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @spec get_versions_from_git() :: {:ok, [String.t()]} | {:error, term()}
  defp get_versions_from_git do
    case System.cmd("git", ["tag", "-l"], stderr_to_stdout: true) do
      {output, 0} ->
        versions =
          output
          |> String.split("\n")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
          |> Enum.map(&normalize_version_tag/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, version} -> version end)
          |> sort_versions_descending()

        {:ok, versions}

      {_output, _code} ->
        {:error, :git_tags_unavailable}
    end
  end

  @spec sort_versions_descending([String.t()]) :: [String.t()]
  defp sort_versions_descending(versions) do
    versions
    |> Enum.map(fn version ->
      case parse_version_string(version) do
        {:ok, parsed} -> {parsed, version}
        _ -> {nil, version}
      end
    end)
    |> Enum.sort(fn {v1, _}, {v2, _} ->
      compare_versions(v1, v2) == :gt
    end)
    |> Enum.map(fn {_, version} -> version end)
  end

  @spec compare_versions(version() | nil, version() | nil) :: :gt | :lt | :eq
  defp compare_versions(nil, nil), do: :eq
  defp compare_versions(%{}, nil), do: :gt
  defp compare_versions(nil, %{}), do: :lt

  defp compare_versions(v1, v2) do
    cond do
      v1.major != v2.major -> if v1.major > v2.major, do: :gt, else: :lt
      v1.minor != v2.minor -> if v1.minor > v2.minor, do: :gt, else: :lt
      v1.patch != v2.patch -> if v1.patch > v2.patch, do: :gt, else: :lt
      v1.pre == nil and v2.pre != nil -> :gt
      v1.pre != nil and v2.pre == nil -> :lt
      v1.pre != v2.pre -> if v1.pre > v2.pre, do: :gt, else: :lt
      true -> :eq
    end
  end

  @spec find_previous_version([String.t()], String.t()) :: String.t() | nil
  defp find_previous_version(versions, current_version) do
    case Enum.find_index(versions, &(&1 == current_version)) do
      nil -> nil
      0 -> nil
      index -> Enum.at(versions, index + 1)
    end
  end

  @spec update_version_everywhere(map(), String.t()) :: map()
  defp update_version_everywhere(state, new_version) do
    # Update mix.exs if it exists
    update_mix_exs_version(new_version)

    # Update VERSION file
    update_version_file(new_version)

    # Update state
    %{
      state |
      current_version: new_version,
      last_refresh: DateTime.utc_now()
    }
  end

  @spec update_mix_exs_version(String.t()) :: :ok | {:error, term()}
  defp update_mix_exs_version(new_version) do
    mix_exs_path = Path.join(File.cwd!(), "mix.exs")

    if File.exists?(mix_exs_path) do
      case File.read(mix_exs_path) do
        {:ok, content} ->
          updated_content = Regex.replace(
            ~r/version:\s*"[^"]+"/,
            content,
            "version: \"#{new_version}\""
          )

          File.write(mix_exs_path, updated_content)

        {:error, reason} ->
          Logger.warning("Failed to read mix.exs: #{inspect(reason)}")
          :ok
      end
    else
      :ok
    end
  end

  @spec update_version_file(String.t()) :: :ok | {:error, term()}
  defp update_version_file(new_version) do
    version_file_path = Path.join(File.cwd!(), "VERSION")
    File.write(version_file_path, new_version)
  end
end