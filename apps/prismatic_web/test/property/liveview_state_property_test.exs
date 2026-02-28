defmodule PrismaticWeb.LiveViewStatePropertyTest do
  @moduledoc """
  Property-based tests for LiveView State Management.

  Tests state management invariants:
  - Assign updates
  - Event handling
  - Socket state
  - Flash messages
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for assign keys
  defp assign_key do
    member_of([
      :user,
      :items,
      :page,
      :filter,
      :sort,
      :loading,
      :error,
      :flash,
      :modal,
      :form
    ])
  end

  # Generator for assign values
  defp assign_value do
    one_of([
      constant(nil),
      boolean(),
      integer(-1000..1000),
      string(:alphanumeric, max_length: 100),
      list_of(string(:alphanumeric, max_length: 20), max_length: 10),
      fixed_map(%{
        id: integer(1..10_000),
        name: string(:alphanumeric, max_length: 50),
        active: boolean()
      })
    ])
  end

  # Generator for event names
  defp event_name do
    member_of([
      "click",
      "submit",
      "change",
      "validate",
      "delete",
      "save",
      "cancel",
      "load_more",
      "filter",
      "sort"
    ])
  end

  # Generator for event params
  defp event_params do
    fixed_map(%{
      id: one_of([constant(nil), integer(1..10_000), string(:alphanumeric, max_length: 20)]),
      value: one_of([constant(nil), string(:alphanumeric, max_length: 100)]),
      checked: one_of([constant(nil), boolean()])
    })
  end

  # Generator for flash types
  defp flash_type do
    member_of([:info, :error, :warning, :success])
  end

  # Generator for pagination params
  defp pagination_params do
    fixed_map(%{
      page: integer(1..100),
      per_page: member_of([10, 20, 50, 100]),
      total: integer(0..10_000)
    })
  end

  # Generator for form changeset
  defp form_changeset do
    fixed_map(%{
      valid?: boolean(),
      changes:
        fixed_map(%{
          name: string(:alphanumeric, max_length: 50),
          email: string(:alphanumeric, max_length: 50)
        }),
      errors:
        list_of(
          tuple({member_of([:name, :email]), string(:alphanumeric, max_length: 50)}),
          max_length: 3
        )
    })
  end

  describe "assign update properties" do
    property "assign creates new key" do
      check all(
              key <- assign_key(),
              value <- assign_value(),
              max_runs: 100
            ) do
        socket = create_socket()
        updated = assign(socket, key, value)

        assert Map.has_key?(updated.assigns, key)
        assert updated.assigns[key] == value
      end
    end

    property "assign overwrites existing key" do
      check all(
              key <- assign_key(),
              value1 <- assign_value(),
              value2 <- assign_value(),
              max_runs: 50
            ) do
        socket = create_socket()
        socket = assign(socket, key, value1)
        updated = assign(socket, key, value2)

        assert updated.assigns[key] == value2
      end
    end

    property "multiple assigns preserve all values" do
      check all(
              assigns <- list_of(tuple({assign_key(), assign_value()}), min_length: 2, max_length: 10),
              max_runs: 30
            ) do
        unique_assigns = Enum.uniq_by(assigns, fn {k, _} -> k end)

        socket =
          Enum.reduce(unique_assigns, create_socket(), fn {k, v}, s ->
            assign(s, k, v)
          end)

        Enum.each(unique_assigns, fn {key, value} ->
          assert socket.assigns[key] == value
        end)
      end
    end

    property "assign_new only sets if not present" do
      check all(
              key <- assign_key(),
              value1 <- assign_value(),
              value2 <- assign_value(),
              max_runs: 50
            ) do
        socket = create_socket()
        socket = assign(socket, key, value1)
        updated = assign_new(socket, key, fn -> value2 end)

        # Original value should be preserved
        assert updated.assigns[key] == value1
      end
    end
  end

  describe "event handling properties" do
    property "event handler receives params" do
      check all(
              event <- event_name(),
              params <- event_params(),
              max_runs: 50
            ) do
        socket = create_socket()
        {result, _socket} = handle_event(event, params, socket)

        assert result == :noreply or result == :reply
      end
    end

    property "unknown event returns error" do
      check all(
              event <- string(:alphanumeric, min_length: 20, max_length: 30),
              params <- event_params(),
              max_runs: 30
            ) do
        socket = create_socket()
        result = handle_unknown_event(event, params, socket)

        assert {:error, :unknown_event} = result
      end
    end

    property "event can update assigns" do
      check all(
              key <- assign_key(),
              value <- assign_value(),
              max_runs: 50
            ) do
        socket = create_socket()
        updated = handle_assign_event(socket, key, value)

        assert updated.assigns[key] == value
      end
    end
  end

  describe "flash message properties" do
    property "put_flash adds message" do
      check all(
              type <- flash_type(),
              message <- string(:printable, min_length: 1, max_length: 200),
              max_runs: 50
            ) do
        socket = create_socket()
        updated = put_flash(socket, type, message)

        flash_message = get_flash(updated, type)
        assert flash_message == message
      end
    end

    property "clear_flash removes message" do
      check all(
              type <- flash_type(),
              message <- string(:printable, min_length: 1, max_length: 200),
              max_runs: 50
            ) do
        socket = create_socket()
        socket = put_flash(socket, type, message)
        updated = clear_flash(socket, type)

        flash_message = get_flash(updated, type)
        assert flash_message == nil
      end
    end

    property "multiple flash types are independent" do
      check all(
              message1 <- string(:printable, min_length: 1, max_length: 100),
              message2 <- string(:printable, min_length: 1, max_length: 100),
              max_runs: 30
            ) do
        socket = create_socket()
        socket = put_flash(socket, :info, message1)
        socket = put_flash(socket, :error, message2)

        assert get_flash(socket, :info) == message1
        assert get_flash(socket, :error) == message2
      end
    end
  end

  describe "pagination properties" do
    property "page number is bounded" do
      check all(
              pagination <- pagination_params(),
              max_runs: 100
            ) do
        total_pages = calculate_total_pages(pagination.total, pagination.per_page)

        bounded_page = bound_page(pagination.page, total_pages)

        assert bounded_page >= 1
        assert bounded_page <= max(total_pages, 1)
      end
    end

    property "offset calculation is correct" do
      check all(pagination <- pagination_params(), max_runs: 100) do
        offset = calculate_offset(pagination.page, pagination.per_page)

        expected = (pagination.page - 1) * pagination.per_page
        assert offset == expected
      end
    end

    property "next page increments correctly" do
      check all(pagination <- pagination_params(), max_runs: 50) do
        total_pages = calculate_total_pages(pagination.total, pagination.per_page)
        next = next_page(pagination.page, total_pages)

        if pagination.page < total_pages do
          assert next == pagination.page + 1
        else
          assert next == pagination.page
        end
      end
    end

    property "prev page decrements correctly" do
      check all(pagination <- pagination_params(), max_runs: 50) do
        prev = prev_page(pagination.page)

        if pagination.page > 1 do
          assert prev == pagination.page - 1
        else
          assert prev == 1
        end
      end
    end
  end

  describe "form state properties" do
    property "form changeset validity is preserved" do
      check all(changeset <- form_changeset(), max_runs: 50) do
        socket = create_socket()
        updated = assign(socket, :changeset, changeset)

        assert updated.assigns.changeset.valid? == changeset.valid?
      end
    end

    property "form errors are accessible" do
      check all(changeset <- form_changeset(), max_runs: 50) do
        if !Enum.empty?(changeset.errors) do
          errors = get_form_errors(changeset)
          assert length(errors) == length(changeset.errors)
        end
      end
    end

    property "form changes are tracked" do
      check all(changeset <- form_changeset(), max_runs: 50) do
        changes = get_form_changes(changeset)
        assert is_map(changes)
      end
    end
  end

  describe "loading state properties" do
    property "loading state is boolean" do
      check all(loading <- boolean(), max_runs: 50) do
        socket = create_socket()
        updated = assign(socket, :loading, loading)

        assert is_boolean(updated.assigns.loading)
      end
    end

    property "start_async sets loading" do
      check all(key <- assign_key(), max_runs: 30) do
        socket = create_socket()
        updated = start_async_loading(socket, key)

        assert updated.assigns.loading == true
        assert updated.assigns[:loading_key] == key
      end
    end

    property "finish_async clears loading" do
      check all(
              key <- assign_key(),
              result <- assign_value(),
              max_runs: 30
            ) do
        socket = create_socket()
        socket = start_async_loading(socket, key)
        updated = finish_async_loading(socket, key, result)

        assert updated.assigns.loading == false
        assert updated.assigns[key] == result
      end
    end
  end

  describe "modal state properties" do
    property "open_modal sets modal state" do
      check all(
              modal_id <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 50
            ) do
        socket = create_socket()
        updated = open_modal(socket, modal_id)

        assert updated.assigns.modal == modal_id
        assert updated.assigns.modal_open == true
      end
    end

    property "close_modal clears modal state" do
      check all(modal_id <- string(:alphanumeric, min_length: 5, max_length: 20), max_runs: 50) do
        socket = create_socket()
        socket = open_modal(socket, modal_id)
        updated = close_modal(socket)

        assert updated.assigns.modal == nil
        assert updated.assigns.modal_open == false
      end
    end
  end

  # Helper functions (simulated LiveView socket)

  defp create_socket do
    %{
      assigns: %{},
      flash: %{}
    }
  end

  defp assign(socket, key, value) do
    %{socket | assigns: Map.put(socket.assigns, key, value)}
  end

  defp assign_new(socket, key, fun) do
    if Map.has_key?(socket.assigns, key) do
      socket
    else
      assign(socket, key, fun.())
    end
  end

  defp handle_event(_event, _params, socket) do
    {:noreply, socket}
  end

  defp handle_unknown_event(_event, _params, _socket) do
    {:error, :unknown_event}
  end

  defp handle_assign_event(socket, key, value) do
    assign(socket, key, value)
  end

  defp put_flash(socket, type, message) do
    %{socket | flash: Map.put(socket.flash, type, message)}
  end

  defp get_flash(socket, type) do
    Map.get(socket.flash, type)
  end

  defp clear_flash(socket, type) do
    %{socket | flash: Map.delete(socket.flash, type)}
  end

  defp calculate_total_pages(total, per_page) do
    ceil(total / per_page)
  end

  defp bound_page(page, total_pages) do
    page |> max(1) |> min(max(total_pages, 1))
  end

  defp calculate_offset(page, per_page) do
    (page - 1) * per_page
  end

  defp next_page(page, total_pages) do
    min(page + 1, total_pages)
  end

  defp prev_page(page) do
    max(page - 1, 1)
  end

  defp get_form_errors(changeset) do
    changeset.errors
  end

  defp get_form_changes(changeset) do
    changeset.changes
  end

  defp start_async_loading(socket, key) do
    socket
    |> assign(:loading, true)
    |> assign(:loading_key, key)
  end

  defp finish_async_loading(socket, key, result) do
    socket
    |> assign(:loading, false)
    |> assign(:loading_key, nil)
    |> assign(key, result)
  end

  defp open_modal(socket, modal_id) do
    socket
    |> assign(:modal, modal_id)
    |> assign(:modal_open, true)
  end

  defp close_modal(socket) do
    socket
    |> assign(:modal, nil)
    |> assign(:modal_open, false)
  end
end
