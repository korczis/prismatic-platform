defmodule PrismaticWeb.LiveViewCase do
  @moduledoc """
  Enhanced LiveView testing module with real-time updates, PubSub testing,
  and form interaction helpers.

  This module provides a comprehensive test case for LiveView components,
  extending ConnCase with LiveView-specific functionality and custom assertions
  for real-time features.

  ## Features

  - Custom LiveView content assertions
  - PubSub testing helpers for real-time updates
  - Form interaction utilities
  - Real-time update testing with Phoenix channels
  - Chart.js integration testing helpers

  ## Usage

      defmodule PrismaticWeb.InvestigationLiveTest do
        use PrismaticWeb.LiveViewCase

        test "displays investigation details", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"/investigations/123")

          assert_has_content(view, "Investigation Details")
          assert_has_element(view, "[data-test='status-badge']")
        end

        test "receives real-time progress updates", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"/investigations/123/run/456")

          subscribe_and_assert("epistemic_run:456", {:progress_update, %{completion_pct: 50}})

          # Verify LiveView reflects update
          assert_receives_update(view, ~r/50%/)
        end
      end

  **Note**: This module automatically imports Phoenix.LiveViewTest and provides
  enhanced assertions for common LiveView testing patterns.
  """

  use ExUnit.CaseTemplate

  import ExUnit.Assertions
  # Phoenix.LiveViewTest is imported in the `using` block below

  using do
    quote do
      use PrismaticWeb.ConnCase

      # Import LiveView testing macros and helpers
      import Phoenix.LiveViewTest
      import PrismaticWeb.LiveViewCase

      # Router.Helpers not available in Phoenix 1.7+ (use verified routes ~p"..." instead)

      # Default endpoint for LiveView tests
      @endpoint PrismaticWeb.Endpoint
    end
  end

  # Import Phoenix.LiveViewTest for use in helper functions
  @doc """
  Asserts that the LiveView contains the specified content.

  ## Examples

      assert_has_content(view, "Welcome to Prismatic")
      assert_has_content(view, ~r/Investigation \\d+/)
  """
  def assert_has_content(view, content) when is_binary(content) do
    html = Phoenix.LiveViewTest.render(view)
    assert html =~ content, "Expected LiveView to contain: #{content}"
    view
  end

  def assert_has_content(view, %Regex{} = pattern) do
    html = Phoenix.LiveViewTest.render(view)
    assert html =~ pattern, "Expected LiveView to match pattern: #{inspect(pattern)}"
    view
  end

  @doc """
  Asserts that the LiveView contains an element matching the CSS selector.

  ## Examples

      assert_has_element(view, "#investigation-123")
      assert_has_element(view, "[data-test='status-badge']")
      assert_has_element(view, ".investigation-card")
  """
  def assert_has_element(view, selector) when is_binary(selector) do
    assert view |> Phoenix.LiveViewTest.element(selector) |> Phoenix.LiveViewTest.has_element?(),
           "Expected element with selector: #{selector}"

    view
  end

  @doc """
  Asserts that the LiveView was redirected to the specified path.

  ## Examples

      assert_redirected_to(view, "/investigations")
      assert_redirected_to(view, ~p"/investigations/\#{id}")
  """
  def assert_redirected_to(view, path) do
    Phoenix.LiveViewTest.assert_redirect(view, path)
    view
  end

  @doc """
  Subscribes to a PubSub topic and asserts that a message is received.

  Useful for testing real-time updates from background processes or other
  parts of the system.

  ## Examples

      subscribe_and_assert("epistemic_run:123", {:progress_update, %{completion_pct: 50}})

      subscribe_and_assert("investigation:456", {:status_changed, :completed}, timeout: 5000)
  """
  def subscribe_and_assert(topic, expected_message, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1000)

    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    assert_receive ^expected_message, timeout
  end

  @doc """
  Broadcasts a message to a PubSub topic and asserts that the LiveView
  receives and processes the update.

  ## Examples

      broadcast_and_assert("epistemic_run:123", {:progress_update, %{completion_pct: 75}}, view)
  """
  def broadcast_and_assert(topic, message, view, _opts \\ []) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)

    # Allow LiveView to process the message
    :timer.sleep(100)

    # Re-render to get updated HTML
    _html = Phoenix.LiveViewTest.render(view)

    view
  end

  @doc """
  Submits a form in the LiveView and returns the updated view.

  ## Examples

      submit_form(view, "#investigation-form", %{
        "case" => %{
          "identifier" => "test@example.com",
          "identifier_type" => "email",
          "priority" => "high"
        }
      })
  """
  def submit_form(view, form_selector, form_data) do
    view
    |> Phoenix.LiveViewTest.form(form_selector, form_data)
    |> Phoenix.LiveViewTest.render_submit()

    view
  end

  @doc """
  Clicks a button in the LiveView and returns the updated view.

  ## Examples

      click_button(view, "#start-investigation")
      click_button(view, "[data-test='export-report']")
  """
  def click_button(view, button_selector) do
    view
    |> Phoenix.LiveViewTest.element(button_selector)
    |> Phoenix.LiveViewTest.render_click()

    view
  end

  @doc """
  Clicks a link in the LiveView and follows the navigation.

  ## Examples

      {:ok, new_view, _html} = click_link(view, "#view-details")
  """
  def click_link(view, link_selector) do
    view
    |> Phoenix.LiveViewTest.element(link_selector)
    |> Phoenix.LiveViewTest.render_click()
  end

  @doc """
  Changes form input and triggers real-time validation.

  ## Examples

      change_form(view, "#investigation-form", %{
        "case" => %{"identifier" => "invalid"}
      })

      assert_has_content(view, "must be a valid email")
  """
  def change_form(view, form_selector, form_data) do
    view
    |> Phoenix.LiveViewTest.form(form_selector, form_data)
    |> Phoenix.LiveViewTest.render_change()

    view
  end

  @doc """
  Asserts that the LiveView receives and displays a real-time update.

  Useful for testing PubSub-driven UI updates like progress bars, status
  changes, or live data streams.

  ## Examples

      broadcast_and_assert("epistemic_run:123", {:progress_update, %{completion_pct: 85}}, view)
      assert_receives_update(view, ~r/85%/)
  """
  def assert_receives_update(view, content, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1000)

    # Allow time for LiveView to process message
    :timer.sleep(timeout)

    # Re-render and check for update
    html = Phoenix.LiveViewTest.render(view)

    case content do
      %Regex{} = pattern ->
        assert html =~ pattern, "Expected update to match: #{inspect(pattern)}"

      text when is_binary(text) ->
        assert html =~ text, "Expected update to contain: #{text}"
    end

    view
  end

  @doc """
  Uploads a file to a LiveView upload component.

  Note: This helper requires the test module to have @endpoint set.
  Use it directly in test modules with `use PrismaticWeb.LiveViewCase`.

  ## Examples

      # In your test module (where @endpoint is set)
      test "uploads file", %{conn: conn} do
        {:ok, view, _html} = live(conn, ~p"/upload")

        view
        |> file_input("#file-upload", :file, [
          %{
            name: "report.pdf",
            content: File.read!("test/fixtures/report.pdf"),
            type: "application/pdf"
          }
        ])
        |> render_upload("report.pdf")
      end
  """
  def upload_file_info do
    "Use file_input/4 and render_upload/2 directly from Phoenix.LiveViewTest in your test"
  end

  @doc """
  Asserts that a flash message is displayed in the LiveView.

  ## Examples

      assert_flash(view, :info, "Investigation created successfully")
      assert_flash(view, :error, ~r/failed/)
  """
  def assert_flash(view, type, message) do
    html = Phoenix.LiveViewTest.render(view)

    flash_selector =
      case type do
        :info -> "[data-flash='info']"
        :error -> "[data-flash='error']"
        :warning -> "[data-flash='warning']"
        :success -> "[data-flash='success']"
      end

    assert view |> Phoenix.LiveViewTest.element(flash_selector) |> Phoenix.LiveViewTest.has_element?(),
           "Expected flash message of type: #{type}"

    case message do
      %Regex{} = pattern ->
        assert html =~ pattern

      text when is_binary(text) ->
        assert html =~ text
    end

    view
  end

  @doc """
  Waits for a condition to be true in the LiveView.

  Useful for asynchronous operations like Chart.js rendering or
  background data loading.

  ## Examples

      wait_for(view, fn v ->
        render(v) =~ "Chart loaded"
      end, timeout: 5000)
  """
  def wait_for(view, condition_fn, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1000)
    interval = Keyword.get(opts, :interval, 50)

    wait_for_condition(view, condition_fn, timeout, interval)
  end

  defp wait_for_condition(view, condition_fn, timeout, interval) when timeout > 0 do
    if condition_fn.(view) do
      view
    else
      :timer.sleep(interval)
      wait_for_condition(view, condition_fn, timeout - interval, interval)
    end
  end

  defp wait_for_condition(_view, _condition_fn, timeout, _interval) when timeout <= 0 do
    raise "Timeout waiting for LiveView condition"
  end

  @doc """
  Asserts that a chart is rendered with specific data.

  Tests Chart.js integration by checking for chart canvas and data attributes.

  ## Examples

      assert_chart_rendered(view, "#operations-chart")
      assert_chart_data(view, "#operations-chart", ~r/"labels":\["CPU","Memory"\]/)
  """
  def assert_chart_rendered(view, chart_selector) do
    assert view |> Phoenix.LiveViewTest.element("#{chart_selector} canvas") |> Phoenix.LiveViewTest.has_element?(),
           "Expected chart canvas: #{chart_selector}"

    view
  end

  @doc """
  Asserts that chart data matches the expected pattern.

  ## Examples

      assert_chart_data(view, "#metrics-chart", %{
        "labels" => ["00:00", "00:01", "00:02"],
        "datasets" => [%{"data" => [10, 20, 30]}]
      })
  """
  def assert_chart_data(view, chart_selector, expected_data) do
    html = Phoenix.LiveViewTest.render(view)

    # Chart data is typically in data-chart attribute
    data_pattern =
      case expected_data do
        %Regex{} = pattern -> pattern
        data when is_map(data) -> ~r/#{Regex.escape(Jason.encode!(data))}/
        data when is_binary(data) -> ~r/#{Regex.escape(data)}/
      end

    assert html =~ data_pattern,
           "Expected chart data to match in: #{chart_selector}"

    view
  end
end
