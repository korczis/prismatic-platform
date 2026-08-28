defmodule Prismatic.Enforcement.HotReloadCoordinatorTest do
  @moduledoc """
  Regression coverage for ADR-0111 decision 3: compiling a caller-supplied source string
  and loading it into the running VM is a privileged capability and is denied by default.

  Before ADR-0111, `apply_healing_fix/2` passed its argument straight to
  `Code.compile_string/1` and `:code.load_binary/3` with no authorization check of any kind,
  on a GenServer supervised unconditionally by `Prismatic.Enforcement.Supervisor`.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Enforcement.HotReloadCoordinator

  # Distinct module per test: ExUnit randomises test order, so a shared name would let the
  # opt-in test below load the very module the refusal test asserts is absent.
  defp module_source(name) do
    """
    defmodule Prismatic.Enforcement.HotReloadCoordinatorTest.#{name} do
      def marker, do: :loaded_at_runtime
    end
    """
  end

  setup do
    # The coordinator is supervised in a full boot; start it standalone when it is not.
    case Process.whereis(HotReloadCoordinator) do
      nil -> start_supervised!(HotReloadCoordinator)
      _pid -> :ok
    end

    :ok
  end

  describe "apply_healing_fix/2 with runtime code injection disabled (the default)" do
    test "refuses the request" do
      assert {:error, :runtime_code_injection_disabled} =
               HotReloadCoordinator.apply_healing_fix(:test_fix, module_source("RefusedPlain"))
    end

    test "does not load the supplied module into the VM" do
      refute Code.ensure_loaded?(Prismatic.Enforcement.HotReloadCoordinatorTest.RefusedLoad),
             "module was loaded before the test ran; cannot prove the refusal"

      HotReloadCoordinator.apply_healing_fix(:test_fix, module_source("RefusedLoad"))

      refute Code.ensure_loaded?(Prismatic.Enforcement.HotReloadCoordinatorTest.RefusedLoad),
             "refused fix still reached Code.compile_string/:code.load_binary — the gate leaks"
    end

    test "refuses source that would not compile, without evaluating it" do
      assert {:error, :runtime_code_injection_disabled} =
               HotReloadCoordinator.apply_healing_fix(:broken_fix, "defmodule Nope do")
    end
  end

  describe "the gate is a real switch, not a constant" do
    setup do
      previous = Application.get_env(:prismatic, HotReloadCoordinator)

      on_exit(fn ->
        # put_env(_, nil) leaves the key present-but-nil, which is not the same as absent.
        case previous do
          nil -> Application.delete_env(:prismatic, HotReloadCoordinator)
          value -> Application.put_env(:prismatic, HotReloadCoordinator, value)
        end
      end)

      :ok
    end

    test "an explicit operator opt-in reaches the compile path" do
      Application.put_env(:prismatic, HotReloadCoordinator, allow_runtime_code_injection: true)

      # The point is only that the request is no longer refused by the gate: it now reaches
      # the compile/load machinery, whose own success or failure is not what this asserts.
      # A gate that refused in both states would be indistinguishable from a hardcoded `false`.
      refute match?(
               {:error, :runtime_code_injection_disabled},
               HotReloadCoordinator.apply_healing_fix(:opt_in_fix, module_source("OptIn"))
             )
    end
  end
end
