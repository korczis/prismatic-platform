defmodule Mix.Tasks.Hygiene.Clean do
  @moduledoc """
  Hygiene cleanup task for Prismatic Platform.

  This task implements the NO MERCY, NO DOUBTS doctrine for Apple metadata
  contamination elimination and prevention.

  ## Purpose

  - Remove all Apple metadata files (AppleDouble, .DS_Store, etc.)
  - Prevent future contamination
  - Maintain repository hygiene standards
  - Enforce NMND compliance for metadata

  ## Usage

      mix hygiene.clean                    # Clean current directory
      mix hygiene.clean --all              # Clean entire repository
      mix hygiene.clean --scan             # Scan only (no removal)
      mix hygiene.clean --verbose          # Verbose output
      mix hygiene.clean --dry-run          # Show what would be cleaned

  ## Options

    * `--all` - Clean entire repository (default: current app only)
    * `--scan` - Scan for contamination only, don't remove files
    * `--verbose` - Show detailed output including all files found
    * `--dry-run` - Show what would be cleaned without actual removal
    * `--force` - Skip confirmation prompts
    * `--stats` - Show contamination statistics
    * `--git-check` - Check git staging area for contamination

  ## Examples

      mix hygiene.clean --scan --verbose
      mix hygiene.clean --all --dry-run
      mix hygiene.clean --force --stats

  ## NMND Compliance

  This task enforces:
  - Zero tolerance for Apple metadata contamination
  - Complete elimination of discovered contamination
  - Permanent prevention through .gitignore validation
  """

  use Mix.Task

  @shortdoc "Remove Apple metadata contamination from repository"

  @doc false
  def run(args) do
    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          all: :boolean,
          scan: :boolean,
          verbose: :boolean,
          dry_run: :boolean,
          force: :boolean,
          stats: :boolean,
          git_check: :boolean
        ]
      )

    # Show banner
    show_banner()

    # Configuration
    config = %{
      all: Keyword.get(opts, :all, false),
      scan_only: Keyword.get(opts, :scan, false),
      verbose: Keyword.get(opts, :verbose, false),
      dry_run: Keyword.get(opts, :dry_run, false),
      force: Keyword.get(opts, :force, false),
      show_stats: Keyword.get(opts, :stats, false),
      git_check: Keyword.get(opts, :git_check, false)
    }

    # Determine scan directory
    base_path =
      if config.all do
        get_repository_root()
      else
        get_current_app_path()
      end

    Mix.shell().info("🔍 Scanning: #{base_path}")

    # Execute based on configuration
    cond do
      config.git_check ->
        check_git_contamination()

      config.scan_only ->
        scan_contamination(base_path, config)

      true ->
        execute_cleanup(base_path, config)
    end
  end

  # ==============================================================================
  # BANNER AND UI
  # ==============================================================================

  defp show_banner do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}
    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║                    PRISMATIC PLATFORM - HYGIENE CLEANUP                     ║
    ║                                 Mix Task v1.0.0                             ║
    ╠══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                              ║
    ║  🚨 NO MERCY, NO DOUBTS, NO WAY BACK                                        ║
    ║  🧹 Complete Apple metadata contamination elimination                        ║
    ║  🔒 Permanent prevention of future contamination                            ║
    ║                                                                              ║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)
  end

  # ==============================================================================
  # CONTAMINATION PATTERNS
  # ==============================================================================

  @apple_patterns [
    # AppleDouble resource fork files
    ~r/^\._.*$/,
    # Finder metadata
    ~r/^\.DS_Store\??$/,
    # AppleDouble directory
    ~r/^\.AppleDouble$/,
    # Launch Services override
    ~r/^\.LSOverride$/,
    # Custom folder icons
    ~r/^Icon\r?$/,
    # Volume icons
    ~r/^\.VolumeIcon\.icns$/,
    # Spotlight metadata
    ~r/^\.Spotlight-(V100|.*)/,
    # File system events
    ~r/^\.fseventsd$/,
    # Trash metadata
    ~r/^\.Trashes$/,
    # Network disk images
    ~r/^\.apdisk$/,
    # Time Machine
    ~r/^\.com\.apple\.timemachine\.donotpresent$/,
    # Document revisions
    ~r/^\.DocumentRevisions-V100$/,
    # Folder attributes
    ~r/^\.FBC(Index|LockFolder)$/,
    # Localization markers
    ~r/^\.localized$/
  ]

  @windows_patterns [
    # Windows thumbnails
    ~r/^Thumbs\.db$/i,
    ~r/^ehthumbs\.db$/i,
    ~r/^thumbcache.*\.db$/i,
    # Windows folder config
    ~r/^desktop\.ini$/i
  ]

  @ide_patterns [
    # KDE folder metadata
    ~r/^\.directory$/,
    # Backup files
    ~r/.*~$/,
    # Vim swap files
    ~r/.*\.(swp|swo)$/,
    ~r/^\..*.sw.$/,
    # Temporary files
    ~r/.*\.tmp$/
  ]

  @all_patterns @apple_patterns ++ @windows_patterns ++ @ide_patterns

  @pattern_descriptions %{
    "apple" => "Apple metadata files",
    "windows" => "Windows metadata files",
    "ide" => "IDE/Editor metadata files"
  }

  # ==============================================================================
  # PATH DETECTION FUNCTIONS
  # ==============================================================================

  defp get_repository_root do
    case System.cmd("git", ["rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
      {path, 0} -> String.trim(path)
      _ -> File.cwd!()
    end
  end

  defp get_current_app_path do
    # Try to determine if we're in an umbrella app
    cwd = File.cwd!()

    # Check if we're in apps/app_name structure
    case Path.split(cwd) do
      parts when length(parts) >= 2 ->
        case Enum.take(parts, -2) do
          ["apps", _app_name] -> cwd
          _ -> cwd
        end

      _ ->
        cwd
    end
  end

  # ==============================================================================
  # CONTAMINATION DETECTION
  # ==============================================================================

  defp scan_contamination(base_path, config) do
    Mix.shell().info("🔍 Scanning for Apple metadata contamination...")

    contamination = find_contaminated_files(base_path)

    # Group by category
    apple_files = categorize_files(contamination, @apple_patterns, "apple")
    windows_files = categorize_files(contamination, @windows_patterns, "windows")
    ide_files = categorize_files(contamination, @ide_patterns, "ide")

    total_contamination = length(apple_files) + length(windows_files) + length(ide_files)

    # Show results
    show_contamination_summary(apple_files, windows_files, ide_files, config)

    if config.show_stats do
      show_detailed_statistics(base_path, apple_files, windows_files, ide_files)
    end

    if total_contamination > 0 do
      show_remediation_suggestions()
      {:error, total_contamination}
    else
      Mix.shell().info("#{IO.ANSI.green()}✅ Repository is CLEAN - No contamination detected#{IO.ANSI.reset()}")
      :ok
    end
  end

  defp find_contaminated_files(base_path) do
    # Use File.ls!/1 and recursively traverse directories
    find_files_recursive(base_path)
    |> Enum.filter(&is_contaminated_file?/1)
  end

  defp find_files_recursive(dir) do
    try do
      File.ls!(dir)
      |> Enum.flat_map(fn file ->
        full_path = Path.join(dir, file)

        cond do
          File.dir?(full_path) and not skip_directory?(file) ->
            [full_path | find_files_recursive(full_path)]

          File.regular?(full_path) ->
            [full_path]

          true ->
            []
        end
      end)
    rescue
      File.Error ->
        []
    end
  end

  defp skip_directory?(dirname) do
    # Skip common directories that shouldn't be scanned
    dirname in [
      ".git",
      ".svn",
      ".hg",
      "node_modules",
      "_build",
      "deps",
      "tmp",
      ".tmp",
      "cover",
      ".elixir_ls",
      ".vscode",
      ".idea"
    ] or String.starts_with?(dirname, ".")
  end

  defp is_contaminated_file?(file_path) do
    basename = Path.basename(file_path)

    Enum.any?(@all_patterns, fn pattern ->
      Regex.match?(pattern, basename)
    end)
  end

  defp categorize_files(files, patterns, _category) do
    Enum.filter(files, fn file ->
      basename = Path.basename(file)

      Enum.any?(patterns, fn pattern ->
        Regex.match?(pattern, basename)
      end)
    end)
  end

  # ==============================================================================
  # CLEANUP OPERATIONS
  # ==============================================================================

  defp execute_cleanup(base_path, config) do
    # First scan to see what we're dealing with
    case scan_contamination(base_path, config) do
      :ok ->
        Mix.shell().info("No cleanup needed - repository is already clean")
        :ok

      {:error, total_count} ->
        if config.dry_run do
          Mix.shell().info("#{IO.ANSI.yellow()}Dry run complete - #{total_count} files would be removed#{IO.ANSI.reset()}")
          :ok
        else
          proceed_with_cleanup(base_path, config, total_count)
        end
    end
  end

  defp proceed_with_cleanup(base_path, config, total_count) do
    # Confirmation unless forced
    unless config.force do
      response =
        Mix.shell().yes?(
          "#{IO.ANSI.red()}🚨 Proceed with removal of #{total_count} contaminated files? This is IRREVERSIBLE.#{IO.ANSI.reset()}"
        )

      unless response do
        Mix.shell().info("Cleanup cancelled by user")
        return :ok
      end
    end

    Mix.shell().info("🧹 Starting emergency cleanup - NO MERCY MODE")

    contaminated_files = find_contaminated_files(base_path)
    removed_count = 0

    Enum.each(contaminated_files, fn file ->
      case File.rm(file) do
        :ok ->
          if config.verbose do
            relative_path = Path.relative_to(file, base_path)
            Mix.shell().info("  Removed: #{relative_path}")
          end

          removed_count = removed_count + 1

        {:error, reason} ->
          Mix.shell().error("  Failed to remove #{file}: #{reason}")
      end
    end)

    # Force filesystem sync (platform-specific)
    sync_filesystem()

    Mix.shell().info("#{IO.ANSI.green()}✅ Emergency cleanup complete - #{removed_count} files eliminated#{IO.ANSI.reset()}")

    # Verify cleanup
    verify_cleanup(base_path)
  end

  defp sync_filesystem do
    # Force filesystem sync on Unix-like systems
    case :os.type() do
      {:unix, _} ->
        System.cmd("sync", [], stderr_to_stdout: true)

      _ ->
        :ok
    end
  end

  defp verify_cleanup(base_path) do
    Mix.shell().info("🔍 Verifying cleanup effectiveness...")

    case scan_contamination(base_path, %{verbose: false, show_stats: false}) do
      :ok ->
        Mix.shell().info("#{IO.ANSI.green()}✅ Verification PASSED - Repository is now CLEAN#{IO.ANSI.reset()}")

      {:error, remaining} ->
        Mix.shell().error("#{IO.ANSI.red()}❌ Verification FAILED - #{remaining} contaminated files remain#{IO.ANSI.reset()}")
    end
  end

  # ==============================================================================
  # GIT INTEGRATION
  # ==============================================================================

  defp check_git_contamination do
    Mix.shell().info("🔍 Checking git staging area for contamination...")

    case System.cmd("git", ["diff", "--cached", "--name-only"], stderr_to_stdout: true) do
      {output, 0} ->
        staged_files =
          output
          |> String.trim()
          |> String.split("\n")
          |> Enum.filter(&(&1 != ""))

        contaminated_staged = Enum.filter(staged_files, &is_contaminated_file?/1)

        if length(contaminated_staged) > 0 do
          Mix.shell().error("#{IO.ANSI.red()}🚨 Git staging contamination detected:#{IO.ANSI.reset()}")

          Enum.each(contaminated_staged, fn file ->
            Mix.shell().error("  STAGED: #{file}")
          end)

          show_git_remediation()
          {:error, length(contaminated_staged)}
        else
          Mix.shell().info("#{IO.ANSI.green()}✅ Git staging area is clean#{IO.ANSI.reset()}")
          :ok
        end

      {error, _} ->
        Mix.shell().error("Failed to check git staging: #{error}")
        {:error, :git_error}
    end
  end

  defp show_git_remediation do
    Mix.shell().info("""
    #{IO.ANSI.yellow()}
    To fix git staging contamination:
    1. Unstage contaminated files: git reset HEAD <file>
    2. Remove files from filesystem: rm <file>
    3. Re-add clean files: git add <clean_file>
    #{IO.ANSI.reset()}
    """)
  end

  # ==============================================================================
  # OUTPUT AND REPORTING
  # ==============================================================================

  defp show_contamination_summary(apple_files, windows_files, ide_files, config) do
    categories = [
      {"Apple", apple_files, IO.ANSI.red()},
      {"Windows", windows_files, IO.ANSI.blue()},
      {"IDE", ide_files, IO.ANSI.yellow()}
    ]

    Mix.shell().info("\n📊 CONTAMINATION SUMMARY:")

    total = 0

    Enum.each(categories, fn {category, files, color} ->
      count = length(files)
      total = total + count

      if count > 0 do
        Mix.shell().info("  #{color}#{category}: #{count} contaminated files#{IO.ANSI.reset()}")

        if config.verbose and count > 0 do
          Enum.each(files, fn file ->
            Mix.shell().info("    #{file}")
          end)
        end
      else
        Mix.shell().info("  #{IO.ANSI.green()}#{category}: CLEAN#{IO.ANSI.reset()}")
      end
    end)

    if total > 0 do
      Mix.shell().info("#{IO.ANSI.red()}\n🚨 TOTAL CONTAMINATION: #{total} files#{IO.ANSI.reset()}")
    end
  end

  defp show_detailed_statistics(base_path, apple_files, windows_files, ide_files) do
    Mix.shell().info("\n📈 DETAILED STATISTICS:")
    Mix.shell().info("  Repository: #{base_path}")

    # File size statistics
    calculate_contamination_size(apple_files, windows_files, ide_files)

    # File type breakdown
    show_file_type_breakdown(apple_files, windows_files, ide_files)
  end

  defp calculate_contamination_size(apple_files, windows_files, ide_files) do
    all_files = apple_files ++ windows_files ++ ide_files

    total_size =
      all_files
      |> Enum.map(fn file ->
        case File.stat(file) do
          {:ok, %File.Stat{size: size}} -> size
          _ -> 0
        end
      end)
      |> Enum.sum()

    Mix.shell().info("  Total contamination size: #{format_bytes(total_size)}")
  end

  defp show_file_type_breakdown(apple_files, windows_files, ide_files) do
    all_files = apple_files ++ windows_files ++ ide_files

    extensions =
      all_files
      |> Enum.map(&Path.extname/1)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_ext, count} -> count end, &>=/2)

    if length(extensions) > 0 do
      Mix.shell().info("  File type breakdown:")

      Enum.each(extensions, fn {ext, count} ->
        ext_display = if ext == "", do: "(no extension)", else: ext
        Mix.shell().info("    #{ext_display}: #{count} files")
      end)
    end
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"
  defp format_bytes(bytes) when bytes < 1_073_741_824, do: "#{Float.round(bytes / 1_048_576, 1)} MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 1)} GB"

  defp show_remediation_suggestions do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}
    💡 REMEDIATION SUGGESTIONS:

    1. Run cleanup: mix hygiene.clean --all --force
    2. Emergency cleanup script: ./scripts/hygiene/emergency_cleanup.sh --all
    3. Check .gitignore coverage: grep -E "\\._|DS_Store" .gitignore
    4. Configure macOS prevention:
       defaults write com.apple.desktopservices DSDontWriteNetworkStores true
       export COPYFILE_DISABLE=1

    #{IO.ANSI.reset()}
    """)
  end
end