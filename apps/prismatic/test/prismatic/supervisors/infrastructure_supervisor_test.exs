defmodule Prismatic.Supervisors.InfrastructureSupervisorTest do
  @moduledoc """
  Behavioural tests for the infrastructure supervisor's HTTP connection pools.

  This supervisor owns the Finch pools the platform dials. It previously started
  only `Req.Finch`, while a large set of modules — the canonical OpenAI and
  OpenRouter clients, `Prismatic.Health`, the OSINT orchestrator, the autocrawler
  fetch worker, GitLab writeback — call `Finch.request(_, Prismatic.Finch)` by
  name. Every one of those raised `ArgumentError: unknown registry:
  Prismatic.Finch` at runtime while the whole test suite stayed green, because
  tests started their own Finch instance.

  These tests assert the supervised reality rather than the source text. They
  only read global process state, so they are safe to run async.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Supervisors.InfrastructureSupervisor

  @supervisor InfrastructureSupervisor

  describe "boot precondition" do
    test "the test env boots full mode, so InfrastructureSupervisor owns the pools" do
      # The ownership assertions below are only meaningful in full mode. Pin the
      # precondition instead of letting a mode change surface as a confusing
      # ownership failure.
      top_level_ids = child_ids(Prismatic.Supervisor)

      assert @supervisor in top_level_ids,
             "expected full mode: #{inspect(@supervisor)} is not a child of " <>
               "Prismatic.Supervisor (children: #{inspect(top_level_ids)})"
    end

    test "Prismatic.Finch has exactly one owner across the boot tree" do
      owners =
        for sup <- [Prismatic.Supervisor, @supervisor],
            id <- child_ids(sup),
            id == Prismatic.Finch,
            do: sup

      assert owners == [@supervisor],
             "Prismatic.Finch must be supervised exactly once, by #{inspect(@supervisor)}; " <>
               "owners found: #{inspect(owners)}"
    end
  end

  describe "HTTP connection pools" do
    test "Prismatic.Finch is running under this supervisor" do
      pid = Process.whereis(Prismatic.Finch)

      assert is_pid(pid),
             """
             Prismatic.Finch is not started.

             Every `Finch.request(_, Prismatic.Finch)` call site — including the
             canonical OpenAI client — will raise `unknown registry`. Check that
             http_pool_specs/1 is still part of this supervisor's children.
             """

      # Ownership, not mere presence: a stray lazy `Finch.start_link` elsewhere
      # would also register the name. Finch uses its `:name` as the child id and
      # registers that name on its internal Registry, a child of the Finch
      # supervisor. So this supervisor must own a Finch child under that id, and
      # the registered pid must be one of that Finch instance's children.
      finch_sup = supervised_finch_pid()

      assert is_pid(finch_sup),
             """
             Prismatic.Finch is running, but not as a child of #{inspect(@supervisor)}.

             Children: #{inspect(child_ids(@supervisor))}
             """

      assert pid in child_pids(finch_sup),
             """
             Prismatic.Finch is registered by a Finch instance other than the one
             #{inspect(@supervisor)} supervises.
             """
    end

    test "the pool options are accepted by the installed Finch version" do
      # The pool spec used `protocol:` (singular), which Finch rejects with a
      # NimbleOptions.ValidationError. Starting a throwaway Finch with the exact
      # options proves they validate, independently of which pool already runs.
      name = :"#{__MODULE__}.OptionsProbe"

      assert {:ok, pid} =
               start_supervised({Finch, name: name, pools: InfrastructureSupervisor.http_pools()})

      assert Process.alive?(pid)
    end
  end

  describe "http_pool_specs/1" do
    test "emits one spec per named pool when neither is running" do
      specs = InfrastructureSupervisor.http_pool_specs(fn _name -> nil end)

      assert [Req.Finch, Prismatic.Finch] ==
               Enum.map(specs, fn {Finch, opts} -> Keyword.fetch!(opts, :name) end)

      for {Finch, opts} <- specs do
        assert Keyword.fetch!(opts, :pools) == InfrastructureSupervisor.http_pools()
      end
    end

    test "skips a pool that an umbrella sibling already runs" do
      already_running = fn
        Req.Finch -> self()
        _other -> nil
      end

      assert [{Finch, opts}] = InfrastructureSupervisor.http_pool_specs(already_running)
      assert Keyword.fetch!(opts, :name) == Prismatic.Finch
    end
  end

  defp supervised_finch_pid do
    @supervisor
    |> Supervisor.which_children()
    |> Enum.find_value(fn
      {Prismatic.Finch, pid, _type, _modules} when is_pid(pid) -> pid
      _other -> nil
    end)
  end

  defp child_pids(sup) do
    sup
    |> Supervisor.which_children()
    |> Enum.map(fn {_id, child, _type, _modules} -> child end)
  end

  defp child_ids(sup) do
    sup
    |> Supervisor.which_children()
    |> Enum.map(fn {id, _pid, _type, _modules} -> id end)
  end
end
