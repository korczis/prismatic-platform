defmodule PrismaticWeb.Components.Flowbite.ToastNotificationRenderTest do
  @moduledoc """
  Comprehensive rendering and helper tests for ToastNotification component.

  Tests cover:
  - toast_container/1 rendering with positions
  - toast_item/1 rendering with all types (success, error, warning, info)
  - put_toast/4 socket helper
  - dismiss_toast/2 socket helper
  - clear_toasts/1 socket helper
  - Position classes
  - Accessibility attributes
  - Dismiss button rendering
  - Action button rendering
  - Auto-dismiss attributes
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2, assign: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.ToastNotification

  # Helper to create a mock socket with assigns
  defp mock_socket(assigns \\ %{}) do
    %Phoenix.LiveView.Socket{
      assigns: Map.merge(%{__changed__: %{}}, assigns)
    }
  end

  describe "toast_container/1 rendering" do
    test "renders empty container with no toasts" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} />
        """)

      assert html =~ "id=\"toast-container\""
      assert html =~ "aria-live=\"polite\""
      assert html =~ "aria-atomic=\"true\""
    end

    test "renders container with default top-right position" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} />
        """)

      assert html =~ "fixed"
      assert html =~ "top-5"
      assert html =~ "right-5"
      assert html =~ "z-50"
    end

    test "renders container with top-left position" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} position="top-left" />
        """)

      assert html =~ "top-5"
      assert html =~ "left-5"
    end

    test "renders container with bottom-right position" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} position="bottom-right" />
        """)

      assert html =~ "bottom-5"
      assert html =~ "right-5"
    end

    test "renders container with bottom-left position" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} position="bottom-left" />
        """)

      assert html =~ "bottom-5"
      assert html =~ "left-5"
    end

    test "falls back to top-right for invalid position" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} position="invalid" />
        """)

      assert html =~ "top-5"
      assert html =~ "right-5"
    end

    test "renders toast items for each toast in list" do
      assigns = %{
        toasts: [
          %{id: "toast-1", type: :success, message: "First toast", duration: 5000},
          %{id: "toast-2", type: :error, message: "Second toast", duration: 5000}
        ]
      }

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} />
        """)

      assert html =~ "toast-1"
      assert html =~ "toast-2"
      assert html =~ "First toast"
      assert html =~ "Second toast"
    end

    test "accepts custom CSS classes" do
      assigns = %{toasts: []}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_container toasts={@toasts} class="my-custom" />
        """)

      assert html =~ "my-custom"
    end
  end

  describe "toast_item/1 rendering" do
    test "renders success toast with correct styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-success"
          type={:success}
          message="Operation completed!"
        />
        """)

      assert html =~ "id=\"toast-success\""
      assert html =~ "role=\"alert\""
      assert html =~ "Operation completed!"
      assert html =~ "bg-emerald-800"
      assert html =~ "text-emerald-300"
      assert html =~ "Success icon"
    end

    test "renders error toast with correct styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-error"
          type={:error}
          message="Something went wrong"
        />
        """)

      assert html =~ "Something went wrong"
      assert html =~ "bg-red-500/10"
      assert html =~ "text-red-300"
      assert html =~ "Error icon"
    end

    test "renders warning toast with correct styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-warning"
          type={:warning}
          message="Please review"
        />
        """)

      assert html =~ "Please review"
      assert html =~ "bg-amber-800"
      assert html =~ "text-amber-300"
      assert html =~ "Warning icon"
    end

    test "renders info toast with correct styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-info"
          type={:info}
          message="New update available"
        />
        """)

      assert html =~ "New update available"
      assert html =~ "bg-blue-500/10"
      assert html =~ "text-blue-300"
      assert html =~ "Info icon"
    end

    test "renders unknown type with default styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-unknown"
          type={:unknown}
          message="Unknown type"
        />
        """)

      assert html =~ "Unknown type"
      assert html =~ "bg-white/5"
      assert html =~ "text-gray-200"
    end

    test "renders dismiss button by default" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-dismiss"
          type={:info}
          message="Dismissible"
        />
        """)

      assert html =~ "aria-label=\"Close\""
      assert html =~ "Close"
    end

    test "hides dismiss button when dismissible is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-no-dismiss"
          type={:info}
          message="Not dismissible"
          dismissible={false}
        />
        """)

      refute html =~ "aria-label=\"Close\""
    end

    test "renders action button when action is provided" do
      assigns = %{action: %{label: "Undo", event: "undo_action", value: "123"}}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-action"
          type={:success}
          message="Item deleted"
          action={@action}
        />
        """)

      assert html =~ "Undo"
      assert html =~ "phx-click=\"undo_action\""
      assert html =~ "phx-value-id=\"123\""
    end

    test "does not render action button when action is nil" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-no-action"
          type={:info}
          message="No action"
        />
        """)

      refute html =~ "phx-click=\"undo"
    end

    test "includes auto-dismiss attributes for positive duration" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-auto"
          type={:info}
          message="Auto dismiss"
          duration={3000}
        />
        """)

      # The phx-mounted attribute triggers auto-dismiss JS commands
      assert html =~ "phx-mounted"
    end

    test "does not auto-dismiss when duration is 0" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-permanent"
          type={:info}
          message="Permanent"
          duration={0}
        />
        """)

      # Should not have phx-mounted for auto-dismiss
      refute html =~ "phx-mounted"
    end

    test "includes SVG icon for each type" do
      for type <- [:success, :error, :warning, :info] do
        assigns = %{type: type}

        html =
          rendered_to_string(~H"""
          <ToastNotification.toast_item
            id={"toast-#{@type}"}
            type={@type}
            message="Test"
          />
          """)

        assert html =~ "<svg"
        assert html =~ "aria-hidden=\"true\""
      end
    end

    test "renders with slide-in animation class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ToastNotification.toast_item
          id="toast-animated"
          type={:info}
          message="Animated"
        />
        """)

      assert html =~ "animate-slide-in-right"
    end
  end

  describe "put_toast/4 helper" do
    test "adds toast to socket assigns" do
      socket = mock_socket()
      result = ToastNotification.put_toast(socket, :success, "Done!")

      assert length(result.assigns.toasts) == 1
      [toast] = result.assigns.toasts
      assert toast.type == :success
      assert toast.message == "Done!"
      assert toast.duration == 5000
      assert toast.dismissible == true
      assert String.starts_with?(toast.id, "toast-")
    end

    test "adds toast with custom duration" do
      socket = mock_socket()
      result = ToastNotification.put_toast(socket, :error, "Error!", duration: 10_000)

      [toast] = result.assigns.toasts
      assert toast.duration == 10_000
    end

    test "adds toast with action" do
      socket = mock_socket()
      action = %{label: "Undo", event: "undo", value: "42"}
      result = ToastNotification.put_toast(socket, :info, "Deleted", action: action)

      [toast] = result.assigns.toasts
      assert toast.action == action
    end

    test "adds toast with dismissible false" do
      socket = mock_socket()
      result = ToastNotification.put_toast(socket, :warning, "Warning!", dismissible: false)

      [toast] = result.assigns.toasts
      assert toast.dismissible == false
    end

    test "prepends new toast to existing toasts" do
      socket = mock_socket(%{toasts: [%{id: "existing", type: :info, message: "Old"}]})
      result = ToastNotification.put_toast(socket, :success, "New!")

      assert length(result.assigns.toasts) == 2
      [newest | _] = result.assigns.toasts
      assert newest.message == "New!"
    end

    test "generates unique toast IDs" do
      socket = mock_socket()
      result1 = ToastNotification.put_toast(socket, :info, "First")
      result2 = ToastNotification.put_toast(socket, :info, "Second")

      [toast1] = result1.assigns.toasts
      [toast2] = result2.assigns.toasts
      assert toast1.id != toast2.id
    end

    test "handles missing toasts in assigns gracefully" do
      socket = mock_socket()
      result = ToastNotification.put_toast(socket, :info, "First toast")

      assert length(result.assigns.toasts) == 1
    end
  end

  describe "dismiss_toast/2 helper" do
    test "removes toast by ID" do
      toast1 = %{id: "toast-1", type: :info, message: "First"}
      toast2 = %{id: "toast-2", type: :success, message: "Second"}
      socket = mock_socket(%{toasts: [toast1, toast2]})

      result = ToastNotification.dismiss_toast(socket, "toast-1")

      assert length(result.assigns.toasts) == 1
      [remaining] = result.assigns.toasts
      assert remaining.id == "toast-2"
    end

    test "does nothing when toast ID not found" do
      toast = %{id: "toast-1", type: :info, message: "First"}
      socket = mock_socket(%{toasts: [toast]})

      result = ToastNotification.dismiss_toast(socket, "nonexistent")

      assert length(result.assigns.toasts) == 1
    end

    test "handles empty toasts list" do
      socket = mock_socket(%{toasts: []})

      result = ToastNotification.dismiss_toast(socket, "toast-1")

      assert result.assigns.toasts == []
    end
  end

  describe "clear_toasts/1 helper" do
    test "removes all toasts" do
      toasts = [
        %{id: "toast-1", type: :info, message: "First"},
        %{id: "toast-2", type: :success, message: "Second"},
        %{id: "toast-3", type: :error, message: "Third"}
      ]

      socket = mock_socket(%{toasts: toasts})

      result = ToastNotification.clear_toasts(socket)

      assert result.assigns.toasts == []
    end

    test "handles already empty toasts" do
      socket = mock_socket(%{toasts: []})

      result = ToastNotification.clear_toasts(socket)

      assert result.assigns.toasts == []
    end
  end
end
