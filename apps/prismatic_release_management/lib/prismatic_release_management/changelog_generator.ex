defmodule PrismaticReleaseManagement.ChangelogGenerator do
  @moduledoc """
  Automated changelog generation from Git commits and issue tracking.

  Generates comprehensive changelogs following Keep a Changelog format,
  with intelligent categorization of changes, author attribution, and
  integration with GitHub/GitLab issue tracking.

  ## Changelog Format

  The generated changelog follows the Keep a Changelog format:

  ```markdown
  ## [1.2.0] - 2024-01-15

  ### Added
  - New feature implementation (#123)
  - Enhanced API endpoints (#124)

  ### Changed
  - Updated dependency versions (#125)
  - Improved error handling (#126)

  ### Fixed
  - Resolved memory leak in cache (#127)
  - Fixed authentication bug (#128)

  ### Security
  - Patched XSS vulnerability (#129)
  ```

  ## Commit Categorization

  Commits are automatically categorized based on:
  * **Conventional Commits** - feat:, fix:, chore:, docs:, etc.
  * **Keywords** - "add", "fix", "update", "remove", "security"
  * **Issue Labels** - GitHub/GitLab issue labels
  * **File Patterns** - Changes to security, documentation, test files

  """
  use GenServer

  require Logger

  alias PrismaticReleaseManagement.Telemetry

  @type changelog_entry :: %{
          version: String.t(),
          date: Date.t(),
          sections: map(),
          commits: [map()],
          issues: [map()],
          authors: [String.t()]
        }

  @type commit_info :: %{
          sha: String.t(),
          message: String.t(),
          author: String.t(),
          date: DateTime.t(),
          files_changed: [String.t()],
          category: atom(),
          issues: [String.t()]
        }

  # Changelog sections in order of appearance
  @changelog_sections [
    :added,
    :changed,
    :deprecated,
    :removed,
    :fixed,
    :security,
    :performance,
    :documentation
  ]

  # Commit categorization patterns
  @category_patterns %{
    # Conventional commits
    added: [
      ~r/^feat(\(.+\))?:/,
      ~r/^add(\(.+\))?:/,
      ~r/\b(add|new|create|implement)\b/i
    ],
    changed: [
      ~r/^change(\(.+\))?:/,
      ~r/^update(\(.+\))?:/,
      ~r/^refactor(\(.+\))?:/,
      ~r/\b(update|change|modify|improve|enhance)\b/i
    ],
    deprecated: [
      ~r/^deprecate(\(.+\))?:/,
      ~r/\b(deprecate|obsolete)\b/i
    ],
    removed: [
      ~r/^remove(\(.+\))?:/,
      ~r/^delete(\(.+\))?:/,
      ~r/\b(remove|delete|drop)\b/i
    ],
    fixed: [
      ~r/^fix(\(.+\))?:/,
      ~r/^bug(\(.+\))?:/,
      ~r/\b(fix|bug|resolve|patch)\b/i
    ],
    security: [
      ~r/^security(\(.+\))?:/,
      ~r/^sec(\(.+\))?:/,
      ~r/\b(security|vulnerability|cve|exploit)\b/i
    ],
    performance: [
      ~r/^perf(\(.+\))?:/,
      ~r/^performance(\(.+\))?:/,
      ~r/\b(performance|optimize|speed|memory)\b/i
    ],
    documentation: [
      ~r/^docs(\(.+\))?:/,
      ~r/^doc(\(.+\))?:/,
      ~r/\b(documentation|readme|docs)\b/i
    ]
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the changelog generator GenServer.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.ChangelogGenerator.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate changelog between two Git references.

  ## Parameters

  * `from` - Starting Git reference (tag, commit, branch)
  * `to` - Ending Git reference (defaults to HEAD)
  * `options` - Generation options

  ## Options

  * `:format` - Output format (`:markdown`, `:json`, `:text`)
  * `:sections` - Specific sections to include
  * `:include_authors` - Include commit authors (default: true)
  * `:include_links` - Include issue/PR links (default: true)
  * `:include_stats` - Include change statistics (default: true)
  * `:group_by` - Group commits by (`:category`, `:author`, `:date`)

  ## Returns

  * `{:ok, changelog}` - Generated changelog content
  * `{:error, reason}` - Generation failed

  ## Examples

      # Generate changelog for current version
      {:ok, changelog} = ChangelogGenerator.generate_changelog("v1.0.0")

      # Generate changelog between versions with options
      {:ok, changelog} = ChangelogGenerator.generate_changelog(
        "v1.0.0",
        "v1.1.0",
        %{
          format: :markdown,
          sections: [:added, :fixed, :security],
          include_authors: true,
          include_links: true
        }
      )

      # Generate JSON format
      {:ok, json} = ChangelogGenerator.generate_changelog(
        "v1.0.0",
        "HEAD",
        %{format: :json}
      )

  """
  @spec generate_changelog(String.t(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def generate_changelog(from, to \\ "HEAD", options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_changelog, from, to, options}, 300_000)
  end

  @doc """
  Generate changelog entry for a specific version.

  ## Parameters

  * `version` - Version string
  * `commits` - List of commits for this version
  * `options` - Generation options

  ## Returns

  * `{:ok, changelog_entry}` - Generated changelog entry
  * `{:error, reason}` - Generation failed

  ## Examples

      iex> commits = [%{message: "feat: add new feature", author: "developer"}]
      iex> {:ok, entry} = ChangelogGenerator.generate_entry("1.0.0", commits)
      iex> entry.version
      "1.0.0"

  """
  @spec generate_entry(String.t(), [map()], map()) ::
          {:ok, changelog_entry()} | {:error, term()}
  def generate_entry(version, commits, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_entry, version, commits, options})
  end

  @doc """
  Parse and categorize a single commit.

  ## Parameters

  * `commit` - Commit information map
  * `options` - Parsing options

  ## Returns

  * `{:ok, commit_info}` - Parsed and categorized commit
  * `{:error, reason}` - Parsing failed

  ## Examples

      iex> commit = %{message: "feat: add user authentication", author: "dev"}
      iex> {:ok, parsed} = ChangelogGenerator.parse_commit(commit)
      iex> parsed.category
      :added

  """
  @spec parse_commit(map(), map()) :: {:ok, commit_info()} | {:error, term()}
  def parse_commit(commit, options \\ %{}) do
    GenServer.call(__MODULE__, {:parse_commit, commit, options})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticReleaseManagement.ChangelogGenerator")

    state = %{
      cache: %{},
      templates: load_templates(),
      github_token: System.get_env("GITHUB_TOKEN"),
      gitlab_token: System.get_env("GITLAB_TOKEN")
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_changelog, from, to, options}, _from, state) do
    Logger.info("Generating changelog: #{from}..#{to}")

    Telemetry.span(
      [:release, :changelog, :generate],
      %{from: from, to: to, options: options},
      fn ->
        case execute_changelog_generation(from, to, options, state) do
          {:ok, changelog} ->
            Logger.info("Changelog generated: #{byte_size(changelog)} bytes")
            {:ok, changelog}

          {:error, reason} = error ->
            Logger.error("Changelog generation failed: #{inspect(reason)}")
            error
        end
      end
    )
    |> then(fn result -> {:reply, result, state} end)
  end

  @impl true
  def handle_call({:generate_entry, version, commits, options}, _from, state) do
    case build_changelog_entry(version, commits, options, state) do
      {:ok, entry} -> {:reply, {:ok, entry}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:parse_commit, commit, options}, _from, state) do
    result = parse_and_categorize_commit(commit, options)
    {:reply, result, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec execute_changelog_generation(String.t(), String.t(), map(), map()) ::
          {:ok, String.t()} | {:error, term()}
  defp execute_changelog_generation(from, to, options, state) do
    with {:ok, commits} <- fetch_commits_between(from, to),
         {:ok, parsed_commits} <- parse_commits(commits, options),
         {:ok, version} <- determine_version(to, options),
         {:ok, entry} <- build_changelog_entry(version, parsed_commits, options, state),
         {:ok, formatted} <- format_changelog_entry(entry, options, state) do
      {:ok, formatted}
    end
  end

  @spec fetch_commits_between(String.t(), String.t()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_commits_between(from, to) do
    # Build git log command with comprehensive information
    git_args = [
      "log",
      "--pretty=format:%H|%an|%ae|%ad|%s",
      "--date=iso-strict",
      "--no-merges"
    ]

    range_arg = if from == "" do
      to
    else
      "#{from}..#{to}"
    end

    case System.cmd("git", git_args ++ [range_arg]) do
      {output, 0} ->
        commits = output
                  |> String.split("\n")
                  |> Enum.reject(&(&1 == ""))
                  |> Enum.map(&parse_git_log_line/1)

        {:ok, commits}

      {output, code} ->
        Logger.error("Git log failed: #{output}")
        {:error, {:git_log_failed, code, output}}
    end
  end

  @spec parse_git_log_line(String.t()) :: map()
  defp parse_git_log_line(line) do
    case String.split(line, "|", parts: 5) do
      [sha, author, email, date, message] ->
        {:ok, parsed_date} = DateTime.from_iso8601(date)

        %{
          sha: sha,
          message: message,
          author: author,
          email: email,
          date: parsed_date,
          files_changed: []  # Will be populated if needed
        }

      _ ->
        %{sha: "", message: line, author: "", email: "", date: DateTime.utc_now()}
    end
  end

  @spec parse_commits([map()], map()) :: {:ok, [commit_info()]}
  defp parse_commits(commits, options) do
    parsed_commits =
      Enum.map(commits, fn commit ->
        {:ok, parsed} = parse_and_categorize_commit(commit, options)
        parsed
      end)

    {:ok, parsed_commits}
  end

  @spec parse_and_categorize_commit(map(), map()) :: {:ok, commit_info()} | {:error, term()}
  defp parse_and_categorize_commit(commit, _options) do
    category = categorize_commit_message(commit.message)
    issues = extract_issue_references(commit.message)

    commit_info = %{
      sha: Map.get(commit, :sha, ""),
      message: commit.message,
      author: Map.get(commit, :author, ""),
      date: Map.get(commit, :date, DateTime.utc_now()),
      files_changed: Map.get(commit, :files_changed, []),
      category: category,
      issues: issues
    }

    {:ok, commit_info}
  end

  @spec categorize_commit_message(String.t()) :: atom()
  defp categorize_commit_message(message) do
    Enum.find_value(@category_patterns, :changed, fn {category, patterns} ->
      if Enum.any?(patterns, fn pattern -> Regex.match?(pattern, message) end) do
        category
      else
        nil
      end
    end)
  end

  @spec extract_issue_references(String.t()) :: [String.t()]
  defp extract_issue_references(message) do
    # Extract GitHub/GitLab issue references (#123, org/repo#123)
    Regex.scan(~r/#(\d+)/, message)
    |> Enum.map(fn [_, issue_num] -> issue_num end)
  end

  @spec determine_version(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  defp determine_version("HEAD", options) do
    case Map.get(options, :version) do
      nil ->
        # Try to determine version from latest tag
        case System.cmd("git", ["describe", "--tags", "--abbrev=0"]) do
          {tag, 0} -> {:ok, String.trim(tag)}
          _ -> {:ok, "Unreleased"}
        end

      version ->
        {:ok, version}
    end
  end

  defp determine_version(ref, _options) do
    {:ok, ref}
  end

  @spec build_changelog_entry(String.t(), [commit_info()], map(), map()) ::
          {:ok, changelog_entry()} | {:error, term()}
  defp build_changelog_entry(version, commits, _options, _state) do
    # Group commits by category
    grouped_commits = Enum.group_by(commits, & &1.category)

    # Build sections for each category
    sections = @changelog_sections
               |> Enum.map(fn section ->
                 section_commits = Map.get(grouped_commits, section, [])
                 {section, section_commits}
               end)
               |> Enum.reject(fn {_section, commits} -> Enum.empty?(commits) end)
               |> Enum.into(%{})

    # Extract unique authors
    authors = commits
              |> Enum.map(& &1.author)
              |> Enum.uniq()
              |> Enum.sort()

    # Extract all issue references
    all_issues = commits
                 |> Enum.flat_map(& &1.issues)
                 |> Enum.uniq()
                 |> Enum.sort()

    entry = %{
      version: version,
      date: Date.utc_today(),
      sections: sections,
      commits: commits,
      issues: all_issues,
      authors: authors
    }

    {:ok, entry}
  end

  @spec format_changelog_entry(changelog_entry(), map(), map()) ::
          {:ok, String.t()} | {:error, term()}
  defp format_changelog_entry(entry, options, state) do
    format = Map.get(options, :format, :markdown)

    case format do
      :markdown -> format_markdown_changelog(entry, options, state)
      :json -> format_json_changelog(entry, options)
      :text -> format_text_changelog(entry, options)
      _ -> {:error, {:unsupported_format, format}}
    end
  end

  @spec format_markdown_changelog(changelog_entry(), map(), map()) :: {:ok, String.t()}
  defp format_markdown_changelog(entry, options, _state) do
    include_authors = Map.get(options, :include_authors, true)
    include_links = Map.get(options, :include_links, true)
    include_stats = Map.get(options, :include_stats, true)

    # Build changelog sections
    sections_md = entry.sections
                  |> Enum.map(fn {section, commits} ->
                    format_markdown_section(section, commits, include_links)
                  end)
                  |> Enum.join("\n\n")

    # Build header
    version_display = if String.starts_with?(entry.version, "v") do
      entry.version
    else
      "[#{entry.version}]"
    end

    header = "## #{version_display} - #{Date.to_iso8601(entry.date)}"

    # Build footer sections
    footer_parts = []

    footer_parts = if include_stats and not Enum.empty?(entry.commits) do
      stats = "**#{length(entry.commits)} commits** across #{map_size(entry.sections)} categories"
      [stats | footer_parts]
    else
      footer_parts
    end

    footer_parts = if include_authors and not Enum.empty?(entry.authors) do
      authors = "**Contributors:** #{Enum.join(entry.authors, ", ")}"
      [authors | footer_parts]
    else
      footer_parts
    end

    footer_parts = if include_links and not Enum.empty?(entry.issues) do
      issues = "**Issues:** #{Enum.map(entry.issues, &"##{&1}") |> Enum.join(", ")}"
      [issues | footer_parts]
    else
      footer_parts
    end

    footer = if Enum.empty?(footer_parts) do
      ""
    else
      "\n\n" <> Enum.join(Enum.reverse(footer_parts), "  \n")
    end

    changelog = header <> "\n\n" <> sections_md <> footer

    {:ok, changelog}
  end

  @spec format_markdown_section(atom(), [commit_info()], boolean()) :: String.t()
  defp format_markdown_section(section, commits, include_links) do
    section_title = section
                    |> Atom.to_string()
                    |> String.capitalize()

    commit_lines = commits
                   |> Enum.map(fn commit ->
                     format_commit_line(commit, include_links)
                   end)
                   |> Enum.join("\n")

    "### #{section_title}\n\n#{commit_lines}"
  end

  @spec format_commit_line(commit_info(), boolean()) :: String.t()
  defp format_commit_line(commit, include_links) do
    # Clean up commit message (remove conventional commit prefixes)
    clean_message = commit.message
                    |> String.replace(~r/^(feat|fix|chore|docs|style|refactor|perf|test)(\(.+\))?:\s*/, "")
                    |> String.replace(~r/^\w+:\s*/, "")

    # Capitalize first letter
    clean_message = String.capitalize(clean_message)

    base_line = "- #{clean_message}"

    # Add issue links if present and requested
    if include_links and not Enum.empty?(commit.issues) do
      issue_links = commit.issues
                    |> Enum.map(&" (##{&1})")
                    |> Enum.join("")

      base_line <> issue_links
    else
      base_line
    end
  end

  @spec format_json_changelog(changelog_entry(), map()) :: {:ok, String.t()}
  defp format_json_changelog(entry, _options) do
    json_entry = %{
      version: entry.version,
      date: Date.to_iso8601(entry.date),
      sections: entry.sections |> Enum.map(fn {k, v} -> {k, format_commits_for_json(v)} end) |> Enum.into(%{}),
      authors: entry.authors,
      issues: entry.issues,
      commit_count: length(entry.commits)
    }

    case Jason.encode(json_entry, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_failed, reason}}
    end
  end

  @spec format_commits_for_json([commit_info()]) :: [map()]
  defp format_commits_for_json(commits) do
    Enum.map(commits, fn commit ->
      %{
        sha: commit.sha,
        message: commit.message,
        author: commit.author,
        date: DateTime.to_iso8601(commit.date),
        issues: commit.issues
      }
    end)
  end

  @spec format_text_changelog(changelog_entry(), map()) :: {:ok, String.t()}
  defp format_text_changelog(entry, options) do
    include_authors = Map.get(options, :include_authors, true)

    header = "#{entry.version} (#{Date.to_iso8601(entry.date)})"
    separator = String.duplicate("=", String.length(header))

    sections_text = entry.sections
                    |> Enum.map(fn {section, commits} ->
                      format_text_section(section, commits)
                    end)
                    |> Enum.join("\n\n")

    footer = if include_authors and not Enum.empty?(entry.authors) do
      "\n\nContributors: #{Enum.join(entry.authors, ", ")}"
    else
      ""
    end

    text = "#{header}\n#{separator}\n\n#{sections_text}#{footer}"

    {:ok, text}
  end

  @spec format_text_section(atom(), [commit_info()]) :: String.t()
  defp format_text_section(section, commits) do
    section_title = section
                    |> Atom.to_string()
                    |> String.upcase()

    commit_lines = commits
                   |> Enum.map(fn commit ->
                     "  * #{commit.message}"
                   end)
                   |> Enum.join("\n")

    "#{section_title}:\n#{commit_lines}"
  end

  @spec load_templates() :: map()
  defp load_templates do
    %{
      markdown_header: "## [{{version}}] - {{date}}",
      markdown_section: "### {{section}}\n\n{{items}}",
      markdown_item: "- {{message}}{{issues}}"
    }
  end
end