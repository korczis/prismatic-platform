defmodule PrismaticKernel.ProductGateTest do
  @moduledoc """
  Behavioural contract for `PrismaticKernel.ProductGate`.

  Pins the three things that are easy to get wrong about this module:

  1. `standalone_mode?/0` is an exact, case-sensitive, untrimmed string
     comparison against `"true"`. `"TRUE"`, `"1"`, `"yes"` and `"  true  "`
     do NOT enable standalone mode.
  2. Standalone mode now starts *everything*: the disabled list it used to
     carry named two applications that have since been retired, so the branch
     returns `true` unconditionally and outranks `PRISMATIC_PRODUCT`.
  3. `current_product/0` resolves `PRISMATIC_PRODUCT` through
     `String.to_existing_atom/1` and rescues `ArgumentError`, so a garbage
     value degrades to full mode instead of crashing the boot sequence.
  """

  # `System.put_env/2` mutates OS-process-global state that every process on
  # the node shares, so this case may not run concurrently with anything.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticKernel.ProductGate

  @moduletag :unit

  @env_vars ["STANDALONE", "PRISMATIC_PRODUCT", "PRISMATIC_MODE"]

  # Written as an atom literal on purpose: that puts it in this module's
  # literal pool, so `String.to_existing_atom/1` resolves it at runtime even
  # though `@product_apps` knows nothing about it.
  @unknown_product :product_gate_test_unknown_product

  # Deliberately never written as an atom anywhere in the repository, so
  # `String.to_existing_atom/1` raises `ArgumentError` for it.
  @garbage_product "product_gate_test_atom_that_was_never_created"

  # A representative slice of the umbrella: two apps a product mode disables,
  # one core app, one optional app, one app no product configuration mentions,
  # plus the two applications standalone mode used to switch off.
  @sample_apps [
    :prismatic_web,
    :prismatic_perimeter,
    :prismatic_perimeter_web,
    :prismatic_kernel,
    :prismatic_auth,
    :prismatic_osint_sources,
    :sparkline,
    :ai_drift
  ]

  setup do
    saved = Map.new(@env_vars, fn name -> {name, System.get_env(name)} end)
    Enum.each(@env_vars, &System.delete_env/1)

    on_exit(fn ->
      Enum.each(saved, fn
        {name, nil} -> System.delete_env(name)
        {name, value} -> System.put_env(name, value)
      end)
    end)

    :ok
  end

  describe "standalone_mode?/0" do
    test "is false when STANDALONE is unset" do
      refute ProductGate.standalone_mode?()
    end

    test "is true for the exact string \"true\"" do
      System.put_env("STANDALONE", "true")

      assert ProductGate.standalone_mode?()
    end

    test "is false for every near-miss spelling of true" do
      near_misses = [
        "TRUE",
        "True",
        "tRuE",
        "1",
        "yes",
        "YES",
        "y",
        "on",
        "enabled",
        "false",
        "",
        " true",
        "true ",
        "  true  ",
        "\ttrue\n",
        "\"true\""
      ]

      for value <- near_misses do
        System.put_env("STANDALONE", value)

        refute ProductGate.standalone_mode?(),
               "STANDALONE=#{inspect(value)} must NOT enable standalone mode"
      end
    end

    test "PRISMATIC_MODE does not enable standalone mode" do
      # The moduledoc advertises PRISMATIC_MODE as a legacy mode setting; no
      # code path reads it. Setting it changes nothing.
      System.put_env("PRISMATIC_MODE", "standalone")

      refute ProductGate.standalone_mode?()
      assert ProductGate.current_product() == nil
    end
  end

  describe "should_start?/1 in standalone mode" do
    test "starts every application, including the two standalone used to disable" do
      System.put_env("STANDALONE", "true")

      for app <- @sample_apps do
        assert ProductGate.should_start?(app),
               "standalone mode must start #{inspect(app)}"
      end
    end

    test "outranks a product configuration that disables the app" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      System.put_env("STANDALONE", "true")

      # :prismatic_web sits in the perimeter product's disabled list; the
      # standalone branch is checked first and short-circuits it.
      assert ProductGate.should_start?(:prismatic_web)
      assert ProductGate.should_start?(:prismatic_perimeter)
    end

    test "a case-wrong STANDALONE falls through to the product configuration" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      System.put_env("STANDALONE", "TRUE")

      refute ProductGate.should_start?(:prismatic_web)
    end
  end

  describe "should_start?/1 in full mode" do
    test "starts every application when no product is configured" do
      for app <- @sample_apps do
        assert ProductGate.should_start?(app)
      end
    end

    test "starts every application when PRISMATIC_PRODUCT is empty" do
      System.put_env("PRISMATIC_PRODUCT", "")

      for app <- @sample_apps do
        assert ProductGate.should_start?(app)
      end
    end
  end

  describe "should_start?/1 under PRISMATIC_PRODUCT=perimeter" do
    setup do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      :ok
    end

    test "disables :prismatic_web and nothing else" do
      refute ProductGate.should_start?(:prismatic_web)

      for app <- @sample_apps -- [:prismatic_web] do
        assert ProductGate.should_start?(app),
               "perimeter mode must start #{inspect(app)}"
      end
    end

    test "starts core, required and optional apps" do
      assert ProductGate.should_start?(:prismatic_kernel)
      assert ProductGate.should_start?(:prismatic_core)
      assert ProductGate.should_start?(:prismatic_storage_core)
      assert ProductGate.should_start?(:prismatic_perimeter)
      assert ProductGate.should_start?(:prismatic_perimeter_web)
      assert ProductGate.should_start?(:prismatic_auth)
      assert ProductGate.should_start?(:prismatic_telemetry)
      assert ProductGate.should_start?(:prismatic_mcp)
    end

    test "an application no product configuration mentions still starts" do
      # The final `true -> true` clause: the lists are an allow/deny overlay on
      # a default-open gate, not an allowlist.
      assert ProductGate.should_start?(:product_gate_test_unlisted_app)
    end
  end

  describe "should_start?/1 under PRISMATIC_PRODUCT=prismatic_web" do
    setup do
      System.put_env("PRISMATIC_PRODUCT", "prismatic_web")
      :ok
    end

    test "disables :prismatic_perimeter but not :prismatic_perimeter_web" do
      refute ProductGate.should_start?(:prismatic_perimeter)

      # Only the exact atom :prismatic_perimeter is listed as disabled; the
      # web sibling is not, and the default-open gate lets it through.
      assert ProductGate.should_start?(:prismatic_perimeter_web)
    end

    test "starts the web app and the shared core" do
      assert ProductGate.should_start?(:prismatic_web)
      assert ProductGate.should_start?(:prismatic_kernel)
      assert ProductGate.should_start?(:prismatic_core)
      assert ProductGate.should_start?(:prismatic_storage_core)
    end
  end

  describe "should_start?/1 with an unrecognised product" do
    test "an existing atom with no configuration starts everything" do
      System.put_env("PRISMATIC_PRODUCT", Atom.to_string(@unknown_product))

      assert ProductGate.current_product() == @unknown_product

      for app <- @sample_apps do
        assert ProductGate.should_start?(app)
      end
    end

    test "a garbage value degrades to full mode instead of raising" do
      System.put_env("PRISMATIC_PRODUCT", @garbage_product)

      for app <- @sample_apps do
        assert ProductGate.should_start?(app)
      end
    end

    test "raises FunctionClauseError when the app is not an atom" do
      assert_raise FunctionClauseError, fn ->
        ProductGate.should_start?("prismatic_web")
      end
    end
  end

  describe "current_product/0" do
    test "is nil when PRISMATIC_PRODUCT is unset" do
      assert ProductGate.current_product() == nil
    end

    test "is nil when PRISMATIC_PRODUCT is empty" do
      System.put_env("PRISMATIC_PRODUCT", "")

      assert ProductGate.current_product() == nil
    end

    test "resolves the two configured products" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductGate.current_product() == :perimeter

      System.put_env("PRISMATIC_PRODUCT", "prismatic_web")
      assert ProductGate.current_product() == :prismatic_web
    end

    test "is nil for a value that is not an existing atom" do
      # String.to_existing_atom/1 raises ArgumentError, which the function-level
      # rescue turns into full mode. This also means a typo'd product silently
      # boots the whole umbrella rather than failing loudly.
      System.put_env("PRISMATIC_PRODUCT", @garbage_product)

      assert ProductGate.current_product() == nil
    end

    test "does not trim surrounding whitespace" do
      System.put_env("PRISMATIC_PRODUCT", " perimeter")

      refute ProductGate.current_product() == :perimeter
    end

    test "returns an existing atom even when no product configuration exists" do
      System.put_env("PRISMATIC_PRODUCT", Atom.to_string(@unknown_product))

      assert ProductGate.current_product() == @unknown_product
    end

    test "PRISMATIC_PRODUCT=false is falsy, so the gate stays fully open" do
      # DEFECT (pinned as behaviour, not endorsed): "false" resolves through
      # String.to_existing_atom/1 to the atom `false`, which is outside the
      # declared product() type. Because should_start?/1 tests the result for
      # truthiness, a falsy product degrades to full mode rather than being
      # treated as an unknown product; the observable behaviour is identical.
      System.put_env("PRISMATIC_PRODUCT", "false")

      refute ProductGate.current_product()

      for app <- @sample_apps do
        assert ProductGate.should_start?(app)
      end
    end
  end

  describe "mode_description/0" do
    test "describes full mode when no product is configured" do
      assert ProductGate.mode_description() == "full (all applications)"
    end

    test "describes the two configured products" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductGate.mode_description() == "Prismatic Perimeter (EASM)"

      System.put_env("PRISMATIC_PRODUCT", "prismatic_web")
      assert ProductGate.mode_description() == "Prismatic Web (UI Only)"
    end

    test "falls back to the raw atom for an unrecognised product" do
      System.put_env("PRISMATIC_PRODUCT", Atom.to_string(@unknown_product))

      assert ProductGate.mode_description() == Atom.to_string(@unknown_product)
    end

    test "describes full mode for a garbage product" do
      System.put_env("PRISMATIC_PRODUCT", @garbage_product)

      assert ProductGate.mode_description() == "full (all applications)"
    end
  end

  describe "get_product_port/0" do
    test "perimeter listens on 4005" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")

      assert ProductGate.get_product_port() == 4005
    end

    test "every other mode listens on 4000" do
      cases = [
        {nil, "full mode"},
        {"", "empty product"},
        {"prismatic_web", "web product"},
        {Atom.to_string(@unknown_product), "unknown product"},
        {@garbage_product, "garbage product"}
      ]

      for {value, label} <- cases do
        if value, do: System.put_env("PRISMATIC_PRODUCT", value)

        assert ProductGate.get_product_port() == 4000, "#{label} must use port 4000"
      end
    end
  end

  describe "log_startup_configuration/0" do
    test "returns :ok and logs the current mode description" do
      log = capture_log(fn -> assert ProductGate.log_startup_configuration() == :ok end)

      assert log =~ "[ProductGate]"
      assert log =~ "full (all applications)"
    end

    test "logs the configured product mode" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")

      log = capture_log(fn -> assert ProductGate.log_startup_configuration() == :ok end)

      assert log =~ "Prismatic Perimeter (EASM)"
    end
  end
end
