defmodule Prismatic.Autoevolve.QualityGatesTest do
  @moduledoc """
  Regression tests for #2088.

  Before the fix `execute_gate_command/3` passed `timeout:` to `System.cmd/3`, which raises
  `ArgumentError` before any port opens, so every gate returned `:error` without running.
  `:error` and `:timeout` then counted as failures, and a run where nothing executed read as a
  heavily failing tree with a fabricated score of 59.75.

  Every gate command here is replaced through `:gate_overrides` with a short `sh` command or a
  missing executable. Nothing in this file may spawn `mix`: the `mix test` gate would run this
  suite from inside itself.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Autoevolve.GateCommand
  alias Prismatic.Autoevolve.QualityGates

  @moduletag timeout: 60_000

  @missing ["prismatic-no-such-gate-binary-2088"]
  @all_gates [:compilation, :credo, :tests, :coverage_enforcement, :format, :dialyzer]

  # Why: when this suite itself runs as the `mix test` gate of an operator-started gate run,
  # it inherits PRISMATIC_QUALITY_GATE_CHILD=1 and every run_quality_gates/1 call would be
  # refused. The tests decide the variable themselves.
  setup do
    previous = System.get_env(GateCommand.nested_env())
    System.delete_env(GateCommand.nested_env())

    on_exit(fn ->
      if previous, do: System.put_env(GateCommand.nested_env(), previous)
    end)

    :ok
  end

  describe "run_single_gate/2 executes the command" do
    test "a command that exits 0 passes" do
      result = QualityGates.run_single_gate(:format, override(:format, ["sh", "-c", "exit 0"]))

      assert result.status == :pass
    end

    test "a command that exits non-zero fails with its exit code" do
      result = QualityGates.run_single_gate(:format, override(:format, ["sh", "-c", "exit 4"]))

      assert result.status == :fail
      assert result.metadata.exit_code == 4
    end

    test "config.timeout_ms caps the gate timeout and the process tree is killed" do
      marker = "29.#{System.unique_integer([:positive])}7"

      config =
        :format
        |> override(["sh", "-c", "sleep #{marker}; :"])
        |> Map.put(:timeout_ms, 300)

      started = System.monotonic_time(:millisecond)
      result = QualityGates.run_single_gate(:format, config)

      # The :format gate's own timeout is 30 s; only the config cap ends it this early.
      assert result.status == :timeout
      assert System.monotonic_time(:millisecond) - started < 10_000
      assert result.metadata.timeout_ms == 300

      {ps, 0} = System.cmd("ps", ["-A", "-o", "args="])
      refute ps =~ ~r/^sleep #{Regex.escape(marker)}$/m
    end

    test "the test env never spawns a built-in gate command" do
      assert Application.get_env(:prismatic, QualityGates)[:real_commands] == false

      result = QualityGates.run_single_gate(:format)

      assert result.status == :error
      assert result.metadata.reason == :real_gate_commands_disabled
    end

    test "a missing executable is an :error, not a :fail" do
      result = QualityGates.run_single_gate(:format, override(:format, @missing))

      assert result.status == :error
    end
  end

  describe "run_quality_gates/1 verdicts" do
    test "a run in which no gate executed has no verdict and no score" do
      assert {:ok, result} = QualityGates.run_quality_gates(all_overridden(@missing))

      assert result.overall_status == :error
      assert result.quality_score == nil
      assert Enum.sort(result.inconclusive_gates) == Enum.sort(Enum.map(result.gates, & &1.name))
    end

    test "a failing gate makes the run :fail even when other gates were inconclusive" do
      config =
        @missing
        |> all_overridden()
        |> put_in([:gate_overrides, :format], %{command: ["sh", "-c", "exit 1"]})

      assert {:ok, result} = QualityGates.run_quality_gates(config)

      assert result.overall_status == :fail
      assert :format not in result.inconclusive_gates
      assert is_float(result.quality_score)
    end

    test "refuses to run inside a gate child process" do
      System.put_env(GateCommand.nested_env(), "1")
      on_exit(fn -> System.delete_env(GateCommand.nested_env()) end)

      # Overrides point at a missing binary so a broken guard still spawns nothing.
      assert {:error, :nested_gate_run} = QualityGates.run_quality_gates(all_overridden(@missing))
    end
  end

  describe "overall_status/1" do
    test "inconclusive gates are :error, never :fail" do
      assert QualityGates.overall_status([gate(:compilation, :error), gate(:tests, :timeout)]) ==
               :error
    end

    test ":fail wins over :error" do
      assert QualityGates.overall_status([gate(:tests, :error), gate(:credo, :fail)]) == :fail
    end

    test "all passing gates are :pass" do
      assert QualityGates.overall_status([gate(:tests, :pass), gate(:format, :pass)]) == :pass
    end
  end

  describe "calculate_quality_score/1" do
    test "an inconclusive gate carries no penalty" do
      assert QualityGates.calculate_quality_score([gate(:tests, :timeout)]) == 100.0
      assert QualityGates.calculate_quality_score([gate(:tests, :fail)]) < 100.0
    end

    # Regression: an unparsed coverage total used to read as 0 %, a 30-point penalty for a
    # passing suite whose output simply carried no total.
    test "a passing test gate without a coverage total carries no coverage penalty" do
      result = QualityGates.run_single_gate(:tests, override(:tests, ["sh", "-c", "exit 0"]))

      assert result.status == :pass
      assert QualityGates.calculate_quality_score([result]) == 100.0
    end
  end

  # Regression: once the gates really executed, two built-in commands failed on every tree:
  # `mix coverage.enforce` is compiled into no application, and `mix test --formatter json`
  # names no formatter module. Both read as code failures.
  describe "built-in gate commands" do
    test "the default run leaves out coverage enforcement, whose task no app compiles" do
      assert Mix.Task.get("coverage.enforce") == nil
      assert QualityGates.gates_to_run() == [:compilation, :credo, :tests, :format]

      assert :coverage_enforcement in QualityGates.gates_to_run(%{
               include_coverage_enforcement: true
             })
    end

    test "a requested coverage-enforcement gate is :error, never a :fail" do
      result = QualityGates.run_single_gate(:coverage_enforcement)

      assert result.status == :error
      assert result.metadata.reason == {:gate_unavailable, :coverage_enforcement}
    end

    test "every --formatter a built-in command passes names a loadable module" do
      formatters =
        for gate <- @all_gates,
            args <- [QualityGates.gate_command(gate)],
            {"--formatter", value} <- Enum.zip(args, tl(args) ++ [nil]),
            do: value

      for value <- formatters do
        assert Code.ensure_loaded?(Module.concat([value])),
               "mix test cannot load formatter #{inspect(value)}"
      end
    end

    test "the mix task of every default gate resolves" do
      for gate <- QualityGates.gates_to_run(),
          ["mix", task | _args] <- [QualityGates.gate_command(gate)] do
        assert Mix.Task.get(task), "gate #{gate} runs `mix #{task}`, which does not resolve"
      end
    end
  end

  defp override(gate_name, command) do
    %{gate_overrides: %{gate_name => %{command: command}}}
  end

  defp all_overridden(command) do
    %{gate_overrides: Map.new(@all_gates, &{&1, %{command: command}})}
  end

  defp gate(name, status), do: %{name: name, status: status, metadata: %{}}
end
