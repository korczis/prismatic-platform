defmodule PrismaticWeb.Components.PageHeaderTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PageHeader

  describe "page_header/1 slot usage" do
    test "renders with both :title_content and :actions slots" do
      assigns = %{
        title: "Default Title",
        subtitle: "Subtitle",
        show_sync: false,
        syncing: false,
        sync_progress: nil,
        title_content: [fn -> "Custom <b>Title</b>" end],
        actions: [fn -> ~s(<button class="test-action">Action</button>) end]
      }

      html = render_component(&page_header/1, assigns)

      assert html =~ "Custom <b>Title</b>"
      assert html =~ "Subtitle"
      assert html =~ "test-action"
    end

    test "renders with only :title_content slot" do
      assigns = %{subtitle: "Only slot"}

      html =
        render_component(
          &page_header/1,
          Map.put(assigns, :title_content, [
            fn -> "Slot Title" end
          ])
        )

      assert html =~ "Slot Title"
      assert html =~ "Only slot"
    end

    test "renders with only :actions slot" do
      assigns = %{title: "Title", subtitle: "With actions"}

      html =
        render_component(
          &page_header/1,
          Map.put(assigns, :actions, [
            fn -> ~s(<button class="test-action">Action</button>) end
          ])
        )

      assert html =~ "Title"
      assert html =~ "With actions"
      assert html =~ "test-action"
    end

    test "passing undeclared slot raises error" do
      assigns = %{title: "Title", undeclared: [fn -> "Should fail" end]}

      assert_raise ArgumentError, ~r/attempted to render slot :undeclared/, fn ->
        render_component(&page_header/1, assigns)
      end
    end

    test "matches Flowbite and project UI conventions" do
      assigns = %{title: "Flowbite Title", subtitle: "Flowbite Subtitle"}
      html = render_component(&page_header/1, assigns)
      assert html =~ "bg-white"
      assert html =~ "dark:bg-gray-900"
      assert html =~ "shadow-lg"
      assert html =~ "rounded-lg"
      assert html =~ "border"
      assert html =~ "p-6"
      assert html =~ "mb-8"
    end
  end
end
