defmodule AppIdeWeb.AIADLiveTest do
  use AppIdeWeb.ConnCase

  import Phoenix.LiveViewTest

  setup do
    # Create a temporary directory for AIAD root
    tmp_dir = System.tmp_dir!() |> Path.join("aiad_test_#{System.unique_integer()}")
    File.mkdir_p!(tmp_dir)

    # Configure app to use it
    Application.put_env(:app_ide, :aiad_project_root, tmp_dir)

    # Restart AIAD processes to pick up new config
    for module <- [AppIde.AIAD.Registry, AppIde.AIAD.Watcher, AppIde.AIAD.QualityDNA] do
      if pid = Process.whereis(module) do
        Process.exit(pid, :kill)
      end
    end

    # Wait for supervisors to restart them
    Process.sleep(100)

    on_exit(fn ->
      File.rm_rf(tmp_dir)
      Application.delete_env(:app_ide, :aiad_project_root)
    end)

    {:ok, %{tmp_dir: tmp_dir}}
  end

  describe "AIAD route" do
    test "mounts successfully with empty aiad root", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ide/aiad")
      assert html =~ "AIAD Command Center"
    end
  end
end
