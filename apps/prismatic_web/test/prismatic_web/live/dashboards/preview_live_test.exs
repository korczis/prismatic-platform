defmodule PrismaticWeb.Dashboards.PreviewLiveTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Dashboards.PreviewLive

  describe "module compilation" do
    test "module is loaded and has expected callbacks" do
      assert Code.ensure_loaded?(PreviewLive)
      assert function_exported?(PreviewLive, :mount, 3)
      assert function_exported?(PreviewLive, :render, 1)
    end

    test "uses PrismaticWeb live_view" do
      assert PreviewLive.__live__()[:kind] == :view
    end
  end

  describe "mount/3" do
    test "assigns page title, tokens, sparkline data, and pipeline steps" do
      {:ok, socket} =
        PreviewLive.mount(
          %{},
          %{},
          %Phoenix.LiveView.Socket{
            endpoint: PrismaticWeb.Endpoint,
            assigns: %{__changed__: %{}, flash: %{}}
          }
        )

      assert socket.assigns.page_title == "Dashboard Component Preview"
      assert is_map(socket.assigns.tokens)
      assert is_list(socket.assigns.sparkline_data)
      assert is_list(socket.assigns.pipeline_steps)
    end

    test "sparkline_data is deterministic (no PRNG dependency)" do
      {:ok, socket1} = mount_fresh()
      {:ok, socket2} = mount_fresh()

      assert socket1.assigns.sparkline_data == socket2.assigns.sparkline_data
    end

    test "pipeline_steps contains expected demo data with varied statuses" do
      {:ok, socket} = mount_fresh()
      statuses = Enum.map(socket.assigns.pipeline_steps, & &1.status)

      assert :success in statuses
      assert :running in statuses
      assert :pending in statuses
    end

    test "tokens include all dashboard color keys" do
      {:ok, socket} = mount_fresh()
      tokens = socket.assigns.tokens

      assert Map.has_key?(tokens, :colors)
      assert Map.has_key?(tokens, :status)
    end
  end

  defp mount_fresh do
    PreviewLive.mount(
      %{},
      %{},
      %Phoenix.LiveView.Socket{
        endpoint: PrismaticWeb.Endpoint,
        assigns: %{__changed__: %{}, flash: %{}}
      }
    )
  end
end
