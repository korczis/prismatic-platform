defmodule PrismaticWeb.UiComponentsLive do
  @moduledoc """
  UI Components v0.6.0 showcase page.

  Demonstrates the comprehensive component library with:
  - React components for modern web applications
  - Vue.js components for progressive integration
  - Web Components for framework-agnostic usage
  - Intelligence dashboard specialized components
  - Charts, tables, forms, and navigation elements
  - Theming system with dark/light mode support
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "UI Components v0.6.0")
      |> assign(:frameworks, build_frameworks())
      |> assign(:selected_framework, "react")
      |> assign(:component_categories, build_component_categories())
      |> assign(:selected_category, "charts")
      |> assign(:live_preview_data, build_preview_data())
      |> assign(:theme_options, build_theme_options())
      |> assign(:selected_theme, "dark")
      |> assign(:css_variables_example, css_variables_example())
      |> assign(:theme_provider_example, theme_provider_example())

    {:ok, socket}
  end

  @impl true
  def handle_event("select_framework", %{"framework" => framework}, socket) do
    {:noreply, assign(socket, :selected_framework, framework)}
  end

  @impl true
  def handle_event("select_category", %{"category" => category}, socket) do
    {:noreply, assign(socket, :selected_category, category)}
  end

  @impl true
  def handle_event("select_theme", %{"theme" => theme}, socket) do
    {:noreply, assign(socket, :selected_theme, theme)}
  end

  @impl true
  def handle_event("copy_code", %{"code" => _code}, socket) do
    {:noreply, put_flash(socket, :info, "Code copied to clipboard!")}
  end

  @impl true
  def handle_event("download_package", %{"framework" => framework}, socket) do
    case framework do
      "react" ->
        {:noreply, redirect(socket, external: "https://www.npmjs.com/package/@prismatic/react-components")}

      "vue" ->
        {:noreply, redirect(socket, external: "https://www.npmjs.com/package/@prismatic/vue-components")}

      "web-components" ->
        {:noreply, redirect(socket, external: "https://www.npmjs.com/package/@prismatic/web-components")}

      _ ->
        {:noreply, put_flash(socket, :info, "Package download coming soon!")}
    end
  end

  @impl true
  def handle_event("try_storybook", _params, socket) do
    {:noreply, redirect(socket, external: "https://storybook.prismatic.dev")}
  end

  # Private functions

  defp build_frameworks do
    [
      %{
        id: "react",
        name: "React",
        description: "Modern React components with TypeScript support",
        package: "@prismatic/react-components",
        version: "0.6.0",
        size: "245KB",
        icon: "hero-squares-2x2",
        color: "blue",
        features: ["TypeScript", "Hooks", "Server Components", "Next.js Ready"]
      },
      %{
        id: "vue",
        name: "Vue.js",
        description: "Composition API components for Vue 3+",
        package: "@prismatic/vue-components",
        version: "0.6.0",
        size: "198KB",
        icon: "hero-cube-transparent",
        color: "green",
        features: ["Composition API", "TypeScript", "Nuxt Ready", "Auto-import"]
      },
      %{
        id: "web-components",
        name: "Web Components",
        description: "Framework-agnostic custom elements",
        package: "@prismatic/web-components",
        version: "0.6.0",
        size: "156KB",
        icon: "hero-puzzle-piece",
        color: "purple",
        features: ["Custom Elements", "Shadow DOM", "Framework Agnostic", "SSR Compatible"]
      }
    ]
  end

  defp build_component_categories do
    [
      %{
        id: "charts",
        name: "Charts & Visualizations",
        description: "Interactive data visualization components",
        components: [
          %{name: "LineChart", description: "Time-series data visualization"},
          %{name: "BarChart", description: "Categorical data comparison"},
          %{name: "PieChart", description: "Proportional data display"},
          %{name: "HeatMap", description: "Matrix data visualization"},
          %{name: "NetworkGraph", description: "Relationship mapping"},
          %{name: "TreeMap", description: "Hierarchical data display"}
        ],
        icon: "hero-chart-bar",
        color: "blue"
      },
      %{
        id: "tables",
        name: "Data Tables",
        description: "Advanced data grid components",
        components: [
          %{name: "DataTable", description: "Sortable, filterable data grid"},
          %{name: "VirtualTable", description: "High-performance large datasets"},
          %{name: "EditableTable", description: "Inline editing capabilities"},
          %{name: "ExportTable", description: "CSV/Excel export functionality"},
          %{name: "GroupedTable", description: "Row grouping and aggregation"},
          %{name: "RealtimeTable", description: "Live data updates"}
        ],
        icon: "hero-table-cells",
        color: "green"
      },
      %{
        id: "forms",
        name: "Forms & Inputs",
        description: "Comprehensive form components",
        components: [
          %{name: "SmartForm", description: "Auto-validating form builder"},
          %{name: "SearchInput", description: "Intelligent search with suggestions"},
          %{name: "DateRangePicker", description: "Date and time selection"},
          %{name: "MultiSelect", description: "Multiple option selection"},
          %{name: "FileUpload", description: "Drag & drop file handling"},
          %{name: "FormWizard", description: "Multi-step form navigation"}
        ],
        icon: "hero-document-text",
        color: "amber"
      },
      %{
        id: "navigation",
        name: "Navigation",
        description: "Navigation and layout components",
        components: [
          %{name: "Sidebar", description: "Collapsible navigation sidebar"},
          %{name: "Breadcrumbs", description: "Hierarchical navigation"},
          %{name: "TabView", description: "Tabbed content organization"},
          %{name: "Pagination", description: "Large dataset navigation"},
          %{name: "MenuBar", description: "Horizontal navigation menu"},
          %{name: "CommandPalette", description: "Keyboard-driven actions"}
        ],
        icon: "hero-bars-3",
        color: "purple"
      },
      %{
        id: "intelligence",
        name: "Intelligence Widgets",
        description: "Specialized intelligence dashboard components",
        components: [
          %{name: "ThreatIndicator", description: "Security threat visualization"},
          %{name: "RiskScore", description: "Risk assessment display"},
          %{name: "EntityProfile", description: "Comprehensive entity overview"},
          %{name: "TimelineView", description: "Event chronology display"},
          %{name: "GeospatialMap", description: "Location-based intelligence"},
          %{name: "NetworkDiagram", description: "Relationship network display"}
        ],
        icon: "hero-eye",
        color: "red"
      }
    ]
  end

  defp build_preview_data do
    %{
      "charts" => %{
        "react" => """
        import { LineChart, BarChart } from '@prismatic/react-components';

        function DashboardCharts() {
          const timeSeriesData = [
            { date: '2024-01', value: 120, category: 'incidents' },
            { date: '2024-02', value: 98, category: 'incidents' },
            { date: '2024-03', value: 145, category: 'incidents' }
          ];

          return (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-6">
              <LineChart
                data={timeSeriesData}
                xAxis="date"
                yAxis="value"
                theme="dark"
                interactive={true}
                animations={true}
              />

              <BarChart
                data={timeSeriesData}
                xAxis="date"
                yAxis="value"
                color="emerald"
                showTooltip={true}
              />
            </div>
          );
        }
        """,
        "vue" => """
        <template>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-6">
            <PrismaticLineChart
              :data="timeSeriesData"
              x-axis="date"
              y-axis="value"
              theme="dark"
              :interactive="true"
              :animations="true"
            />

            <PrismaticBarChart
              :data="timeSeriesData"
              x-axis="date"
              y-axis="value"
              color="emerald"
              :show-tooltip="true"
            />
          </div>
        </template>

        <script setup>
        import { PrismaticLineChart, PrismaticBarChart } from '@prismatic/vue-components';

        const timeSeriesData = ref([
          { date: '2024-01', value: 120, category: 'incidents' },
          { date: '2024-02', value: 98, category: 'incidents' },
          { date: '2024-03', value: 145, category: 'incidents' }
        ]);
        </script>
        """,
        "web-components" => """
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-6">
          <prismatic-line-chart
            data='[{"date":"2024-01","value":120},{"date":"2024-02","value":98}]'
            x-axis="date"
            y-axis="value"
            theme="dark"
            interactive="true"
            animations="true">
          </prismatic-line-chart>

          <prismatic-bar-chart
            data='[{"date":"2024-01","value":120},{"date":"2024-02","value":98}]'
            x-axis="date"
            y-axis="value"
            color="emerald"
            show-tooltip="true">
          </prismatic-bar-chart>
        </div>

        <script type="module">
        import '@prismatic/web-components';
        </script>
        """
      },
      "tables" => %{
        "react" => """
        import { DataTable, VirtualTable } from '@prismatic/react-components';

        function IntelligenceTable() {
          const columns = [
            { key: 'entity', title: 'Entity', sortable: true, filterable: true },
            { key: 'riskScore', title: 'Risk Score', type: 'numeric' },
            { key: 'lastSeen', title: 'Last Seen', type: 'date' },
            { key: 'sources', title: 'Sources', type: 'array' }
          ];

          const data = [
            { entity: 'Company A', riskScore: 75, lastSeen: '2024-03-15', sources: ['osint', 'financial'] },
            { entity: 'Individual B', riskScore: 42, lastSeen: '2024-03-14', sources: ['social'] }
          ];

          return (
            <DataTable
              columns={columns}
              data={data}
              pagination={true}
              export={true}
              realtime={true}
              theme="dark"
              onRowClick={(row) => navigate(`/entity/\${row.entity}`)}
            />
          );
        }
        """,
        "vue" => """
        <template>
          <PrismaticDataTable
            :columns="columns"
            :data="data"
            :pagination="true"
            :export="true"
            :realtime="true"
            theme="dark"
            @row-click="navigateToEntity"
          />
        </template>

        <script setup>
        const columns = [
          { key: 'entity', title: 'Entity', sortable: true, filterable: true },
          { key: 'riskScore', title: 'Risk Score', type: 'numeric' },
          { key: 'lastSeen', title: 'Last Seen', type: 'date' }
        ];

        const data = ref([
          { entity: 'Company A', riskScore: 75, lastSeen: '2024-03-15' }
        ]);

        function navigateToEntity(row) {
          router.push(`/entity/\${row.entity}`);
        }
        </script>
        """,
        "web-components" => """
        <prismatic-data-table
          columns='[{"key":"entity","title":"Entity","sortable":true}]'
          data='[{"entity":"Company A","riskScore":75}]'
          pagination="true"
          export="true"
          realtime="true"
          theme="dark">
        </prismatic-data-table>

        <script>
        document.querySelector('prismatic-data-table')
          .addEventListener('row-click', (event) => {
            const { row } = event.detail;
            window.location = `/entity/\${row.entity}`;
          });
        </script>
        """
      }
    }
  end

  defp build_theme_options do
    [
      %{id: "dark", name: "Dark Theme", primary: "#3B82F6", background: "#0F172A"},
      %{id: "light", name: "Light Theme", primary: "#3B82F6", background: "#FFFFFF"},
      %{id: "emerald", name: "Emerald Theme", primary: "#10B981", background: "#0F172A"},
      %{id: "purple", name: "Purple Theme", primary: "#8B5CF6", background: "#0F172A"},
      %{id: "amber", name: "Amber Theme", primary: "#F59E0B", background: "#0F172A"}
    ]
  end

  defp css_variables_example do
    ":root {\n  --primary-color: #3B82F6;\n  --background-color: #0F172A;\n  --text-color: #F8FAFC;\n  --border-color: #334155;\n  --accent-color: #10B981;\n}"
  end

  defp theme_provider_example do
    "import { ThemeProvider } from '@prismatic/react-components';\n\n&lt;ThemeProvider theme=\"dark\"&gt;\n  &lt;LineChart theme=\"dark\" /&gt;\n  &lt;DataTable theme=\"dark\" /&gt;\n&lt;/ThemeProvider&gt;"
  end
end
