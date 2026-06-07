defmodule Mix.Tasks.NmndTest do
  @moduledoc """
  Regression coverage for the NMND enforcement Mix task.

  The task historically read OptionParser results with `Map.get/2,3`, which
  raised `BadMapError` on Elixir 1.19 the instant any flag was parsed (a
  keyword list is not a map). These tests exercise `run/1` through real flag
  parsing — without `--ci`, so `System.halt/1` is never reached — to lock the
  keyword-access fix in place.
  """
  use ExUnit.Case, async: false

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous_shell) end)
    :ok
  end

  # Drain every Mix.shell().info/1 line the task emitted into a flat list.
  defp run_nmnd(args) do
    Mix.Task.rerun("nmnd", args)
    collect_messages([])
  end

  defp collect_messages(acc) do
    receive do
      {:mix_shell, :info, [message]} -> collect_messages([message | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  describe "run/1 option parsing (BadMapError regression)" do
    @tag :tmp_dir
    test "parses flags and emits a decodable JSON report", %{tmp_dir: tmp_dir} do
      # Pre-fix this call raised BadMapError before any file was scanned,
      # because execute_scan/1 did Map.get(options, :report) on a keyword list.
      messages = run_nmnd(["--report", "json", "--scope", tmp_dir])

      json = Enum.find(messages, &String.contains?(&1, ~s("summary")))
      assert json, "expected a JSON report containing a summary section"

      assert {:ok, decoded} = Jason.decode(json)
      assert is_integer(decoded["summary"]["total"])
      assert is_integer(decoded["summary"]["blocking"])
      assert is_integer(decoded["summary"]["warning"])
      assert is_integer(decoded["summary"]["architecture"])
    end

    test "--help renders the moduledoc instead of crashing" do
      # Exercises the `if options[:help]` branch (was Map.get(options, :help)).
      messages = run_nmnd(["--help"])
      assert Enum.any?(messages, &String.contains?(&1, "NMND"))
    end
  end

  describe "task definition" do
    test "is a registered Mix task exposing run/1" do
      assert Mix.Tasks.Nmnd.__info__(:module) == Mix.Tasks.Nmnd
      assert function_exported?(Mix.Tasks.Nmnd, :run, 1)
    end
  end
end
