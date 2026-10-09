defmodule PrismaticOsintSocialMedia.NodeMacOverridesDisabledTest do
  # Flips the global :allow_test_overrides flag, so it must not share the VM
  # with async tests: ExUnit runs async: false modules after the async ones.
  use ExUnit.Case, async: false

  alias PrismaticOsintSocialMedia.NodeMac

  @app :prismatic_osint_social_media

  setup do
    original = Application.fetch_env(@app, :allow_test_overrides)
    Application.put_env(@app, :allow_test_overrides, false)

    on_exit(fn ->
      case original do
        {:ok, value} -> Application.put_env(@app, :allow_test_overrides, value)
        :error -> Application.delete_env(@app, :allow_test_overrides)
      end
    end)
  end

  # The gate has two halves. The compile-time half (`Application.compile_env`)
  # is true in the test build, so only the runtime half can be exercised here;
  # the compiled-out branch (source/2 a plain read, the seam raising) exists
  # only in builds where :allow_test_overrides is false at compile time, and is
  # not reachable from this suite.
  test "the seam is compiled in for tests, gated at run time" do
    assert NodeMac.overrides_compiled?()
  end

  test "with the runtime flag off, overrides are ignored and the seam refuses to run" do
    {:ok, node_mac} = NodeMac.sign(:test_domain, :term)

    # What with_overrides/2 would store: ignored, so the node's key still signs.
    Process.put({NodeMac, :override, :node_key}, :crypto.strong_rand_bytes(32))
    Process.put({NodeMac, :override, :instance_token}, nil)

    try do
      assert NodeMac.source(:instance_token, fn -> :default end) == :default
      assert {:ok, ^node_mac} = NodeMac.sign(:test_domain, :term)
      assert NodeMac.valid?(:test_domain, :term, node_mac)
    after
      Process.delete({NodeMac, :override, :node_key})
      Process.delete({NodeMac, :override, :instance_token})
    end

    assert_raise ArgumentError, ~r/overrides are disabled/, fn ->
      NodeMac.with_overrides([instance_token: nil], fn -> :ran end)
    end

    assert_raise ArgumentError, ~r/overrides are disabled/, fn ->
      NodeMac.init_token_at({__MODULE__, :scratch})
    end
  end

  # The compiled-out branch, exercised through the same macro NodeMac uses.
  defmodule SeamOff do
    @moduledoc false
    require PrismaticOsintSocialMedia.NodeMac.Seam
    PrismaticOsintSocialMedia.NodeMac.Seam.define(false, :prismatic_osint_social_media)
  end

  defmodule SeamOn do
    @moduledoc false
    require PrismaticOsintSocialMedia.NodeMac.Seam
    PrismaticOsintSocialMedia.NodeMac.Seam.define(true, :prismatic_osint_social_media)
  end

  describe "the compile-time half (Seam.define/2 with false)" do
    setup do
      # Runtime half ON, so only the compile-time half can refuse.
      Application.put_env(@app, :allow_test_overrides, true)
      :ok
    end

    test "source/2 never reads the process dictionary; the seam raises" do
      refute SeamOff.overrides_compiled?()
      Process.put({SeamOff, :override, :node_key}, :overridden)

      try do
        assert SeamOff.source(:node_key, fn -> :default end) == :default
      after
        Process.delete({SeamOff, :override, :node_key})
      end

      assert_raise ArgumentError, ~r/not compiled into this build/, fn ->
        SeamOff.with_overrides([node_key: :x], fn -> :ran end)
      end

      assert_raise ArgumentError, ~r/not compiled into this build/, fn ->
        SeamOff.ensure_overrides_allowed!()
      end
    end

    test "the same macro with true honours an override (control)" do
      assert SeamOn.overrides_compiled?()

      assert SeamOn.with_overrides([node_key: :overridden], fn ->
               SeamOn.source(:node_key, fn -> :default end)
             end) == :overridden
    end
  end
end
