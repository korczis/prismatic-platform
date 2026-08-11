defmodule Prismatic.Singularity.Adapters.TestTest do
  @moduledoc """
  Pure tests for the Code/Test adapter (Phase 5 wedge, first module).

  No database and no real shell — the command runner is injected, so parsing and
  Finding normalization are verified deterministically.
  """

  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Incident
  alias Prismatic.Singularity.Adapters.Test, as: TestAdapter

  @pass_output "....\n\nFinished in 0.1 seconds (0.00s async, 0.1s sync)\n5 tests, 0 failures\n"
  @fail_output """
    1) test rejects invalid input (Prismatic.FooTest)
       test/prismatic/foo_test.exs:12
       Assertion with == failed
       code:  assert foo() == :ok
       left:  :error
       right: :ok

  Finished in 0.2 seconds
  5 tests, 1 failure
  """

  defp runner(output, exit_code), do: fn _path, _cwd -> {output, exit_code} end

  describe "parse_result/2" do
    test "passing output with exit 0 is :pass" do
      assert {:pass, summary} = TestAdapter.parse_result(@pass_output, 0)
      assert summary =~ "0 failures"
    end

    test "failing output is :fail even if exit code were 0" do
      assert {:fail, summary} = TestAdapter.parse_result(@fail_output, 0)
      assert summary =~ "1 failure"
    end

    test "non-zero exit is :fail" do
      assert {:fail, _} = TestAdapter.parse_result("boom", 1)
    end
  end

  describe "to_finding/3" do
    test "produces canonical test_failure Finding attrs" do
      attrs =
        TestAdapter.to_finding("test/prismatic/foo_test.exs", @fail_output, "5 tests, 1 failure")

      assert attrs.finding_kind == :test_failure
      assert attrs.source == :test_suite
      assert attrs.severity == :high
      assert String.length(attrs.fingerprint) == 64
      assert attrs.route == "test/prismatic/foo_test.exs"
      assert attrs.sample_message =~ "rejects invalid input"
    end

    test "fingerprint is deterministic for the same input" do
      a = TestAdapter.to_finding("test/x_test.exs", @fail_output, "s")
      b = TestAdapter.to_finding("test/x_test.exs", @fail_output, "s")
      assert a.fingerprint == b.fingerprint
    end

    test "different test paths yield different fingerprints" do
      a = TestAdapter.to_finding("test/a_test.exs", @fail_output, "s")
      b = TestAdapter.to_finding("test/b_test.exs", @fail_output, "s")
      refute a.fingerprint == b.fingerprint
    end

    test "output is accepted by the canonical Incident changeset (contract)" do
      attrs =
        TestAdapter.to_finding("test/prismatic/foo_test.exs", @fail_output, "5 tests, 1 failure")

      changeset = Incident.changeset(%Incident{}, attrs)

      assert changeset.valid?,
             "Finding attrs must satisfy Incident.changeset: #{inspect(changeset.errors)}"
    end
  end

  describe "observe/2 (injected runner)" do
    test "failing run returns {:fail, finding_attrs}" do
      assert {:fail, attrs} =
               TestAdapter.observe("test/prismatic/foo_test.exs", runner: runner(@fail_output, 1))

      assert attrs.finding_kind == :test_failure
      assert attrs.source == :test_suite
    end

    test "passing run returns {:pass, meta}" do
      assert {:pass, meta} =
               TestAdapter.observe("test/prismatic/foo_test.exs", runner: runner(@pass_output, 0))

      assert meta.test_path == "test/prismatic/foo_test.exs"
      assert meta.summary =~ "0 failures"
    end
  end

  # Regression for the AI-review P1: non-standard failure output (compile error,
  # crash, timeout) with no numbered `N) test` line must still yield DISTINCT
  # fingerprints for structurally different failures on the same path.
  describe "to_finding/3 with non-standard output (fingerprint distinctness)" do
    @compile_error_a """
    == Compilation error in file lib/prismatic/foo.ex ==
    ** (CompileError) lib/prismatic/foo.ex:10: undefined function bar/0
    """
    @compile_error_b """
    == Compilation error in file lib/prismatic/foo.ex ==
    ** (CompileError) lib/prismatic/foo.ex:22: undefined function baz/1
    """

    test "captures the error line (not a generic fallback) for compile errors" do
      attrs = TestAdapter.to_finding("test/prismatic/foo_test.exs", @compile_error_a, "unknown")
      assert attrs.sample_message =~ "CompileError"
      refute attrs.sample_message == "unknown"
    end

    test "two different compile errors on the same path get DIFFERENT fingerprints" do
      a = TestAdapter.to_finding("test/prismatic/foo_test.exs", @compile_error_a, "unknown")
      b = TestAdapter.to_finding("test/prismatic/foo_test.exs", @compile_error_b, "unknown")
      refute a.fingerprint == b.fingerprint
    end

    test "genuinely empty output falls back to summary and stays valid" do
      attrs = TestAdapter.to_finding("test/prismatic/foo_test.exs", "", "5 tests, 1 failure")
      assert attrs.sample_message == "5 tests, 1 failure"
      assert String.length(attrs.fingerprint) == 64
    end
  end

  describe "observe/2 path safety" do
    test "rejects a test_path that starts with '-' (flag-injection guard)" do
      assert_raise ArgumentError, fn ->
        TestAdapter.observe("--eval", runner: runner(@pass_output, 0))
      end
    end
  end

  # Exercises the REAL default_runner (no injected :runner): argument composition +
  # delegation to TestRunner + real System.cmd. Uses a per-test supervisor and cheap
  # exit-0/non-zero/missing-binary stand-ins instead of a real `mix test`.
  describe "observe/2 real default_runner path" do
    setup do
      %{sup: start_supervised!(Task.Supervisor)}
    end

    test "an exit-0 executable composes args and yields a pass outcome", %{sup: sup} do
      # `true` ignores the composed args and exits 0 with no output → a pass outcome.
      assert {:pass, meta} =
               TestAdapter.observe("test/foo_test.exs", executable: "true", supervisor: sup)

      assert meta.test_path == "test/foo_test.exs"
    end

    test "a non-zero executable yields a fail finding", %{sup: sup} do
      assert {:fail, attrs} =
               TestAdapter.observe("test/foo_test.exs", executable: "false", supervisor: sup)

      assert attrs.finding_kind == :test_failure
      assert attrs.source == :test_suite
    end

    test "a missing executable is isolated into a fail finding", %{sup: sup} do
      assert {:fail, attrs} =
               TestAdapter.observe("test/foo_test.exs",
                 executable: "no-such-binary-xyzzy-42",
                 supervisor: sup
               )

      assert attrs.finding_kind == :test_failure
    end
  end
end
