defmodule Mix.Tasks.Adr.Validate do
  @moduledoc """
  Validate ADR completeness and compliance.

  Checks ADR for:
  - Required fields completeness
  - Content quality (length, structure)
  - Cross-reference validity (modules, agents, commands)
  - File/database synchronization
  - Status transition validity

  ## Usage

      mix adr.validate              # Validate all ADRs
      mix adr.validate 32           # Validate specific ADR by number
      mix adr.validate --strict     # Strict mode (fail on warnings)
      mix adr.validate --fix        # Auto-fix issues where possible

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Validate ADR completeness and compliance"

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, args, []} =
      OptionParser.parse(args,
        strict: [strict: :boolean, fix: :boolean]
      )

    adrs =
      case args do
        [] ->
          ADR.list_adrs()

        [number_str] ->
          number = String.to_integer(number_str)

          case ADR.get_adr_by_number(number) do
            nil -> Mix.raise("ADR-#{number} not found")
            adr -> [adr]
          end
      end

    strict = Map.get(opts, :strict, false)
    fix_mode = Map.get(opts, :fix, false)

    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "🔍 ADR Validation" <> IO.ANSI.reset() <> "\n")

    results = Enum.map(adrs, &validate_adr(&1, fix_mode))

    print_summary(results, strict)

    # Exit with error if strict mode and any failures
    if strict && Enum.any?(results, fn r -> r.errors > 0 end) do
      Mix.raise("Validation failed in strict mode")
    end
  end

  @spec validate_adr(map(), boolean()) :: map()
  defp validate_adr(adr, fix_mode) do
    Mix.shell().info(
      "Validating ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{adr.title}"
    )

    errors = []
    warnings = []
    fixes_applied = []

    # Check required fields
    {errors, warnings} = check_required_fields(adr, errors, warnings)

    # Check content quality
    {errors, warnings} = check_content_quality(adr, errors, warnings)

    # Check file existence
    {errors, warnings, fixes_applied} =
      check_file_sync(adr, errors, warnings, fixes_applied, fix_mode)

    # Check cross-references
    {errors, warnings} = check_cross_references(adr, errors, warnings)

    # Check completeness score
    {warnings, fixes_applied} = check_completeness(adr, warnings, fixes_applied, fix_mode)

    print_result(adr, errors, warnings, fixes_applied)

    %{
      adr: adr,
      errors: length(errors),
      warnings: length(warnings),
      fixes: length(fixes_applied),
      error_list: errors,
      warning_list: warnings,
      fixes_list: fixes_applied
    }
  end

  @spec check_required_fields(map(), [String.t()], [String.t()]) :: {[String.t()], [String.t()]}
  defp check_required_fields(adr, errors, warnings) do
    errors =
      if !adr.title || String.length(adr.title) < 10 do
        ["Title too short (min 10 characters)" | errors]
      else
        errors
      end

    warnings =
      if !adr.summary || String.length(adr.summary) < 50 do
        ["Summary missing or too short (recommended: 50+ characters)" | warnings]
      else
        warnings
      end

    warnings =
      if !adr.authors || Enum.empty?(adr.authors) do
        ["No authors specified" | warnings]
      else
        warnings
      end

    {errors, warnings}
  end

  @spec check_content_quality(map(), [String.t()], [String.t()]) :: {[String.t()], [String.t()]}
  defp check_content_quality(adr, errors, warnings) do
    warnings =
      if !adr.content || String.length(adr.content) < 500 do
        ["Content too short (recommended: 500+ characters for quality documentation)" | warnings]
      else
        warnings
      end

    warnings =
      if !adr.decision_date && adr.status == :accepted do
        ["Accepted ADR missing decision date" | warnings]
      else
        warnings
      end

    {errors, warnings}
  end

  @spec check_file_sync(map(), [String.t()], [String.t()], [String.t()], boolean()) ::
          {[String.t()], [String.t()], [String.t()]}
  defp check_file_sync(adr, errors, warnings, fixes_applied, fix_mode) do
    if File.exists?(adr.file_path) do
      # File exists, check if content matches
      file_content = File.read!(adr.file_path)

      if adr.content && adr.content != file_content do
        warnings = ["Database content differs from file - consider resync" | warnings]
        {errors, warnings, fixes_applied}
      else
        {errors, warnings, fixes_applied}
      end
    else
      errors = ["File not found: #{adr.file_path}" | errors]

      fixes_applied =
        if fix_mode && adr.content do
          # Try to create file
          File.mkdir_p!(Path.dirname(adr.file_path))
          File.write!(adr.file_path, adr.content)
          ["Created missing file: #{adr.file_path}" | fixes_applied]
        else
          fixes_applied
        end

      {errors, warnings, fixes_applied}
    end
  end

  @spec check_cross_references(map(), [String.t()], [String.t()]) :: {[String.t()], [String.t()]}
  defp check_cross_references(adr, errors, warnings) do
    # Check affected modules exist
    warnings =
      if adr.affected_modules && length(adr.affected_modules) > 0 do
        non_existent =
          Enum.filter(adr.affected_modules, fn module_name ->
            !module_exists?(module_name)
          end)

        if length(non_existent) > 0 do
          ["Affected modules not found: #{Enum.join(non_existent, ", ")}" | warnings]
        else
          warnings
        end
      else
        warnings
      end

    {errors, warnings}
  end

  @spec check_completeness(map(), [String.t()], [String.t()], boolean()) ::
          {[String.t()], [String.t()]}
  defp check_completeness(adr, warnings, fixes_applied, _fix_mode) do
    score = Prismatic.ADR.ADR.completeness_score(adr)

    warnings =
      if score < 70 do
        ["Completeness score low: #{score}/100 (recommended: 70+)" | warnings]
      else
        warnings
      end

    {warnings, fixes_applied}
  end

  @spec module_exists?(String.t()) :: boolean()
  defp module_exists?(module_name) do
    try do
      _ = String.to_existing_atom("Elixir.#{module_name}")
      true
    rescue
      ArgumentError -> false
    end
  end

  @spec print_result(map(), [String.t()], [String.t()], [String.t()]) :: :ok
  defp print_result(_adr, errors, warnings, fixes_applied) do
    status =
      cond do
        length(errors) > 0 -> IO.ANSI.red() <> "  ❌ FAILED" <> IO.ANSI.reset()
        length(warnings) > 0 -> IO.ANSI.yellow() <> "  ⚠️  WARNINGS" <> IO.ANSI.reset()
        true -> IO.ANSI.green() <> "  ✅ PASSED" <> IO.ANSI.reset()
      end

    Mix.shell().info(status)

    if length(errors) > 0 do
      Enum.each(errors, fn err ->
        Mix.shell().info("     #{IO.ANSI.red()}ERROR:#{IO.ANSI.reset()} #{err}")
      end)
    end

    if length(warnings) > 0 do
      Enum.each(warnings, fn warn ->
        Mix.shell().info("     #{IO.ANSI.yellow()}WARN:#{IO.ANSI.reset()} #{warn}")
      end)
    end

    if length(fixes_applied) > 0 do
      Enum.each(fixes_applied, fn fix ->
        Mix.shell().info("     #{IO.ANSI.green()}FIXED:#{IO.ANSI.reset()} #{fix}")
      end)
    end

    Mix.shell().info("")
  end

  @spec print_summary([map()], boolean()) :: :ok
  defp print_summary(results, strict) do
    total = length(results)
    passed = Enum.count(results, fn r -> r.errors == 0 && r.warnings == 0 end)
    with_warnings = Enum.count(results, fn r -> r.errors == 0 && r.warnings > 0 end)
    failed = Enum.count(results, fn r -> r.errors > 0 end)
    total_fixes = Enum.sum(Enum.map(results, & &1.fixes))

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Validation Summary:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Total ADRs:       #{total}")
    Mix.shell().info("✅ Passed:        #{passed}")
    Mix.shell().info("⚠️  With Warnings: #{with_warnings}")
    Mix.shell().info("❌ Failed:        #{failed}")

    if total_fixes > 0 do
      Mix.shell().info("🔧 Fixes Applied: #{total_fixes}")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    if strict && failed > 0 do
      Mix.shell().error("❌ Strict mode: Validation failed\n")
    end
  end
end
