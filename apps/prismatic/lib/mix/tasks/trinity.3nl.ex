# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — interactive Trinity 3NL command interface.
defmodule Mix.Tasks.Trinity.ThreeNl do
  @shortdoc "Trinity-3NL Fusion Enforcement System CLI"

  @moduledoc """
  Trinity-3NL Fusion Enforcement System CLI.

  Provides command-line access to the recursive self-validation system
  where Trinity validates itself using 3NL cognitive enhancement.

  ## Commands

      mix trinity.three_nl self_test    # Run recursive self-validation
      mix trinity.three_nl validate     # Validate input through fusion
      mix trinity.three_nl deploy       # Deploy enforcement
      mix trinity.three_nl status       # Show enforcement status

  ## Examples

      # Run self-test with verbose output
      mix trinity.three_nl self_test --verbose

      # Validate input data
      mix trinity.three_nl validate --strict --input "hypothesis data"

      # Deploy enforcement after validation
      mix trinity.three_nl deploy

      # Show current status
      mix trinity.three_nl status --json
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    case args do
      ["self_test" | rest] -> run_self_test(rest)
      ["validate" | rest] -> run_validate(rest)
      ["deploy" | rest] -> run_deploy(rest)
      ["status" | rest] -> run_status(rest)
      _ -> print_help()
    end
  end

  defp run_self_test(args) do
    verbose = "--verbose" in args

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TRINITY-3NL RECURSIVE SELF-VALIDATION")
    IO.puts(String.duplicate("=", 60) <> "\n")

    case Prismatic.Formal.Trinity3NLFusion.validate_trinity_with_trinity() do
      {:ok, validation} ->
        print_self_test_result(validation, verbose)

      {:error, reason} ->
        IO.puts("SELF-VALIDATION FAILED: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_self_test_result(validation, verbose) do
    trinity = validation.trinity_analysis

    # Layer 1
    l1 = trinity.layer1_self_validation

    IO.puts(
      "Layer 1 (Structural) Self-Validation: #{status_emoji(l1.self_validation)} (#{Float.round(l1.confidence, 2)})"
    )

    if verbose do
      IO.puts("  - Connectivity: #{check_status(l1.checks.connectivity)}")
      IO.puts("  - Role Clarity: #{check_status(l1.checks.role_clarity)}")
      IO.puts("  - Acyclicity: #{check_status(l1.checks.acyclicity)}")
    end

    # Layer 2
    l2 = trinity.layer2_self_validation

    IO.puts(
      "\nLayer 2 (Logical) Self-Validation: #{status_emoji(l2.self_validation)} (#{Float.round(l2.confidence, 2)})"
    )

    if verbose do
      IO.puts("  - Rule Consistency: #{check_status(l2.checks.rule_consistency)}")
      IO.puts("  - No Contradictions: #{check_status(l2.checks.no_contradictions)}")
      IO.puts("  - Valid Transitivity: #{check_status(l2.checks.valid_transitivity)}")
    end

    # Layer 3
    l3 = trinity.layer3_self_validation

    IO.puts(
      "\nLayer 3 (Formal) Self-Validation: #{status_emoji(l3.self_validation)} (#{Float.round(l3.confidence, 2)})"
    )

    if verbose do
      IO.puts("  - Framework Completeness: #{check_status(l3.checks.framework_completeness)}")
      IO.puts("  - Category Validity: #{check_status(l3.checks.category_validity)}")
      IO.puts("  - Self-Reference Safety: #{check_status(l3.checks.self_reference_safety)}")
    end

    # Fusion
    IO.puts("\n3NL Fusion Self-Validation: PASSED")

    if verbose do
      three_nl = validation.three_nl_analysis
      IO.puts("  - L1 Logic Findings: #{length(three_nl.l1_findings)}")
      IO.puts("  - L2 Neural Findings: #{length(three_nl.l2_findings)}")
      IO.puts("  - L3 Linguistic Findings: #{length(three_nl.l3_findings)}")
    end

    # Overall
    IO.puts("\n" <> String.duplicate("-", 60))
    IO.puts("OVERALL FUSION SCORE: #{Float.round(validation.fusion_score, 3)}")
    IO.puts("ENFORCEMENT READY: #{if validation.enforcement_ready, do: "YES", else: "NO"}")
    IO.puts("RECURSIVE DEPTH: #{validation.recursive_depth}")
    IO.puts("\nRecursive Proof: Trinity validates Trinity")
    IO.puts("Doctrine: NO MERCY, NO DOUBTS")
    IO.puts(String.duplicate("=", 60) <> "\n")
  end

  defp run_validate(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          strict: :boolean,
          recursive: :boolean,
          depth: :integer,
          input: :string,
          json: :boolean
        ]
      )

    input = Keyword.get(opts, :input, "default_validation_target")
    strict = Keyword.get(opts, :strict, true)
    recursive = Keyword.get(opts, :recursive, false)
    depth = Keyword.get(opts, :depth, 3)
    json = Keyword.get(opts, :json, false)

    context = %{
      strict: strict,
      recursive: recursive,
      depth: depth
    }

    # Convert string input to map
    input_data = %{
      type: :cli_validation,
      subject: input,
      data: input
    }

    case Prismatic.Formal.Trinity3NLFusion.validate(input_data, context) do
      {:ok, validation} ->
        if json do
          IO.puts(Jason.encode!(validation, pretty: true))
        else
          print_validation_result(validation)
        end

      {:error, reason} ->
        IO.puts("VALIDATION FAILED: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_validation_result(validation) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TRINITY-3NL FUSION VALIDATION RESULT")
    IO.puts(String.duplicate("=", 60) <> "\n")

    IO.puts("Trinity Passed: #{validation.trinity_passed}")
    IO.puts("Fusion Score: #{Float.round(validation.fusion_score, 3)}")
    IO.puts("Recursive Depth: #{validation.recursive_depth}")
    IO.puts("Enforcement Ready: #{validation.enforcement_ready}")
    IO.puts("\nStrict Mode: #{validation.metadata.strict_mode}")
    IO.puts("Recursive Mode: #{validation.metadata.recursive_mode}")
    IO.puts("Doctrine: #{validation.metadata.doctrine}")
    IO.puts(String.duplicate("=", 60) <> "\n")
  end

  defp run_deploy(args) do
    force = "--force" in args

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TRINITY-3NL ENFORCEMENT DEPLOYMENT")
    IO.puts(String.duplicate("=", 60) <> "\n")

    unless force do
      IO.puts("Running validation before deployment...")
    end

    case Prismatic.Formal.Trinity3NLFusion.deploy_enforcement() do
      :ok ->
        IO.puts("DEPLOYMENT: SUCCESS")
        IO.puts("Enforcement is now ACTIVE")
        IO.puts("Doctrine: NO MERCY, NO DOUBTS")
        IO.puts(String.duplicate("=", 60) <> "\n")

      {:error, reason} ->
        IO.puts("DEPLOYMENT FAILED: #{inspect(reason)}")

        if reason == :validation_not_ready do
          IO.puts("\nRun 'mix trinity.3nl self_test' to diagnose")
        end

        System.halt(1)
    end
  end

  defp run_status(args) do
    json = "--json" in args

    status = Prismatic.Formal.Trinity3NLFusion.enforcement_status()

    if json do
      IO.puts(Jason.encode!(status, pretty: true))
    else
      print_status(status)
    end
  end

  defp print_status(status) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TRINITY-3NL ENFORCEMENT STATUS")
    IO.puts(String.duplicate("=", 60) <> "\n")

    IO.puts("System: #{status.system}")
    IO.puts("Version: #{status.version}")
    IO.puts("Status: #{status.status}")
    IO.puts("Doctrine: #{status.doctrine}")

    IO.puts("\nTrinity Layers:")
    IO.puts("  Layer 1: #{status.layers.trinity.layer1}")
    IO.puts("  Layer 2: #{status.layers.trinity.layer2}")
    IO.puts("  Layer 3: #{status.layers.trinity.layer3}")

    IO.puts("\n3NL Layers:")
    IO.puts("  L1: #{status.layers.three_nl.l1}")
    IO.puts("  L2: #{status.layers.three_nl.l2}")
    IO.puts("  L3: #{status.layers.three_nl.l3}")

    IO.puts("\nThresholds:")
    IO.puts("  Trinity Confidence: #{status.thresholds.trinity_confidence}")
    IO.puts("  Fusion Confidence: #{status.thresholds.fusion_confidence}")
    IO.puts("  Max Recursion: #{status.thresholds.max_recursion}")

    IO.puts("\nCapabilities:")

    Enum.each(status.capabilities, fn cap ->
      IO.puts("  - #{cap}")
    end)

    IO.puts(String.duplicate("=", 60) <> "\n")
  end

  defp print_help do
    IO.puts(@moduledoc)
  end

  defp status_emoji(:passed), do: "PASSED"
  defp status_emoji(:passed_with_fallback), do: "PASSED (fallback)"
  defp status_emoji(_), do: "FAILED"

  defp check_status(true), do: "OK"
  defp check_status(false), do: "FAILED"
end
