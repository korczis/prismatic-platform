defmodule Mix.Tasks.Aiad.Gates.ExplainTest do
  @moduledoc """
  `Mix.Tasks.Aiad.Gates.Explain.run/1` shells out to `QualityGuards` and can
  call `exit/1` on failure, so it is not exercised directly inside ExUnit.
  This pins the task's Mix contract and guards the ZERO:TO_ATOM_OK doc-string
  regression: the "Safe Atom Conversion" remediation example must keep
  demonstrating the banned `String.to_atom/1` call as inert documentation
  text (never a live invocation) alongside its `# ZERO:TO_ATOM_OK` marker,
  and its `String.to_existing_atom/1` counterpart.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Aiad.Gates.Explain

  @source_path Path.join([
                 __DIR__,
                 "..",
                 "..",
                 "..",
                 "lib",
                 "mix",
                 "tasks",
                 "aiad.gates.explain.ex"
               ])

  test "is loaded and implements the Mix.Task behaviour" do
    assert Code.ensure_loaded?(Explain)
    assert function_exported?(Explain, :run, 1)
  end

  test "declares a non-empty @shortdoc" do
    shortdoc = Mix.Task.shortdoc(Explain)

    assert is_binary(shortdoc)
    assert shortdoc != ""
  end

  test "is discoverable via its canonical CLI name" do
    assert Mix.Task.task_name(Explain) == "aiad.gates.explain"
  end

  test "security remediation doc example carries the ZERO:TO_ATOM_OK marker" do
    source = File.read!(@source_path)

    assert source =~ "# ZERO:TO_ATOM_OK",
           "expected the security remediation doc example to carry the " <>
             "ZERO:TO_ATOM_OK marker within the enforcement scanner's " <>
             "3-line window of the String.to_atom(user_input) example line"

    assert source =~ "String.to_atom(user_input)",
           "expected the 'UNSAFE' doc-string example to still demonstrate " <>
             "the banned pattern it is documenting"

    assert source =~ "String.to_existing_atom(user_input)",
           "expected the paired 'SAFE' doc-string example to still show the " <>
             "remediation for the unsafe pattern above it"
  end

  @fixture_report %{
    "gates" => [
      %{
        "name" => "compile_warnings",
        "status" => "fail",
        "message" => "3 compiler warnings",
        "duration_ms" => 120,
        "violations" => ["lib/foo.ex:10: unused variable"],
        "metadata" => %{}
      },
      %{
        "name" => "format",
        "status" => "passed",
        "message" => "formatted",
        "duration_ms" => 5,
        "violations" => [],
        "metadata" => %{}
      }
    ]
  }

  test "run/1 explains only failed gates from a report file" do
    report_path =
      Path.join(
        System.tmp_dir!(),
        "gates_explain_fixture_#{System.unique_integer([:positive])}.json"
      )

    output_path =
      Path.join(
        System.tmp_dir!(),
        "gates_explain_output_#{System.unique_integer([:positive])}.md"
      )

    File.write!(report_path, Jason.encode!(@fixture_report))

    on_exit(fn ->
      File.rm(report_path)
      File.rm(output_path)
    end)

    Explain.run(["--report", report_path, "--output", output_path])

    assert File.exists?(output_path)
    explanation = File.read!(output_path)

    assert explanation =~ "Compile Warnings"
    assert explanation =~ "unused variable"
    assert explanation =~ "Failed Gates**: 1"
    refute explanation =~ "Format"
  end

  test "run/1 reports an error and exits nonzero for a missing report file" do
    assert catch_exit(Explain.run(["--report", "/nonexistent/path/report.json"])) ==
             {:shutdown, 1}
  end
end
