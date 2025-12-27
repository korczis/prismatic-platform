defmodule Mix.Tasks.Aiad.Quality.Guard do
  @moduledoc """
  Mix task for quality infrastructure guard operations.

  ## Commands

      # Check tamper protection status
      mix aiad.quality.guard check

      # Validate staged changes against CODEOWNERS
      mix aiad.quality.guard validate

      # List protected files and authority requirements
      mix aiad.quality.guard list

      # Create baseline for tamper detection
      mix aiad.quality.guard baseline

      # Full security report
      mix aiad.quality.guard report

  ## Options

      --verbose     Show detailed output
      --json        Output in JSON format
      --fix         Attempt automatic fixes (where possible)
  """

  use Mix.Task

  @shortdoc "Quality infrastructure guard operations"

  @impl Mix.Task
  def run(args) do
    {opts, args, _} = OptionParser.parse(args,
      strict: [verbose: :boolean, json: :boolean, fix: :boolean],
      aliases: [v: :verbose, j: :json, f: :fix]
    )

    command = List.first(args) || "check"

    case command do
      "check" -> check_command(opts)
      "validate" -> validate_command(opts)
      "list" -> list_command(opts)
      "baseline" -> baseline_command(opts)
      "report" -> report_command(opts)
      _ -> usage()
    end
  end

  defp check_command(opts) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("TAMPER GUARD - Security Check")
    Mix.shell().info(String.duplicate("=", 80) <> "\n")

    # Check contract integrity
    Mix.shell().info("[1/4] Checking contract integrity...")
    contract_result = check_contract()
    print_result(contract_result, "Contract integrity")

    # Check bypass attempts
    Mix.shell().info("[2/4] Checking for bypass attempts...")
    bypass_result = check_bypasses()
    print_result(bypass_result, "Bypass detection")

    # Check protected files
    Mix.shell().info("[3/4] Checking protected file modifications...")
    files_result = check_protected_files()
    print_result(files_result, "Protected files")

    # Check hook integrity
    Mix.shell().info("[4/4] Checking hook integrity...")
    hooks_result = check_hooks()
    print_result(hooks_result, "Hook integrity")

    # Summary
    all_results = [contract_result, bypass_result, files_result, hooks_result]
    all_passed = Enum.all?(all_results, &(&1 == :ok))

    Mix.shell().info("\n" <> String.duplicate("=", 80))
    if all_passed do
      Mix.shell().info("RESULT: All security checks PASSED")
    else
      Mix.shell().error("RESULT: Security checks FAILED")
      System.halt(1)
    end
    Mix.shell().info(String.duplicate("=", 80) <> "\n")
  end

  defp validate_command(opts) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("CODEOWNERS VALIDATION - Staged Changes")
    Mix.shell().info(String.duplicate("=", 80) <> "\n")

    case get_staged_files() do
      [] ->
        Mix.shell().info("No files staged for commit")

      files ->
        Mix.shell().info("Validating #{length(files)} staged files...\n")

        Enum.each(files, fn file ->
          authority = get_required_authority(file)
          status = if authority == :l1, do: "[OK]", else: "[#{authority}]"
          color = if authority == :l1, do: :green, else: :yellow

          if authority != :l1 do
            Mix.shell().info("#{status} #{file} - requires #{authority_name(authority)}")
          else
            if opts[:verbose] do
              Mix.shell().info("#{status} #{file}")
            end
          end
        end)

        protected = Enum.filter(files, &(get_required_authority(&1) != :l1))

        Mix.shell().info("\n" <> String.duplicate("-", 80))
        if Enum.empty?(protected) do
          Mix.shell().info("All staged files are permitted for L1 (Regular Developer)")
        else
          Mix.shell().info("#{length(protected)} protected files require elevated authority")
          Mix.shell().info("Ensure CODEOWNERS approval is obtained before pushing")
        end
    end
  end

  defp list_command(opts) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("PROTECTED FILES - Authority Requirements")
    Mix.shell().info(String.duplicate("=", 80) <> "\n")

    protected_files = get_all_protected_files()

    # Group by authority level
    by_level = Enum.group_by(protected_files, & &1.authority)

    Enum.each([:l4, :l3, :l2], fn level ->
      files = Map.get(by_level, level, [])
      if not Enum.empty?(files) do
        Mix.shell().info("\n#{authority_name(level)}:")
        Mix.shell().info(String.duplicate("-", 40))
        Enum.each(files, fn %{path: path} ->
          Mix.shell().info("  #{path}")
        end)
      end
    end)

    if opts[:json] do
      json = Jason.encode!(protected_files, pretty: true)
      Mix.shell().info("\n\nJSON Output:\n#{json}")
    end
  end

  defp baseline_command(_opts) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("BASELINE CREATION - Tamper Detection")
    Mix.shell().info(String.duplicate("=", 80) <> "\n")

    files_to_baseline = [
      ".aiad/quality/contract.yml",
      ".githooks/pre-commit",
      ".githooks/pre-push",
      ".gitlab-ci.yml"
    ]

    Mix.shell().info("Creating baseline digests for critical files...\n")

    baseline_entries = Enum.flat_map(files_to_baseline, fn file ->
      if File.exists?(file) do
        digest = calculate_digest(file)
        Mix.shell().info("[OK] #{file}")
        ["#{digest}  #{file}"]
      else
        Mix.shell().info("[SKIP] #{file} (not found)")
        []
      end
    end)

    baseline_path = ".aiad/quality/baseline.sha256"
    baseline_content = Enum.join(baseline_entries, "\n") <> "\n"

    File.write!(baseline_path, baseline_content)

    Mix.shell().info("\n" <> String.duplicate("-", 80))
    Mix.shell().info("Baseline created: #{baseline_path}")
    Mix.shell().info("Files baselined: #{length(baseline_entries)}")
  end

  defp report_command(opts) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("SECURITY REPORT - Quality Infrastructure")
    Mix.shell().info(String.duplicate("=", 80) <> "\n")

    report = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      contract_status: check_contract(),
      bypass_status: check_bypasses(),
      protected_files_status: check_protected_files(),
      hooks_status: check_hooks(),
      user: get_current_user(),
      protected_files: get_all_protected_files()
    }

    if opts[:json] do
      json = Jason.encode!(report, pretty: true)
      Mix.shell().info(json)
    else
      Mix.shell().info("Timestamp: #{report.timestamp}")
      Mix.shell().info("User: #{report.user.username} (#{report.user.email})")
      Mix.shell().info("Authority: #{authority_name(report.user.authority)}")
      Mix.shell().info("")
      Mix.shell().info("Contract Status: #{inspect(report.contract_status)}")
      Mix.shell().info("Bypass Status: #{inspect(report.bypass_status)}")
      Mix.shell().info("Protected Files: #{inspect(report.protected_files_status)}")
      Mix.shell().info("Hooks Status: #{inspect(report.hooks_status)}")
      Mix.shell().info("")
      Mix.shell().info("Protected Files Count: #{length(report.protected_files)}")
    end
  end

  defp usage do
    Mix.shell().info("""

    Usage: mix aiad.quality.guard <command> [options]

    Commands:
      check      Check tamper protection status (default)
      validate   Validate staged changes against CODEOWNERS
      list       List protected files and authority requirements
      baseline   Create baseline for tamper detection
      report     Generate full security report

    Options:
      --verbose, -v   Show detailed output
      --json, -j      Output in JSON format
      --fix, -f       Attempt automatic fixes

    Examples:
      mix aiad.quality.guard check
      mix aiad.quality.guard validate --verbose
      mix aiad.quality.guard list --json
      mix aiad.quality.guard report --json > security-report.json

    """)
  end

  # Helper functions

  defp check_contract do
    contract_path = ".aiad/quality/contract.yml"
    digest_path = ".aiad/quality/contract.sha256"

    cond do
      not File.exists?(contract_path) -> {:error, "Contract missing"}
      not File.exists?(digest_path) -> {:error, "Digest missing"}
      true ->
        current = calculate_digest(contract_path)
        expected = File.read!(digest_path) |> String.split() |> List.first()

        if current == expected, do: :ok, else: {:error, "Digest mismatch"}
    end
  end

  defp check_bypasses do
    bypass_vars = [
      "SKIP_QUALITY_GATES", "NO_VERIFY", "BYPASS_QUALITY",
      "SKIP_QUALITY", "DISABLE_QUALITY", "SKIP_GATES"
    ]

    detected = Enum.filter(bypass_vars, &(System.get_env(&1) != nil))

    if Enum.empty?(detected), do: :ok, else: {:error, "Bypasses detected: #{inspect(detected)}"}
  end

  defp check_protected_files do
    case get_staged_files() do
      [] -> :ok
      files ->
        protected = Enum.filter(files, &(get_required_authority(&1) != :l1))
        if Enum.empty?(protected), do: :ok, else: {:warning, "#{length(protected)} protected files staged"}
    end
  end

  defp check_hooks do
    hooks = [".githooks/pre-commit", ".githooks/pre-push"]
    missing = Enum.filter(hooks, &(not File.exists?(&1)))

    if Enum.empty?(missing), do: :ok, else: {:warning, "Missing hooks: #{inspect(missing)}"}
  end

  defp print_result(:ok, name), do: Mix.shell().info("  [OK] #{name}")
  defp print_result({:warning, msg}, name), do: Mix.shell().info("  [WARN] #{name}: #{msg}")
  defp print_result({:error, msg}, name), do: Mix.shell().error("  [ERROR] #{name}: #{msg}")

  defp get_staged_files do
    case System.cmd("git", ["diff", "--cached", "--name-only"]) do
      {output, 0} -> output |> String.trim() |> String.split("\n", trim: true)
      _ -> []
    end
  end

  defp get_required_authority(file) do
    l4_files = [
      ".aiad/quality/contract.yml",
      ".aiad/quality/contract.sha256",
      ".github/CODEOWNERS"
    ]

    l3_prefixes = [".aiad/quality/guards/", ".githooks/", ".gitlab-ci"]

    cond do
      file in l4_files -> :l4
      Enum.any?(l3_prefixes, &String.starts_with?(file, &1)) -> :l3
      String.starts_with?(file, ".aiad/quality/lib/") -> :l2
      true -> :l1
    end
  end

  defp authority_name(:l1), do: "L1 (Regular Developer)"
  defp authority_name(:l2), do: "L2 (Quality Engineer)"
  defp authority_name(:l3), do: "L3 (Platform Architect)"
  defp authority_name(:l4), do: "L4 (Supreme Authority)"

  defp get_all_protected_files do
    [
      %{path: ".aiad/quality/contract.yml", authority: :l4},
      %{path: ".aiad/quality/contract.sha256", authority: :l4},
      %{path: ".github/CODEOWNERS", authority: :l4},
      %{path: ".aiad/quality/guards/", authority: :l3},
      %{path: ".githooks/pre-commit", authority: :l3},
      %{path: ".githooks/pre-push", authority: :l3},
      %{path: ".gitlab-ci.yml", authority: :l3},
      %{path: ".aiad/quality/lib/mix/tasks/", authority: :l2}
    ]
  end

  defp get_current_user do
    {name, _} = System.cmd("git", ["config", "user.name"])
    {email, _} = System.cmd("git", ["config", "user.email"])

    %{
      username: String.trim(name),
      email: String.trim(email),
      authority: :l1  # Default, would be determined by team management system
    }
  end

  defp calculate_digest(file_path) do
    :crypto.hash(:sha256, File.read!(file_path))
    |> Base.encode16(case: :lower)
  end
end
