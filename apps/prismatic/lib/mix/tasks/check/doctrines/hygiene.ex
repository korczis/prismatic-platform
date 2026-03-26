# TACH:EXEMPT - Enforcement infrastructure, not business logic
# DOCS:NO_DOC_OK - Mix.Task pillar module
# DOCS:NO_DOCTEST_OK - Functions perform git/filesystem side effects
defmodule Mix.Tasks.Check.Doctrines.Hygiene do
  @moduledoc """
  HYGIENE doctrine enforcement — repository artifact contamination prevention.

  Detects and blocks macOS AppleDouble (`._*`), Finder (`.DS_Store`),
  Windows (`Thumbs.db`, `desktop.ini`), and other OS metadata junk
  from entering the repository.

  ## Checks

  1. No `._*` (AppleDouble resource fork) files in repo
  2. No `.DS_Store` / `.DS_Store?` files
  3. No `.AppleDouble`, `.Spotlight-*`, `.Trashes`, `.fseventsd` dirs
  4. No Windows metadata (`Thumbs.db`, `desktop.ini`, `ehthumbs.db`)
  5. `.gitignore` contains essential exclusion patterns

  ## Usage

      mix check.doctrines --pillar hygiene           # Full repo scan
      mix check.doctrines --pillar hygiene --changed  # Staged files only
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  # AppleDouble and macOS metadata patterns (basename match)
  @apple_patterns [
    ~r/^\._/,
    ~r/^\.DS_Store/,
    ~r/^\.AppleDouble$/,
    ~r/^\.LSOverride$/,
    ~r/^\.Spotlight-/,
    ~r/^\.fseventsd$/,
    ~r/^\.Trashes$/,
    ~r/^\.apdisk$/,
    ~r/^\.VolumeIcon\.icns$/,
    ~r/^\.com\.apple\.timemachine\.donotpresent$/,
    ~r/^\.DocumentRevisions-V100$/,
    ~r/^\.FBCIndex$/,
    ~r/^\.FBCLockFolder$/,
    ~r/^\.localized$/
  ]

  # Windows metadata patterns (basename match)
  @windows_patterns [
    ~r/^Thumbs\.db$/i,
    ~r/^ehthumbs\.db$/i,
    ~r/^desktop\.ini$/i
  ]

  @all_patterns @apple_patterns ++ @windows_patterns

  # Essential .gitignore patterns that MUST be present
  @required_gitignore_patterns ["._*", ".DS_Store", "Thumbs.db", ".AppleDouble"]

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    violations =
      if opts[:changed] do
        check_staged_files(files)
      else
        check_full_repo()
      end

    gitignore_violations = check_gitignore()

    Helpers.to_result(violations ++ gitignore_violations)
  end

  @doc """
  Scans git-staged files for OS metadata contamination.
  """
  @spec check_staged_files([String.t()]) :: [Helpers.violation()]
  def check_staged_files(_files) do
    # In --changed mode, check ALL staged files (not just .ex lib files)
    staged =
      case System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACM"],
             stderr_to_stdout: true
           ) do
        {output, 0} -> String.split(output, "\n", trim: true)
        _ -> []
      end

    # Use staged files from git, not the filtered lib files
    scan_files(staged)
  end

  @doc """
  Scans the entire repository working tree for OS metadata junk.
  """
  @spec check_full_repo() :: [Helpers.violation()]
  def check_full_repo do
    # Use git ls-files to find tracked junk + check working tree
    tracked_violations = scan_tracked_files()
    worktree_violations = scan_worktree()

    (tracked_violations ++ worktree_violations)
    |> Enum.uniq_by(& &1.file)
  end

  @doc """
  Validates that .gitignore contains essential OS metadata exclusion patterns.
  """
  @spec check_gitignore() :: [Helpers.violation()]
  def check_gitignore do
    # Find .gitignore at repo root via git
    repo_root =
      case System.cmd("git", ["rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
        {path, 0} -> String.trim(path)
        _ -> "."
      end

    gitignore_path = Path.join(repo_root, ".gitignore")

    case File.read(gitignore_path) do
      {:ok, content} ->
        @required_gitignore_patterns
        |> Enum.reject(fn pattern ->
          String.contains?(content, pattern)
        end)
        |> Enum.map(fn missing_pattern ->
          Helpers.violation(
            gitignore_path,
            "MISSING_GITIGNORE_PATTERN",
            "Missing essential pattern: #{missing_pattern}",
            :hygiene
          )
        end)

      {:error, _} ->
        [
          Helpers.violation(
            gitignore_path,
            "NO_GITIGNORE",
            ".gitignore file missing — repository hygiene cannot be enforced",
            :hygiene
          )
        ]
    end
  end

  # Scan a list of file paths for OS metadata matches
  defp scan_files(file_paths) do
    Enum.flat_map(file_paths, fn path ->
      basename = Path.basename(path)

      if matches_junk_pattern?(basename) do
        category = categorize(basename)

        [
          Helpers.violation(
            path,
            "OS_METADATA_#{String.upcase(category)}",
            "#{category} metadata file detected: #{basename}",
            :hygiene
          )
        ]
      else
        []
      end
    end)
  end

  # Check if any junk files are tracked by git
  defp scan_tracked_files do
    case System.cmd("git", ["ls-files"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> scan_files()

      _ ->
        []
    end
  end

  # Scan working tree for junk files (untracked too)
  defp scan_worktree do
    # Use find to locate junk files, excluding .git directory
    patterns_args =
      [
        "-name",
        "._*",
        "-o",
        "-name",
        ".DS_Store",
        "-o",
        "-name",
        ".DS_Store?",
        "-o",
        "-name",
        ".AppleDouble",
        "-o",
        "-name",
        "Thumbs.db",
        "-o",
        "-name",
        "ehthumbs.db",
        "-o",
        "-name",
        "desktop.ini",
        "-o",
        "-name",
        ".Spotlight-*",
        "-o",
        "-name",
        ".Trashes",
        "-o",
        "-name",
        ".fseventsd",
        "-o",
        "-name",
        ".apdisk"
      ]

    args =
      [
        ".",
        "-not",
        "-path",
        "./.git/*",
        "-not",
        "-path",
        "./_build/*",
        "-not",
        "-path",
        "./deps/*",
        "-not",
        "-path",
        "./node_modules/*",
        "("
      ] ++ patterns_args ++ [")"]

    case System.cmd("find", args, stderr_to_stdout: true) do
      {output, _} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&String.trim_leading(&1, "./"))
        |> scan_files()

      _ ->
        []
    end
  end

  defp matches_junk_pattern?(basename) do
    Enum.any?(@all_patterns, &Regex.match?(&1, basename))
  end

  defp categorize(basename) do
    cond do
      Enum.any?(@apple_patterns, &Regex.match?(&1, basename)) -> "apple"
      Enum.any?(@windows_patterns, &Regex.match?(&1, basename)) -> "windows"
      true -> "unknown"
    end
  end
end
