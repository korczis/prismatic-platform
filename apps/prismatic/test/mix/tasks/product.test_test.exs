defmodule Mix.Tasks.Product.TestTest do
  @moduledoc """
  Behavioural tests for `mix product.test`.

  Everything the task does lives inside `run/1` behind private helpers, and
  `run/1` mutates the *VM-global* process environment (`PRISMATIC_PRODUCT`,
  `STANDALONE`) while it probes each product mode. The contract that matters to
  every other caller in the VM is therefore the `try/after` block: whatever the
  body does — succeed, raise, or exit — the two variables must be back exactly
  as they were when `run/1` was entered, including being *absent* when they were
  absent before.

  The task body is exercised in a monitored child process so that an abnormal
  termination inside it is observed rather than propagated; the child inherits
  the capture group leader, so its output is still captured. This keeps the
  assertions about the environment valid for both the current behaviour and any
  future behaviour of the body.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Product.Test, as: ProductTask

  @moduletag :unit
  @moduletag capture_log: true

  setup do
    saved_product = System.get_env("PRISMATIC_PRODUCT")
    saved_standalone = System.get_env("STANDALONE")

    on_exit(fn ->
      put_or_delete("PRISMATIC_PRODUCT", saved_product)
      put_or_delete("STANDALONE", saved_standalone)
    end)

    :ok
  end

  describe "run/1 environment restoration" do
    test "puts PRISMATIC_PRODUCT back to its pre-run value" do
      System.put_env("PRISMATIC_PRODUCT", "prismatic_web")

      run_task(["--product", "perimeter"])

      assert System.get_env("PRISMATIC_PRODUCT") == "prismatic_web"
    end

    test "leaves PRISMATIC_PRODUCT unset when it was unset before the run" do
      System.delete_env("PRISMATIC_PRODUCT")

      run_task(["--all"])

      assert System.get_env("PRISMATIC_PRODUCT") == nil
    end

    test "puts STANDALONE back to its pre-run value" do
      System.put_env("STANDALONE", "true")

      run_task([])

      assert System.get_env("STANDALONE") == "true"
    end

    test "leaves STANDALONE unset when it was unset before the run" do
      System.delete_env("STANDALONE")

      run_task(["--validate", "--verbose"])

      assert System.get_env("STANDALONE") == nil
    end

    test "restores both variables independently in the same run" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      System.delete_env("STANDALONE")

      run_task(["--all", "--validate"])

      assert System.get_env("PRISMATIC_PRODUCT") == "perimeter"
      assert System.get_env("STANDALONE") == nil
    end

    test "an unparsable product name still leaves the environment untouched" do
      System.put_env("PRISMATIC_PRODUCT", "prismatic_web")

      run_task(["--product", "definitely-not-a-product"])

      assert System.get_env("PRISMATIC_PRODUCT") == "prismatic_web"
    end
  end

  describe "run/1 output" do
    test "announces itself on stdout for every accepted argument form" do
      for args <- [
            [],
            ["--all"],
            ["--verbose"],
            ["--validate"],
            ["--product", "perimeter"],
            ["--all", "--validate", "--verbose"]
          ] do
        output = run_task(args)

        assert output =~ "PRISMATIC PRODUCT Framework Test",
               "banner missing for args #{inspect(args)}"

        assert output =~ "=================================",
               "separator missing for args #{inspect(args)}"
      end
    end
  end

  # Runs the task body in a monitored child so an abnormal termination inside it
  # is observed instead of failing the test process. The child inherits this
  # process's group leader, which `capture_io/1` has swapped for the capture
  # device, so anything the task prints is still returned here.
  defp run_task(args) do
    capture_io(fn ->
      {pid, ref} = spawn_monitor(fn -> ProductTask.run(args) end)

      receive do
        {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
      after
        60_000 -> flunk("mix product.test did not terminate within 60s for #{inspect(args)}")
      end
    end)
  end

  defp put_or_delete(key, nil), do: System.delete_env(key)
  defp put_or_delete(key, value), do: System.put_env(key, value)
end
