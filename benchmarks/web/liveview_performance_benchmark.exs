# LiveView & Web Performance Benchmark
#
# Benchmarks Phoenix LiveView rendering, real-time updates, and web performance:
# - Initial mount/render performance
# - Update/patch efficiency
# - PubSub broadcast latency
# - Component rendering
# - Form handling
# - Real-time dashboard updates
#
# Run with: mix run benchmarks/web/liveview_performance_benchmark.exs
#
# Performance Targets:
# - Initial mount: <50ms
# - Render cycle: <10ms
# - Update patch: <5ms
# - PubSub broadcast: <2ms
# - Component render: <3ms
# - Dashboard update: <100ms (full refresh)

Code.require_file("../helpers/data_generator.ex", __DIR__)

alias Benchmarks.Helpers.DataGenerator

# Benchmark configuration
config = %{
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmarks/results/liveview_performance.html"}
  ],
  print: %{
    benchmarking: true,
    configuration: true,
    fast_warning: false
  }
}

IO.puts("""
╔════════════════════════════════════════════════════════════════════════════╗
║                                                                            ║
║  LIVEVIEW & WEB PERFORMANCE BENCHMARK                                      ║
║  Real-Time Web Application Performance Testing                             ║
║                                                                            ║
╚════════════════════════════════════════════════════════════════════════════╝
""")

# Generate test data for dashboards
dashboard_metrics = %{
  total_investigations: 150,
  active_cases: 42,
  pending_tasks: 23,
  agents_online: 8,
  avg_response_time: 45.2,
  success_rate: 94.5
}

investigation_list = DataGenerator.generate_entity_batch(50, size: :medium, type: :investigation)
case_list = DataGenerator.generate_entity_batch(25, size: :small, type: :case)

# Helper to safely run operations
safe_run = fn fun ->
  try do
    fun.()
  rescue
    error ->
      IO.puts("⚠️  Operation failed: #{inspect(error)}")
      {:error, error}
  end
end

# Ensure web application is started
safe_run.(fn ->
  Application.ensure_all_started(:prismatic_web)
end)

