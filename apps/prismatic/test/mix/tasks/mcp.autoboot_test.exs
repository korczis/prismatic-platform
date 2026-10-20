defmodule Mix.Tasks.Mcp.AutobootTest do
  @moduledoc """
  #2089: MCP auto-boot is opt-in. `mix mcp.autoboot` enables it only for `start`. Enabling
  it boots the whole fleet when the orchestrator initialises, so `recover`, `restart` and the
  read-only subcommands must leave the orchestrator dormant.

  The task itself is not run here: it starts the MCP application and the server fleet.
  """
  # Why async: false: enable_autoboot/1 writes the :prismatic_mcp application env.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Mcp.Autoboot

  test "start enables auto-boot" do
    assert Autoboot.autoboot_command?(["start", "--all-servers"])
  end

  test "every other subcommand and the default status run do not" do
    for command <- ~w(restart recover status stop health info ready) do
      refute Autoboot.autoboot_command?([command]), "#{command} enabled auto-boot"
    end

    refute Autoboot.autoboot_command?([])
  end

  describe "enable_autoboot/1" do
    setup do
      saved = Application.fetch_env(:prismatic_mcp, :autoboot)

      on_exit(fn ->
        case saved do
          {:ok, value} -> Application.put_env(:prismatic_mcp, :autoboot, value)
          :error -> Application.delete_env(:prismatic_mcp, :autoboot)
        end
      end)

      :ok
    end

    # Regression (#2089 review): config/runtime.exs sets `autoboot` at app.config. Applied
    # after the task's put_env, it would leave `mix mcp.autoboot start` dormant. The loader
    # here plays runtime.exs with PRISMATIC_MCP_AUTOBOOT unset.
    test "start enables auto-boot after the runtime config is applied, not before" do
      runtime_config = fn -> Application.put_env(:prismatic_mcp, :autoboot, false) end

      assert :ok = Autoboot.enable_autoboot(["start"], runtime_config)
      assert Application.get_env(:prismatic_mcp, :autoboot) == true
    end

    test "other subcommands leave the setting alone" do
      Application.put_env(:prismatic_mcp, :autoboot, false)

      assert :ok = Autoboot.enable_autoboot(["recover"], fn -> :ok end)
      assert Application.get_env(:prismatic_mcp, :autoboot) == false
    end
  end
end
