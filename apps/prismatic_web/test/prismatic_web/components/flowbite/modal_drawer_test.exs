defmodule PrismaticWeb.Components.Flowbite.ModalDrawerRenderTest do
  @moduledoc """
  Comprehensive rendering tests for ModalDrawer components.

  Tests cover:
  - drawer/1 rendering with position/size variants
  - modal/1 rendering with size variants
  - confirmation_modal/1 rendering with type variants
  - loading_overlay/1 rendering
  - ARIA accessibility attributes
  - Show/hide state rendering
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.ModalDrawer

  # ── drawer/1 ───────────────────────────────────────────────────────────

  describe "drawer/1 basic rendering" do
    test "renders with required id attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={false}>
          Drawer content
        </ModalDrawer.drawer>
        """)

      assert html =~ "test-drawer"
    end

    test "renders with title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} title="My Drawer">
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "My Drawer"
      assert html =~ "text-lg font-semibold"
    end

    test "renders inner block content" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Drawer body content here
        </ModalDrawer.drawer>
        """)

      assert html =~ "Drawer body content here"
    end

    test "renders close button with sr-only text" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "sr-only"
      assert html =~ "Close"
    end

    test "renders aria-labelledby referencing drawer id" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "aria-labelledby=\"test-drawer-label\""
    end

    test "renders tabindex for keyboard focus" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "tabindex=\"-1\""
    end
  end

  describe "drawer/1 position variants" do
    test "renders right position by default" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "right-0"
    end

    test "renders left position" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} position="left">
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "left-0"
    end

    test "renders top position" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} position="top">
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "top-0"
      assert html =~ "w-full"
    end

    test "renders bottom position" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} position="bottom">
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "bottom-0"
      assert html =~ "w-full"
    end
  end

  describe "drawer/1 show/hide states" do
    test "shown drawer has translate-x-0" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "translate-x-0"
    end

    test "hidden drawer has translate-x-full" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={false}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "translate-x-full"
    end

    test "shows backdrop when show is true and backdrop enabled" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} backdrop={true}>
          Content
        </ModalDrawer.drawer>
        """)

      assert html =~ "test-drawer-backdrop"
      assert html =~ "fixed inset-0"
    end

    test "no backdrop when backdrop is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true} backdrop={false}>
          Content
        </ModalDrawer.drawer>
        """)

      refute html =~ "test-drawer-backdrop"
    end
  end

  describe "drawer/1 footer slot" do
    test "renders footer when provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.drawer id="test-drawer" show={true}>
          Content
          <:footer>Footer content</:footer>
        </ModalDrawer.drawer>
        """)

      assert html =~ "Footer content"
      assert html =~ "border-t"
    end
  end

  # ── modal/1 ────────────────────────────────────────────────────────────

  describe "modal/1 basic rendering" do
    test "renders when show is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true}>
          Modal content
        </ModalDrawer.modal>
        """)

      assert html =~ "test-modal"
      assert html =~ "Modal content"
    end

    test "does not render when show is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={false}>
          Modal content
        </ModalDrawer.modal>
        """)

      refute html =~ "Modal content"
    end

    test "renders with title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true} title="Modal Title">
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "Modal Title"
      assert html =~ "text-xl font-semibold"
    end

    test "renders close button" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true}>
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "Close modal"
    end

    test "renders fixed overlay with z-50" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true}>
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "fixed"
      assert html =~ "z-50"
    end
  end

  describe "modal/1 size variants" do
    test "renders default size with max-w-2xl" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true}>
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "max-w-2xl"
    end

    test "renders small size with max-w-md" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true} size="small">
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "max-w-md"
    end

    test "renders large size with max-w-4xl" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true} size="large">
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "max-w-4xl"
    end

    test "renders xl size with max-w-6xl" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true} size="xl">
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "max-w-6xl"
    end

    test "renders full size" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true} size="full">
          Content
        </ModalDrawer.modal>
        """)

      assert html =~ "w-full h-full"
    end
  end

  describe "modal/1 footer slot" do
    test "renders footer when provided" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.modal id="test-modal" show={true}>
          Content
          <:footer>
            <button>Save</button>
          </:footer>
        </ModalDrawer.modal>
        """)

      assert html =~ "Save"
      assert html =~ "border-t"
    end
  end

  # ── confirmation_modal/1 ───────────────────────────────────────────────

  describe "confirmation_modal/1" do
    test "renders with required attributes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Confirm Action"
          message="Are you sure?"
          on_confirm="confirmed"
        />
        """)

      assert html =~ "confirm-modal"
      assert html =~ "Confirm Action"
      assert html =~ "Are you sure?"
    end

    test "does not render when show is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={false}
          title="Delete?"
          message="Sure?"
          on_confirm="delete"
        />
        """)

      refute html =~ "Delete?"
    end

    test "renders confirm and cancel buttons with default labels" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Delete?"
          message="This cannot be undone."
          on_confirm="delete"
        />
        """)

      assert html =~ "Confirm"
      assert html =~ "Cancel"
    end

    test "renders custom button labels" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Delete?"
          message="Sure?"
          on_confirm="delete"
          confirm_label="Yes, delete"
          cancel_label="No, keep it"
        />
        """)

      assert html =~ "Yes, delete"
      assert html =~ "No, keep it"
    end

    test "renders danger type with red button styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Delete?"
          message="Permanent action."
          type={:danger}
          on_confirm="delete"
        />
        """)

      assert html =~ "bg-red-600"
    end

    test "renders warning type with amber button styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Warning"
          message="Proceed?"
          type={:warning}
          on_confirm="proceed"
        />
        """)

      assert html =~ "bg-amber-600"
    end

    test "renders info type with blue button styling" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Info"
          message="Continue?"
          type={:info}
          on_confirm="continue"
        />
        """)

      assert html =~ "bg-blue-600"
    end

    test "renders SVG icon" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Delete?"
          message="Sure?"
          on_confirm="delete"
        />
        """)

      assert html =~ "<svg"
    end

    test "confirm button triggers on_confirm event" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.confirmation_modal
          id="confirm-modal"
          show={true}
          title="Delete?"
          message="Sure?"
          on_confirm="do_delete"
        />
        """)

      assert html =~ "phx-click=\"do_delete\""
    end
  end

  # ── loading_overlay/1 ──────────────────────────────────────────────────

  describe "loading_overlay/1" do
    test "renders when show is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} />
        """)

      assert html =~ "fixed inset-0"
      assert html =~ "animate-spin"
    end

    test "does not render when show is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={false} />
        """)

      refute html =~ "animate-spin"
    end

    test "renders with custom message" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} message="Processing..." />
        """)

      assert html =~ "Processing..."
    end

    test "renders default loading message" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} />
        """)

      assert html =~ "Loading..."
    end

    test "renders spinner SVG" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} />
        """)

      assert html =~ "<svg"
      assert html =~ "animate-spin"
      assert html =~ "<circle"
    end

    test "renders with z-50 overlay" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} />
        """)

      assert html =~ "z-50"
    end

    test "renders semi-transparent backdrop" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} />
        """)

      assert html =~ "bg-gray-900"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <ModalDrawer.loading_overlay show={true} class="custom-overlay" />
        """)

      assert html =~ "custom-overlay"
    end
  end
end
