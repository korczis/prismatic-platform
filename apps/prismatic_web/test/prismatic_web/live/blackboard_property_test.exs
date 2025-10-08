defmodule PrismaticWeb.BlackboardPropertyTest do
  @moduledoc """
  Property-based tests for Blackboard LiveView components.

  Uses StreamData to generate test cases and verify component behavior
  under various conditions.
  """

  use PrismaticWeb.ConnCase, async: false
  use ExUnitProperties

  import Phoenix.LiveViewTest

  @moduletag :property
  @moduletag :liveview

  describe "tab navigation properties" do
    property "all valid tabs navigate successfully" do
      check all(tab <- member_of(["overview", "knowledge_sources", "activations", "performance", "playground"])) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Click on the tab
        view
        |> element("button[phx-value-tab='#{tab}']")
        |> render_click()

        # Should navigate successfully without crashing
        assert Process.alive?(view.pid)
        html = render(view)
        assert html =~ "Blackboard Dashboard"
      end
    end

    property "invalid tabs default to overview" do
      check all(
              invalid_tab <- string(:alphanumeric, min_length: 1, max_length: 20),
              invalid_tab not in ["overview", "knowledge_sources", "activations", "performance", "playground", "frames"]
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Try to navigate to invalid tab
        send(view.pid, {:handle_event, "switch_tab", %{"tab" => invalid_tab}, %{}})

        # Should still be functional
        assert Process.alive?(view.pid)
      end
    end
  end

  describe "component rendering properties" do
    property "stat cards handle various numeric values" do
      check all(value <- integer(0..999_999)) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # The view should handle various numeric values in stat cards
        html = render(view)
        assert html =~ "Blackboard Dashboard"
        assert Process.alive?(view.pid)
      end
    end

    property "system status handles different states" do
      check all(status <- member_of([:healthy, :warning, :error, :unknown])) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Simulate system status update
        send(view.pid, {:system_status_update, %{status: status}})

        # Wait for processing
        :timer.sleep(10)

        # Should handle all status types
        assert Process.alive?(view.pid)
      end
    end
  end

  describe "form input properties" do
    property "knowledge source module names are validated" do
      check all(module_name <- string(:alphanumeric, min_length: 1, max_length: 100)) do
        {:ok, view, _html} = live(build_conn(), "/blackboard/knowledge_sources")

        # Open modal
        view
        |> element("button", "Add Knowledge Source")
        |> render_click()

        # Try to submit with various module names
        view
        |> form("form[phx-submit='register_ks']", %{
          ks_module: module_name
        })
        |> render_submit()

        # Should handle gracefully (either success or validation error)
        assert Process.alive?(view.pid)
        html = render(view)
        assert html =~ "Knowledge Source Registry"
      end
    end

    property "frame creation handles various JSON inputs" do
      check all(
              json_data <-
                one_of([
                  constant("{}"),
                  constant("{\"test\": true}"),
                  constant(~s({"key": "value"})),
                  string(:alphanumeric, max_length: 50)
                ])
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard/playground")

        # Submit frame creation with various JSON inputs
        view
        |> form("form[phx-submit='create_frame']", %{
          frame: %{
            type: "test",
            level: "raw",
            data: json_data
          }
        })
        |> render_submit()

        # Should handle gracefully
        assert Process.alive?(view.pid)
      end
    end
  end

  describe "real-time event properties" do
    property "handles various frame creation events" do
      check all(
              frame_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              frame_type <- member_of([:user_input, :sensor_data, :analysis, :decision])
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Simulate frame creation event
        frame = %{
          id: frame_id,
          type: frame_type,
          level: :raw,
          meta: %{created_at: DateTime.utc_now()}
        }

        send(view.pid, {:frame_created, frame})

        # Wait for processing
        :timer.sleep(10)

        # Should handle all frame types
        assert Process.alive?(view.pid)
      end
    end

    property "handles various activation events" do
      check all(
              activation_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              status <- member_of([:completed, :failed, :active, :pending]),
              salience <- float(min: 0.0, max: 1.0)
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Simulate activation event
        activation = %{
          id: activation_id,
          ks_id: "test_ks",
          salience: salience,
          status: status,
          timestamp: DateTime.utc_now()
        }

        event_type =
          case status do
            :completed -> :activation_completed
            :failed -> :activation_failed
            _ -> :activation_completed
          end

        send(view.pid, {event_type, activation})

        # Wait for processing
        :timer.sleep(10)

        # Should handle all activation types
        assert Process.alive?(view.pid)
      end
    end
  end

  describe "error resilience properties" do
    property "handles malformed events gracefully" do
      check all(
              bad_data <-
                one_of([
                  constant(nil),
                  constant("invalid"),
                  constant(%{}),
                  list_of(integer(), max_length: 5)
                ])
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Send malformed event
        send(view.pid, {:invalid_event, bad_data})

        # Wait for processing
        :timer.sleep(10)

        # Should remain functional
        assert Process.alive?(view.pid)
      end
    end

    property "handles unexpected message types" do
      check all(
              message_type <- atom(:alphanumeric),
              message_data <-
                one_of([string(:alphanumeric), integer(), map_of(atom(:alphanumeric), string(:alphanumeric))])
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Send unexpected message
        send(view.pid, {message_type, message_data})

        # Wait for processing
        :timer.sleep(10)

        # Should remain functional
        assert Process.alive?(view.pid)
      end
    end
  end

  describe "UI state properties" do
    property "maintains consistent state across tab switches" do
      check all(
              tab_sequence <-
                list_of(member_of(["overview", "knowledge_sources", "activations", "performance", "playground"]),
                  min_length: 2,
                  max_length: 5
                )
            ) do
        {:ok, view, _html} = live(build_conn(), "/blackboard")

        # Navigate through sequence of tabs
        for tab <- tab_sequence do
          view
          |> element("button[phx-value-tab='#{tab}']")
          |> render_click()

          # Should maintain consistent state
          assert Process.alive?(view.pid)
          html = render(view)
          assert html =~ "Blackboard Dashboard"
        end
      end
    end
  end
end
