defmodule Prismatic.Mycelium.CommanderPropagateGuardTest do
  @moduledoc """
  Covers the two-phase guard in `handle_call({:propagate, ...})`.

  🇨🇿 **Proč**: guard byl rozdělený na fázi rozkladu argumentů (úzce typovanou na
  `FunctionClauseError`, protože tam to zdůvodnění platí) a fázi propagace
  (catch-all, protože `Propagator.propagate_patterns/3` ani cizí GenServer nejdou
  z tohohle místa vyjmenovat). Obě větve musí vrátit `{:error, e}` a **nesmí**
  shodit proces — `Commander` je globálně registrovaný singleton, takže jeho pád
  vezme s sebou všechny probíhající i následující mycelium operace.

  Commander registers under a global name and no supervisor owns it here, so this
  module runs serially.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  defmodule ExitingMetaRegistryStub do
    @moduledoc """
    Meta-registry API stand-in that exits instead of returning entities.

    RealSources reaches its API module through `apply/3` with no containment, so
    this reproduces what a dead or timing-out registry does to the propagation
    path - an exit, not a raise.
    """

    def get_all_entities(_opts), do: exit(:simulated_registry_death)

    def get_statistics, do: exit(:simulated_registry_death)
  end

  setup do
    case Process.whereis(Commander) do
      nil ->
        {:ok, pid} = Commander.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end
  end

  describe "argument-resolution phase" do
    test "an unsupported scope returns an error instead of crashing" do
      pid = Process.whereis(Commander)

      # resolve_propagation_domains/2 has clauses for :platform, is_atom and
      # is_list only, so an integer scope raises FunctionClauseError inside the
      # resolve phase.
      assert {:error, %FunctionClauseError{}} = Commander.propagate(123)

      assert Process.alive?(pid),
             "the commander died on a bad scope; a singleton must survive one bad request"
    end

    test "a malformed opts list is tolerated rather than fatal" do
      pid = Process.whereis(Commander)

      # Keyword.get/3 does not raise on a list of bare atoms - it simply fails to
      # find the key and falls back to the default. Asserted so the tolerance is
      # deliberate and recorded, not an accident someone later "fixes" into a
      # raise on a singleton process.
      assert {:ok, _} = Commander.propagate(:osint, [:not_a_keyword_pair])

      assert Process.alive?(pid)
    end

    test "non-list opts return an error instead of crashing" do
      pid = Process.whereis(Commander)

      # Keyword.get/3 is guarded on is_list/1, so these raise rather than
      # falling back to the default. The read used to sit above both try blocks,
      # which meant a caller passing a map where a keyword list was expected
      # took the whole singleton down. Every non-list shape is checked because
      # the guard is on the list-ness, not on any one type.
      for opts <- [%{dry_run: true}, "dry_run", :dry_run, 42] do
        assert {:error, %FunctionClauseError{}} = Commander.propagate(:platform, opts),
               "propagate/2 accepted #{inspect(opts)} as opts without reporting an error"

        assert Process.alive?(pid),
               "the commander died on #{inspect(opts)} as opts; every in-flight " <>
                 "mycelium operation would have gone with it"
      end
    end

    test "the commander still serves requests after a rejected one" do
      assert {:error, _} = Commander.propagate({:bad, :scope})

      # The whole point of returning {:error, e} rather than letting it crash.
      assert {:ok, _} = Commander.propagate(:platform, dry_run: true)
    end
  end

  describe "execution phase" do
    test "a valid scope propagates and reports a measured result" do
      assert {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert Map.has_key?(result, :patterns_discovered)
      assert Map.has_key?(result, :pattern_flows)
      assert Map.has_key?(result, :data_source)
      assert result.data_source in [:network, :unavailable]
    end

    test "an exit from the propagation path is contained, not fatal" do
      pid = Process.whereis(Commander)

      # RealSources reaches the meta-registry through two app-config seams and
      # calls the API module with a plain apply/3, so an exit raised there
      # travels the real propagation path: real_domain_patterns/1 ->
      # execute_propagation/4 -> the handler. That exercises `catch :exit`
      # through the public API rather than against a stand-in.
      #
      # Exits are what actually happens here in production - propagation reaches
      # a separate GenServer, and a call timeout or a dead propagator surfaces as
      # an exit, which `rescue` does not catch on its own.
      previous_api = Application.get_env(:prismatic, :mycelium_meta_registry_api)
      previous_registry = Application.get_env(:prismatic, :mycelium_meta_registry)

      # whereis/1 gates the call, so the registry name must resolve to a live
      # process before the API module is ever reached.
      Application.put_env(:prismatic, :mycelium_meta_registry, Commander)
      Application.put_env(:prismatic, :mycelium_meta_registry_api, ExitingMetaRegistryStub)

      on_exit(fn ->
        restore = fn
          key, nil -> Application.delete_env(:prismatic, key)
          key, value -> Application.put_env(:prismatic, key, value)
        end

        restore.(:mycelium_meta_registry_api, previous_api)
        restore.(:mycelium_meta_registry, previous_registry)
      end)

      assert {:error, {:exit, :simulated_registry_death}} = Commander.propagate(:platform)

      assert Process.alive?(pid),
             "an exit in the propagation path killed the commander; rescue alone " <>
               "does not catch exits, which is why the handler pairs it with catch"
    end

    test "repeated propagation does not accumulate failures" do
      pid = Process.whereis(Commander)

      for _ <- 1..3 do
        assert {:ok, _} = Commander.propagate(:osint, dry_run: true)
      end

      assert Process.alive?(pid)
    end
  end
end
