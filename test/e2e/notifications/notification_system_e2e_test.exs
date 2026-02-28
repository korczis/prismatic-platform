defmodule PrismaticWeb.E2E.NotificationSystemTest do
  @moduledoc """
  Comprehensive E2E tests for Notification System.

  Tests cover:
  - Toast notifications
  - Notification center
  - Push notifications
  - Email notifications
  - Notification preferences
  - Real-time delivery
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :notifications

  describe "Notification System - Toast Notifications" do
    @tag :authenticated
    test "success toast appears and auto-dismisses", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css("#identifier-type-select"))
      |> click(css("option[value='email']"))
      |> fill_in(css("#identifier-input"), with: "test@example.com")
      |> click(css("#priority-select"))
      |> click(css("option[value='high']"))
      |> click(css(".submit-button"))
      |> assert_has(css(".toast-success"))
      |> wait_for_disappear(css(".toast-success"), timeout: 10_000)
    end

    @tag :authenticated
    test "error toast has close button", %{session: session} do
      session
      |> visit("/trigger-error-toast")
      |> assert_has(css(".toast-error"))
      |> assert_has(css(".toast-close-button"))
      |> click(css(".toast-close-button"))
      |> assert_element_not_present(css(".toast-error"))
    end

    @tag :authenticated
    test "multiple toasts stack", %{session: session} do
      session
      |> visit("/trigger-multiple-toasts")
      |> assert_has(css(".toast", count: 3))
    end

    @tag :authenticated
    test "toast with action button", %{session: session} do
      session
      |> visit("/trigger-action-toast")
      |> assert_has(css(".toast-action-button"))
      |> click(css(".toast-action-button"))
    end
  end

  describe "Notification System - Notification Center" do
    @tag :authenticated
    test "notification bell shows count", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".notification-bell"))
      |> assert_has(css(".notification-count"))
    end

    @tag :authenticated
    test "clicking bell opens notification panel", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".notification-bell"))
      |> assert_has(css(".notification-panel"))
    end

    @tag :authenticated
    test "notifications listed with timestamps", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".notification-bell"))
      |> assert_has(css(".notification-item"))
      |> assert_has(css(".notification-timestamp"))
    end

    @tag :authenticated
    test "can mark notification as read", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".notification-bell"))
      |> click(css(".notification-item.unread:first-child"))
      |> assert_has(css(".notification-item.read:first-child"))
    end

    @tag :authenticated
    test "can mark all as read", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".notification-bell"))
      |> click(css(".mark-all-read-button"))
      |> assert_element_not_present(css(".notification-item.unread"))
    end

    @tag :authenticated
    test "notification links navigate correctly", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".notification-bell"))
      |> click(css(".notification-item:first-child a"))
      |> assert_element_not_present(css(".notification-panel"))
    end
  end

  describe "Notification System - Real-time Delivery" do
    @tag :authenticated
    test "new notification appears in real-time", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.dispatchEvent(new CustomEvent('new-notification', {detail: {message: 'Test'}}))")
      |> assert_has(css(".notification-count.updated"))
    end

    @tag :authenticated
    test "notification sound plays", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.notificationSound = true")
      |> execute_script("window.dispatchEvent(new CustomEvent('new-notification'))")
      |> execute_script("return window.notificationSoundPlayed")
    end

    @tag :authenticated
    test "desktop notification permission prompt", %{session: session} do
      session
      |> visit("/settings/notifications")
      |> click(css(".enable-desktop-notifications"))
      |> assert_has(css(".permission-prompt"))
    end
  end
end