Benchee.run(
  %{
    # ===== LIVEVIEW MOUNT & RENDER =====
    "[LiveView] Mount - Dashboard Page" => fn ->
      safe_run.(fn ->
        # Simulate initial LiveView mount
        socket = %Phoenix.LiveView.Socket{
          assigns: %{
            current_user: %{id: "bench_user", role: :admin},
            page_title: "Dashboard"
          }
        }

        # Mount handler would populate assigns
        socket
        |> Phoenix.LiveView.assign(:metrics, dashboard_metrics)
        |> Phoenix.LiveView.assign(:cases, case_list)
      end)
    end,
    "[LiveView] Render - Small Template (10 elements)" => fn ->
      safe_run.(fn ->
        # Simulate rendering small component
        Phoenix.HTML.Tag.content_tag(:div, class: "dashboard") do
          Enum.map(1..10, fn i ->
            Phoenix.HTML.Tag.content_tag(:span, "Item #{i}")
          end)
        end
      end)
    end,
    "[LiveView] Render - Medium Template (50 elements)" => fn ->
      safe_run.(fn ->
        Phoenix.HTML.Tag.content_tag(:div, class: "list") do
          Enum.map(investigation_list, fn inv ->
            Phoenix.HTML.Tag.content_tag(:div, class: "item") do
              [
                Phoenix.HTML.Tag.content_tag(:h3, inv.name),
                Phoenix.HTML.Tag.content_tag(:p, inv.email)
              ]
            end
          end)
        end
      end)
    end,
    "[LiveView] Render - Large Template (200 elements)" => fn ->
      safe_run.(fn ->
        large_list = DataGenerator.generate_entity_batch(200, size: :small)

        Phoenix.HTML.Tag.content_tag(:div, class: "large-list") do
          Enum.map(large_list, fn item ->
            Phoenix.HTML.Tag.content_tag(:div, class: "row") do
              Phoenix.HTML.Tag.content_tag(:span, item.name)
            end
          end)
        end
      end)
    end,

    # ===== LIVEVIEW UPDATES =====
    "[LiveView] Update - Single Assign" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{count: 0}}
        Phoenix.LiveView.assign(socket, :count, 1)
      end)
    end,
    "[LiveView] Update - Multiple Assigns" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{}}

        socket
        |> Phoenix.LiveView.assign(:count, 1)
        |> Phoenix.LiveView.assign(:status, :active)
        |> Phoenix.LiveView.assign(:timestamp, DateTime.utc_now())
      end)
    end,
    "[LiveView] Update - Assign New (bulk update)" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{}}

        Phoenix.LiveView.assign_new(socket, :metrics, fn ->
          dashboard_metrics
        end)
      end)
    end,
    "[LiveView] Push Event - to Client" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{}}
        Phoenix.LiveView.push_event(socket, "notification", %{message: "Update complete"})
      end)
    end,

    # ===== PUBSUB BROADCASTS =====
    "[PubSub] Broadcast - Small Message" => fn ->
      safe_run.(fn ->
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "benchmark:updates",
          {:update, %{count: 1}}
        )
      end)
    end,
    "[PubSub] Broadcast - Medium Message" => fn ->
      safe_run.(fn ->
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "benchmark:updates",
          {:dashboard_update, dashboard_metrics}
        )
      end)
    end,
    "[PubSub] Broadcast - Large Message (50 records)" => fn ->
      safe_run.(fn ->
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "benchmark:updates",
          {:investigation_batch, investigation_list}
        )
      end)
    end,
    "[PubSub] Local Broadcast - Same Node" => fn ->
      safe_run.(fn ->
        Phoenix.PubSub.local_broadcast(
          PrismaticWeb.PubSub,
          "benchmark:local",
          {:local_update, %{node: node()}}
        )
      end)
    end,

    # ===== COMPONENT RENDERING =====
    "[Component] Render - Simple Stateless" => fn ->
      safe_run.(fn ->
        # Simulate simple component render
        Phoenix.HTML.Tag.content_tag(:div, class: "simple-component") do
          Phoenix.HTML.Tag.content_tag(:p, "Simple component content")
        end
      end)
    end,
    "[Component] Render - Complex with Props" => fn ->
      safe_run.(fn ->
        props = %{
          title: "Investigation Details",
          data: investigation_list |> Enum.take(5),
          status: :active,
          timestamp: DateTime.utc_now()
        }

        Phoenix.HTML.Tag.content_tag(:div, class: "complex-component") do
          [
            Phoenix.HTML.Tag.content_tag(:h2, props.title),
            Phoenix.HTML.Tag.content_tag(:div, class: "data") do
              Enum.map(props.data, fn item ->
                Phoenix.HTML.Tag.content_tag(:div, item.name)
              end)
            end
          ]
        end
      end)
    end,

    # ===== FORM HANDLING =====
    "[Form] Validate - Simple Form" => fn ->
      safe_run.(fn ->
        changeset = Ecto.Changeset.cast(
          {%{}, %{email: :string, name: :string}},
          %{email: "test@example.com", name: "Test User"},
          [:email, :name]
        )

        Ecto.Changeset.validate_required(changeset, [:email, :name])
      end)
    end,
    "[Form] Validate - Complex Form (10 fields)" => fn ->
      safe_run.(fn ->
        types = %{
          name: :string,
          email: :string,
          age: :integer,
          address: :string,
          city: :string,
          country: :string,
          phone: :string,
          occupation: :string,
          company: :string,
          notes: :string
        }

        params = %{
          name: "Test User",
          email: "test@example.com",
          age: 30,
          address: "123 Test St",
          city: "Test City",
          country: "Test Country",
          phone: "+1234567890",
          occupation: "Tester",
          company: "Test Corp",
          notes: "Benchmark test"
        }

        changeset = Ecto.Changeset.cast({%{}, types}, params, Map.keys(types))

        changeset
        |> Ecto.Changeset.validate_required([:name, :email])
        |> Ecto.Changeset.validate_format(:email, ~r/@/)
        |> Ecto.Changeset.validate_number(:age, greater_than: 0)
      end)
    end,

    # ===== REAL-TIME DASHBOARD UPDATES =====
    "[Dashboard] Full Refresh - All Metrics" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{}}

        socket
        |> Phoenix.LiveView.assign(:metrics, dashboard_metrics)
        |> Phoenix.LiveView.assign(:investigations, investigation_list)
        |> Phoenix.LiveView.assign(:cases, case_list)
        |> Phoenix.LiveView.assign(:last_updated, DateTime.utc_now())
      end)
    end,
    "[Dashboard] Partial Update - Single Metric" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{metrics: dashboard_metrics}}
        updated_metrics = Map.put(dashboard_metrics, :active_cases, 43)
        Phoenix.LiveView.assign(socket, :metrics, updated_metrics)
      end)
    end,
    "[Dashboard] Stream - Add Investigation" => fn ->
      safe_run.(fn ->
        socket = %Phoenix.LiveView.Socket{assigns: %{investigations: []}}
        new_investigation = DataGenerator.generate_entity(size: :medium, type: :investigation)

        Phoenix.LiveView.stream_insert(socket, :investigations, new_investigation, at: 0)
      end)
    end
  },
  config
)

IO.puts("""

╔════════════════════════════════════════════════════════════════════════════╗
║  LIVEVIEW & WEB PERFORMANCE BENCHMARK COMPLETE                             ║
╚════════════════════════════════════════════════════════════════════════════╝

Results saved to: benchmarks/results/liveview_performance.html

PERFORMANCE TARGETS:
- Initial Mount:         <50ms
- Render Cycle:          <10ms
- Update Patch:          <5ms
- PubSub Broadcast:      <2ms
- Component Render:      <3ms
- Dashboard Update:      <100ms (full)

KEY METRICS:
- Time to First Paint (TTFP)
- Time to Interactive (TTI)
- Update latency (P95, P99)
- Memory per connection
- Concurrent users supported

OPTIMIZATION OPPORTUNITIES:
- Use LiveView streams for large lists (>100 items)
- Implement virtual scrolling for very large datasets
- Cache frequently rendered components
- Batch PubSub updates (debounce rapid changes)
- Use temporary assigns for one-time data
- Optimize diff tracking with :id keys
═════════════════════════════════════════════════════════════════════════════
""")
