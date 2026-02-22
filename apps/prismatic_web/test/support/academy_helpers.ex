defmodule PrismaticWeb.AcademyHelpers do
  @moduledoc """
  Academy-specific test helpers and utilities.

  Provides reusable functions for testing Academy components, LiveViews,
  and integration scenarios with consistent patterns and comprehensive coverage.

  Following NO MERCY doctrine - complete testing utilities with zero compromises.
  """

  import Plug.Conn
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  import ExUnit.Assertions

  alias PrismaticWeb.AcademyFixtures

  @endpoint PrismaticWeb.Endpoint

  # Component Testing Helpers

  @doc """
  Renders Academy component with default test configuration.
  """
  def render_academy_component(component, assigns \\ %{}) do
    default_assigns = %{
      topics: AcademyFixtures.topic_list_fixture(3),
      search_query: "",
      selected_filters: %{},
      pagination: %{},
      view_mode: "grid",
      interconnections: true,
      filter_options: AcademyFixtures.filter_options_fixture()
    }

    merged_assigns = Map.merge(default_assigns, assigns)
    render_component(component, merged_assigns)
  end

  @doc """
  Asserts that Academy component HTML contains expected structure.
  """
  def assert_academy_component_structure(html, component_type) do
    case component_type do
      :topic_grid ->
        assert html =~ "academy-topic-grid"
        assert html =~ "data-view-mode"

      :topic_card ->
        assert html =~ "bg-white/[0.03] rounded-lg shadow"
        assert html =~ "Start Learning"

      :topic_filters ->
        assert html =~ "academy-filters"
        assert html =~ "Search topics"

      _ ->
        flunk("Unknown Academy component type: #{component_type}")
    end
  end

  @doc """
  Asserts that difficulty badges are rendered correctly.
  """
  def assert_difficulty_badges(html, expected_difficulties) when is_list(expected_difficulties) do
    expected_difficulties
    |> Enum.each(fn difficulty ->
      assert_difficulty_badge(html, difficulty)
    end)
  end

  def assert_difficulty_badge(html, difficulty) do
    case difficulty do
      :beginner ->
        assert html =~ "bg-green-500/10 text-green-300"
        assert html =~ "Beginner"

      :intermediate ->
        assert html =~ "bg-yellow-500/10 text-yellow-300"
        assert html =~ "Intermediate"

      :advanced ->
        assert html =~ "bg-red-500/10 text-red-300"
        assert html =~ "Advanced"

      _ ->
        assert html =~ "bg-gray-500/10 text-gray-300"
        assert html =~ String.capitalize(to_string(difficulty))
    end
  end

  @doc """
  Asserts that category badges are rendered correctly.
  """
  def assert_category_badges(html, expected_categories) when is_list(expected_categories) do
    expected_categories
    |> Enum.each(fn category ->
      assert_category_badge(html, category)
    end)
  end

  def assert_category_badge(html, category) do
    case category do
      :osint ->
        assert html =~ "bg-purple-500/10 text-purple-300"
        assert html =~ "OSINT"

      :security ->
        assert html =~ "bg-red-500/10 text-red-300"
        assert html =~ "Security"

      :engineering ->
        assert html =~ "bg-blue-500/10 text-blue-300"
        assert html =~ "Engineering"

      :ai ->
        assert html =~ "bg-indigo-500/10 text-indigo-300"
        assert html =~ "AI &amp; ML"

      :compliance ->
        assert html =~ "bg-green-500/10 text-green-300"
        assert html =~ "Compliance"

      :formal_methods ->
        assert html =~ "bg-orange-500/10 text-orange-300"
        assert html =~ "Formal Methods"

      _ ->
        assert html =~ "bg-gray-500/10 text-gray-300"
    end
  end

  @doc """
  Asserts that search highlighting is applied correctly.
  """
  def assert_search_highlighting(html, search_query) do
    if search_query != "" do
      assert html =~ "bg-yellow-400/30 text-yellow-200"
      assert html =~ search_query
    else
      refute html =~ "bg-yellow-400/30 text-yellow-200"
    end
  end

  @doc """
  Asserts that interconnection elements are present when enabled.
  """
  def assert_interconnections(html, interconnections_enabled) do
    if interconnections_enabled do
      assert html =~ "Connected Learning"
      assert html =~ "x-show=\"showInterconnections\""
    else
      refute html =~ "Connected Learning"
    end
  end

  @doc """
  Asserts that user progress is displayed correctly.
  """
  def assert_user_progress(html, progress_map) when is_map(progress_map) do
    progress_map
    |> Enum.each(fn {_topic_slug, progress} ->
      percentage = round(progress * 100)
      assert html =~ "#{percentage}%"
      assert html =~ "width: #{percentage}%"
    end)
  end

  # LiveView Testing Helpers

  @doc """
  Sets up Academy LiveView with test data and returns connected view.
  """
  def setup_academy_live(conn, path, options \\ []) do
    # Set up any required test data
    setup_academy_test_data(options)

    # Connect to LiveView
    case Phoenix.LiveViewTest.live(conn, path) do
      {:ok, view, html} ->
        {:ok, view, html}

      {:error, reason} ->
        flunk("Failed to connect to Academy LiveView at #{path}: #{inspect(reason)}")
    end
  end

  @doc """
  Waits for Academy LiveView async operations to complete.
  """
  def wait_for_academy_content(view, timeout \\ 5000) do
    receive do
      {^view, :content_loaded} ->
        render(view)
    after
      timeout ->
        flunk("Academy content did not load within #{timeout}ms")
    end
  end

  @doc """
  Simulates Academy user interactions for testing.
  """
  def simulate_academy_interaction(view, interaction) do
    case interaction do
      {:search, query} ->
        view
        |> element("form[phx-change='search']")
        |> render_change(%{"search" => %{"query" => query}})

      {:filter_category, category} ->
        view
        |> element("select[name='category']")
        |> render_change(%{"category" => category})

      {:filter_difficulty, difficulty} ->
        view
        |> element("select[name='difficulty']")
        |> render_change(%{"difficulty" => difficulty})

      {:change_view_mode, mode} ->
        view
        |> element("button[phx-click='change_view_mode'][phx-value-mode='#{mode}']")
        |> render_click()

      {:toggle_filters} ->
        view
        |> element("button[phx-click='toggle_filters']")
        |> render_click()

      {:start_session} ->
        view
        |> element("button[phx-click='start_session']")
        |> render_click()

      {:switch_tab, tab} ->
        view
        |> element("button", tab)
        |> render_click()

      {:change_level, level} ->
        view
        |> element("select[name='level']")
        |> render_change(%{"level" => level})

      {:change_format, format} ->
        view
        |> element("select[name='format']")
        |> render_change(%{"format" => format})

      _ ->
        flunk("Unknown Academy interaction: #{inspect(interaction)}")
    end
  end

  @doc """
  Asserts Academy LiveView state changes correctly.
  """
  def assert_academy_state(view, expected_state) do
    case expected_state do
      {:search_results, count} ->
        html = render(view)
        # Count topic cards or list items
        card_count = count_html_occurrences(html, "Start Learning")
        assert card_count == count, "Expected #{count} search results, got #{card_count}"

      {:active_filters, _filter_count} ->
        html = render(view)
        assert html =~ "Active filters:"
        # Could check for specific filter count display

      {:session_active} ->
        html = render(view)
        assert html =~ "Session Active" || html =~ "Session started"

      {:loading_content} ->
        html = render(view)
        assert html =~ "Generating" || html =~ "Loading"

      {:content_loaded} ->
        html = render(view)
        refute html =~ "Generating"
        refute html =~ "Loading"
        assert html =~ "words"  # Content metadata

      _ ->
        flunk("Unknown Academy state assertion: #{inspect(expected_state)}")
    end
  end

  @doc """
  Tests Academy component responsiveness across different viewports.
  """
  def test_academy_responsive_design(html) do
    # Check for responsive grid classes
    assert html =~ "grid-cols-1"  # mobile
    assert html =~ "md:grid-cols-" || html =~ "lg:grid-cols-"  # tablet/desktop

    # Check for responsive text sizes
    assert html =~ "text-sm" || html =~ "text-base" || html =~ "text-lg"

    # Check for responsive spacing
    assert html =~ "gap-" || html =~ "space-"
    assert html =~ "p-" || html =~ "px-" || html =~ "py-"
  end

  @doc """
  Tests Academy component accessibility features.
  """
  def test_academy_accessibility(html) do
    # Check for ARIA labels
    assert html =~ "aria-label" || html =~ "aria-labelledby"

    # Check for semantic navigation
    assert html =~ "<nav" || html =~ "role=\"navigation\""

    # Check for proper heading structure
    assert html =~ "<h1" || html =~ "<h2" || html =~ "<h3"

    # Check for form labels
    if html =~ "<input" || html =~ "<select" do
      assert html =~ "<label"
    end
  end

  @doc """
  Measures Academy component render performance.
  """
  def measure_academy_render_time(component, assigns) do
    start_time = System.monotonic_time(:millisecond)
    _html = render_component(component, assigns)
    end_time = System.monotonic_time(:millisecond)

    render_time = end_time - start_time
    assert render_time < 100, "Academy component render took #{render_time}ms, expected < 100ms"

    render_time
  end

  # Integration Testing Helpers

  @doc """
  Sets up Academy integration test scenario.
  """
  def setup_integration_scenario(scenario_type) do
    case scenario_type do
      :multi_topic_search ->
        topics = AcademyFixtures.topic_list_fixture(10)
        filters = %{search: "osint", category: "all", difficulty: "all"}
        %{topics: topics, filters: filters}

      :filtered_topic_display ->
        topics = [
          AcademyFixtures.topic_with_difficulty(:beginner),
          AcademyFixtures.topic_with_difficulty(:intermediate),
          AcademyFixtures.topic_with_difficulty(:advanced)
        ]

        filters = %{difficulty: "intermediate"}
        %{topics: topics, filters: filters}

      :interconnected_learning ->
        topic = AcademyFixtures.topic_with_interconnections()
        %{topic: topic, interconnections: topic.interconnections}

      :user_progress_tracking ->
        topics = AcademyFixtures.topic_list_fixture(5)
        progress = AcademyFixtures.user_progress_fixture(Enum.map(topics, & &1.slug))
        %{topics: topics, progress: progress}

      _ ->
        flunk("Unknown integration scenario: #{scenario_type}")
    end
  end

  @doc """
  Validates Academy end-to-end workflow.
  """
  def validate_academy_workflow(conn, workflow_steps) do
    workflow_steps
    |> Enum.reduce({conn, nil}, fn step, {current_conn, current_view} ->
      case step do
        {:visit, path} ->
          {:ok, view, _html} = live(current_conn, path)
          {current_conn, view}

        {:interact, interaction} ->
          case current_view do
            nil -> flunk("No active LiveView for interaction")
            view -> {current_conn, simulate_academy_interaction(view, interaction)}
          end

        {:assert, assertion} ->
          case current_view do
            nil -> flunk("No active LiveView for assertion")
            view -> assert_academy_state(view, assertion)
          end

          {current_conn, current_view}

        _ ->
          flunk("Unknown workflow step: #{inspect(step)}")
      end
    end)
  end

  # Utility Functions

  defp setup_academy_test_data(options) do
    # Set up any required test data in the system
    # This could include seeding databases, starting processes, etc.
    # For now, we'll just validate options
    Keyword.validate!(options, [:topics, :cases, :sessions, :users])
  end

  defp count_html_occurrences(html, pattern) do
    html
    |> String.split(pattern)
    |> length()
    |> Kernel.-(1)
  end

  @doc """
  Creates a mock Academy API response for testing.
  """
  def mock_academy_api_response(endpoint, data \\ nil) do
    case endpoint do
      :get_interconnections ->
        data || AcademyFixtures.interconnection_data_fixture()

      :get_recommendations ->
        %{
          recommendations: [
            %{title: "OSINT Basics", slug: "osint-basics", type: "topic"},
            %{title: "Security Analysis", slug: "security-analysis", type: "topic"}
          ]
        }

      :dashboard_stats ->
        AcademyFixtures.dashboard_stats_fixture()

      _ ->
        %{success: true, data: data}
    end
  end

  @doc """
  Validates Academy component Alpine.js integration.
  """
  def assert_alpine_integration(html, expected_directives) do
    expected_directives
    |> Enum.each(fn directive ->
      case directive do
        :x_data ->
          assert html =~ ~r/x-data="[^"]+"/

        :x_show ->
          assert html =~ ~r/x-show="[^"]+"/

        :x_model ->
          assert html =~ ~r/x-model="[^"]+"/

        :x_init ->
          assert html =~ ~r/x-init="[^"]+"/

        {:x_transition, type} ->
          assert html =~ "x-transition:#{type}"

        {:mouse_events, events} when is_list(events) ->
          events
          |> Enum.each(fn event ->
            assert html =~ "@#{event}="
          end)

        _ ->
          flunk("Unknown Alpine.js directive: #{inspect(directive)}")
      end
    end)
  end

  @doc """
  Tests Academy component error states.
  """
  def test_academy_error_states(component, error_scenarios) do
    error_scenarios
    |> Enum.each(fn {scenario, expected_behavior} ->
      case scenario do
        :empty_topics ->
          html = render_component(component, %{topics: []})
          assert expected_behavior.(html)

        :missing_interconnections ->
          html = render_component(component, %{topics: [%{interconnections: nil}]})
          assert expected_behavior.(html)

        :invalid_progress ->
          html = render_component(component, %{user_progress: %{"invalid" => -1}})
          assert expected_behavior.(html)

        _ ->
          flunk("Unknown error scenario: #{scenario}")
      end
    end)
  end
end