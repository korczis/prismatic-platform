defmodule Prismatic.Dev.Validation.ExecutorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.{Executor, Node, Scope}

  # In-process command targets — hermetic, no subprocesses.
  def ok_probe(_repo_root), do: :ok
  def fail_probe(_repo_root), do: {:error, "boom"}

  defp scope do
    %Scope{
      mode: :staged,
      changed_files: [],
      owning_apps: [],
      affected_apps: [],
      all_apps: [],
      root_invalidated?: false,
      reasons: %{},
      why: []
    }
  end

  defp fun_node(id, target, attrs \\ []) do
    struct!(
      %Node{
        id: id,
        description: to_string(id),
        profile: :fast,
        command: {:fun, __MODULE__, target},
        class: :blocking
      },
      attrs
    )
  end

  defp execute(entries, opts \\ []) do
    Executor.execute(
      entries,
      :fast,
      scope(),
      Keyword.merge([repo_root: ".", io: fn _line -> :ok end], opts)
    )
  end

  describe "execute/4 — success and ordering" do
    test "all-passing plan exits 0 with per-node durations and identity" do
      entries = [
        {fun_node(:a, :ok_probe), :selected, "always"},
        {fun_node(:b, :ok_probe), :selected, "always"}
      ]

      result = execute(entries)
      assert result.exit_status == 0
      assert [%{id: :a, status: :passed}, %{id: :b, status: :passed}] = result.results
      assert Enum.all?(result.results, &is_binary(&1.impl_version))
      assert Enum.all?(result.results, &is_list(&1.fingerprint_inputs))
    end

    test "pre-skipped plan entries surface with their planner reason" do
      entries = [{fun_node(:a, :ok_probe), :skipped, "not applicable here"}]
      result = execute(entries)
      assert [%{id: :a, status: :skipped, reason: "not applicable here"}] = result.results
      assert result.exit_status == 0
    end
  end

  describe "execute/4 — failure semantics" do
    test "blocking failure fails the run and skips transitive dependents only" do
      entries = [
        {fun_node(:root_gate, :fail_probe), :selected, "always"},
        {fun_node(:dependent, :ok_probe, requires: [:root_gate]), :selected, "always"},
        {fun_node(:independent, :ok_probe), :selected, "always"}
      ]

      result = execute(entries)
      assert result.exit_status == 1
      by_id = Map.new(result.results, &{&1.id, &1})
      assert by_id[:root_gate].status == :failed
      assert by_id[:dependent].status == :skipped
      assert by_id[:dependent].reason =~ "dependency failed"
      assert by_id[:independent].status == :passed
    end

    test "advisory failure never changes exit status" do
      entries = [
        {fun_node(:advice, :fail_probe, class: :advisory), :selected, "always"},
        {fun_node(:after_advice, :ok_probe), :selected, "always"}
      ]

      result = execute(entries)
      assert result.exit_status == 0
      by_id = Map.new(result.results, &{&1.id, &1})
      assert by_id[:advice].status == :advisory_failed
      assert by_id[:after_advice].status == :passed
    end

    test "fail_fast halts the remainder of the plan" do
      entries = [
        {fun_node(:first, :fail_probe), :selected, "always"},
        {fun_node(:second, :ok_probe), :selected, "always"}
      ]

      result = execute(entries, fail_fast: true)
      assert result.exit_status == 1
      by_id = Map.new(result.results, &{&1.id, &1})
      assert by_id[:second].status == :skipped
      assert by_id[:second].reason =~ "halted"
    end
  end

  describe "execute/4 — subprocess commands" do
    test "shell command success and failure map to node status" do
      entries = [
        {%Node{
           id: :sh_ok,
           description: "true",
           profile: :fast,
           command: {:shell, ["true"]},
           class: :blocking
         }, :selected, "always"},
        {%Node{
           id: :sh_fail,
           description: "false",
           profile: :fast,
           command: {:shell, ["false"]},
           class: :blocking
         }, :selected, "always"}
      ]

      result = execute(entries)
      by_id = Map.new(result.results, &{&1.id, &1})
      assert by_id[:sh_ok].status == :passed
      assert by_id[:sh_ok].exit_code == 0
      assert by_id[:sh_fail].status == :failed
      assert by_id[:sh_fail].exit_code == 1
      assert result.exit_status == 1
    end
  end
end
