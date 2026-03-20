# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticUiComponents.CodeGenerator do
  @moduledoc """
  Code generation engine for creating React, Vue.js, and Web Components
  from component definitions stored in the registry.
  """

  use GenServer

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Generate a complete React component library.
  """
  def generate_react_library(components, output_path, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_react_library, components, output_path, options})
  end

  @doc """
  Generate a complete Vue.js component library.
  """
  def generate_vue_library(components, output_path, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_vue_library, components, output_path, options})
  end

  @doc """
  Generate a complete Web Components library.
  """
  def generate_web_components(components, output_path, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_web_components, components, output_path, options})
  end

  @doc """
  Generate a single component for a specific framework.
  """
  def generate_single_component(framework, component, output_path, options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_single, framework, component, output_path, options})
  end

  @doc """
  Generate TypeScript definitions for a component.
  """
  def generate_typescript_definitions(component) do
    generate_typescript_interface(component)
  end

  # Server Implementation

  @impl true
  def init([]) do
    :telemetry.execute([:prismatic_ui_components, :code_generator, :init], %{system_time: System.system_time()}, %{})
    {:ok, %{}}
  end

  @impl true
  def handle_call({:generate_react_library, components, output_path, options}, _from, state) do
    result = do_generate_react_library(components, output_path, options)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:generate_vue_library, components, output_path, options}, _from, state) do
    result = do_generate_vue_library(components, output_path, options)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:generate_web_components, components, output_path, options}, _from, state) do
    result = do_generate_web_components(components, output_path, options)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:generate_single, framework, component, output_path, options}, _from, state) do
    result = do_generate_single_component(framework, component, output_path, options)
    {:reply, result, state}
  end

  # Private Implementation Functions

  defp do_generate_react_library(components, output_path, options) do
    try do
      File.mkdir_p!(output_path)

      # Generate package.json
      package_json = generate_react_package_json(options)
      File.write!(Path.join(output_path, "package.json"), package_json)

      # Generate tsconfig.json
      tsconfig = generate_tsconfig()
      File.write!(Path.join(output_path, "tsconfig.json"), tsconfig)

      # Generate components
      src_path = Path.join(output_path, "src")
      File.mkdir_p!(src_path)

      components_path = Path.join(src_path, "components")
      File.mkdir_p!(components_path)

      # Generate individual components
      Enum.each(components, fn component ->
        component_code = generate_react_component(component)
        component_file = Path.join(components_path, "#{component.name}.tsx")
        File.write!(component_file, component_code)
      end)

      # Generate index file
      index_code = generate_react_index(components)
      File.write!(Path.join(src_path, "index.ts"), index_code)

      # Generate styles
      styles_code = generate_component_styles(components)
      File.write!(Path.join(src_path, "styles.css"), styles_code)

      # Generate README
      readme = generate_react_readme(components, options)
      File.write!(Path.join(output_path, "README.md"), readme)

      {:ok, output_path}
    rescue
      error -> {:error, error}
    end
  end

  defp do_generate_vue_library(components, output_path, options) do
    try do
      File.mkdir_p!(output_path)

      # Generate package.json
      package_json = generate_vue_package_json(options)
      File.write!(Path.join(output_path, "package.json"), package_json)

      # Generate components
      src_path = Path.join(output_path, "src")
      File.mkdir_p!(src_path)

      components_path = Path.join(src_path, "components")
      File.mkdir_p!(components_path)

      # Generate individual components
      Enum.each(components, fn component ->
        component_code = generate_vue_component(component)
        component_file = Path.join(components_path, "#{component.name}.vue")
        File.write!(component_file, component_code)
      end)

      # Generate index file
      index_code = generate_vue_index(components)
      File.write!(Path.join(src_path, "index.ts"), index_code)

      {:ok, output_path}
    rescue
      error -> {:error, error}
    end
  end

  defp do_generate_web_components(components, output_path, options) do
    try do
      File.mkdir_p!(output_path)

      # Generate package.json
      package_json = generate_web_package_json(options)
      File.write!(Path.join(output_path, "package.json"), package_json)

      # Generate components
      src_path = Path.join(output_path, "src")
      File.mkdir_p!(src_path)

      components_path = Path.join(src_path, "components")
      File.mkdir_p!(components_path)

      # Generate individual components
      Enum.each(components, fn component ->
        component_code = generate_web_component(component)
        component_file = Path.join(components_path, "#{kebab_case(component.name)}.ts")
        File.write!(component_file, component_code)
      end)

      # Generate index file
      index_code = generate_web_index(components)
      File.write!(Path.join(src_path, "index.ts"), index_code)

      {:ok, output_path}
    rescue
      error -> {:error, error}
    end
  end

  defp do_generate_single_component(framework, component, output_path, _options) do
    case framework do
      "react" ->
        code = generate_react_component(component)
        filename = "#{component.name}.tsx"
        {:ok, write_component_file(output_path, filename, code)}

      "vue" ->
        code = generate_vue_component(component)
        filename = "#{component.name}.vue"
        {:ok, write_component_file(output_path, filename, code)}

      "web" ->
        code = generate_web_component(component)
        filename = "#{kebab_case(component.name)}.ts"
        {:ok, write_component_file(output_path, filename, code)}

      _ ->
        {:error, "Unsupported framework: #{framework}"}
    end
  end

  defp write_component_file(output_path, filename, code) do
    File.mkdir_p!(output_path)
    file_path = Path.join(output_path, filename)
    File.write!(file_path, code)
    file_path
  end

  # React Code Generation

  defp generate_react_component(component) do
    props_interface = generate_props_interface(component)
    component_body = generate_react_component_body(component)

    """
    import React, { useState, useEffect, useMemo } from 'react';
    #{if component[:types], do: generate_type_imports(component), else: ""}

    #{props_interface}

    /**
     * #{component.description}
     *
     * @category #{component.category}
     */
    export const #{component.name}: React.FC<#{component.name}Props> = ({
    #{generate_props_destructuring(component)}
    }) => {
    #{component_body}
    };

    #{component.name}.displayName = '#{component.name}';

    export default #{component.name};
    """
  end

  defp generate_props_interface(component) do
    props = Map.get(component, :props, %{})

    prop_definitions =
      props
      |> Enum.map(fn {name, prop_def} ->
        required = if Map.get(prop_def, :required, false), do: "", else: "?"
        prop_type = convert_type_to_typescript(prop_def.type)
        description = Map.get(prop_def, :description, "")

        comment = if description != "", do: "  /** #{description} */\n", else: ""
        "#{comment}  #{name}#{required}: #{prop_type};"
      end)
      |> Enum.join("\n")

    """
    export interface #{component.name}Props {
    #{prop_definitions}
    }
    """
  end

  defp generate_react_component_body(component) do
    case component.name do
      "SecurityRatingCard" -> security_rating_card_body()
      "IntelligenceGrid" -> intelligence_grid_body()
      "RiskHeatmap" -> risk_heatmap_body()
      "NetworkGraph" -> network_graph_body()
      _ -> default_component_body(component)
    end
  end

  defp security_rating_card_body do
    """
      const [expanded, setExpanded] = useState<string[]>([]);

      const toggleFactor = (factorId: string) => {
        setExpanded(prev =>
          prev.includes(factorId)
            ? prev.filter(id => id !== factorId)
            : [...prev, factorId]
        );
      };

      const gradeColors = {
        'A': 'text-green-500 bg-green-50 border-green-200',
        'B': 'text-blue-500 bg-blue-50 border-blue-200',
        'C': 'text-yellow-500 bg-yellow-50 border-yellow-200',
        'D': 'text-orange-500 bg-orange-50 border-orange-200',
        'F': 'text-red-500 bg-red-50 border-red-200'
      };

      if (loading) {
        return (
          <div className="security-rating-card animate-pulse">
            <div className="h-32 bg-gray-200 rounded"></div>
          </div>
        );
      }

      return (
        <div className="security-rating-card bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-6 shadow-lg">
          <div className="flex items-center justify-between mb-6">
            <div>
              <h3 className="text-lg font-semibold text-gray-900 dark:text-white">Security Rating</h3>
              <p className="text-sm text-gray-600 dark:text-gray-400">{domain}</p>
            </div>
            {rating && (
              <div className="text-right">
                <div className="flex items-center space-x-2">
                  <span className={`inline-flex items-center px-3 py-1 rounded-full text-2xl font-bold ${gradeColors[rating.grade as keyof typeof gradeColors]}`}>
                    {rating.grade}
                  </span>
                  <div className="text-right">
                    <div className="text-2xl font-bold text-gray-900 dark:text-white">{rating.score}</div>
                    <div className="text-xs text-gray-500">/ 900</div>
                  </div>
                </div>
                {rating.confidence && (
                  <div className="mt-2 text-xs text-gray-500">
                    {Math.round(rating.confidence * 100)}% confidence
                  </div>
                )}
              </div>
            )}
          </div>

          {rating && showDetails && rating.factors && (
            <div className="space-y-3">
              <h4 className="font-medium text-gray-900 dark:text-white">Risk Factors</h4>
              {rating.factors.map((factor) => (
                <div key={factor.id}>
                  <div
                    className="security-factor cursor-pointer"
                    onClick={() => {
                      toggleFactor(factor.id);
                      onDrillDown?.(factor);
                    }}
                  >
                    <div className="flex items-center space-x-3">
                      <span className={`inline-flex items-center px-2 py-1 rounded-full text-xs font-medium severity-${factor.severity}`}>
                        {factor.severity}
                      </span>
                      <span className="text-sm font-medium">{factor.category}</span>
                    </div>
                    <span className="text-sm text-gray-600">Impact: {factor.impact}%</span>
                  </div>
                  {expanded.includes(factor.id) && (
                    <div className="ml-6 p-3 text-sm text-gray-600 bg-gray-50 rounded-lg">
                      {factor.description}
                    </div>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>
      );
    """
  end

  defp intelligence_grid_body do
    """
      const [sortField, setSortField] = useState<string>('');
      const [sortDirection, setSortDirection] = useState<'asc' | 'desc'>('asc');
      const [currentPage, setCurrentPage] = useState(1);

      const sortedData = useMemo(() => {
        if (!sortField) return data || [];

        return [...(data || [])].sort((a, b) => {
          const aVal = a[sortField as keyof typeof a];
          const bVal = b[sortField as keyof typeof b];

          if (sortDirection === 'asc') {
            return aVal > bVal ? 1 : -1;
          } else {
            return aVal < bVal ? 1 : -1;
          }
        });
      }, [data, sortField, sortDirection]);

      const handleSort = (field: string) => {
        if (sortField === field) {
          setSortDirection(sortDirection === 'asc' ? 'desc' : 'asc');
        } else {
          setSortField(field);
          setSortDirection('asc');
        }
      };

      const typeIcons: Record<string, string> = {
        'ip': '🌐',
        'domain': '🏠',
        'hash': '🔒',
        'email': '📧'
      };

      return (
        <div className="intelligence-grid bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 shadow-lg overflow-hidden">
          <div className="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <div className="flex items-center justify-between">
              <h3 className="text-lg font-semibold text-gray-900 dark:text-white">Intelligence Feed</h3>
              <button
                onClick={() => onExport?.()}
                className="text-sm bg-blue-600 text-white px-3 py-1 rounded-md hover:bg-blue-700 transition-colors"
              >
                Export
              </button>
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full">
              <thead className="bg-gray-50 dark:bg-gray-700">
                <tr>
                  {columns?.map((column) => (
                    <th
                      key={column.key}
                      className="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider cursor-pointer hover:text-gray-700"
                      onClick={() => column.sortable && handleSort(column.key)}
                    >
                      {column.title}
                      {column.sortable && sortField === column.key && (
                        <span className="ml-1">{sortDirection === 'asc' ? '↑' : '↓'}</span>
                      )}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                {sortedData.map((row, index) => (
                  <tr
                    key={row.id || index}
                    className="intelligence-row hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer"
                    onClick={() => onRowClick?.(row)}
                  >
                    {columns?.map((column) => (
                      <td key={column.key} className="px-6 py-4 whitespace-nowrap">
                        {column.render ? column.render(row[column.key], row) : (
                          <div className="text-sm text-gray-900 dark:text-white">
                            {String(row[column.key] || '')}
                          </div>
                        )}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      );
    """
  end

  defp risk_heatmap_body do
    """
      const handleCellClick = (cell: any) => {
        onCellClick?.(cell);
      };

      return (
        <div className="risk-heatmap bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-6 shadow-lg">
          <h3 className="text-lg font-semibold text-gray-900 dark:text-white mb-6">Risk Heatmap</h3>

          <div className="risk-heatmap-grid grid gap-1" style={{gridTemplateColumns: 'repeat(auto-fit, minmax(60px, 1fr))'}}>
            {data?.map((item, index) => {
              const intensity = item.value;
              const colorClass = intensity >= 70 ? 'bg-red-500' : intensity >= 40 ? 'bg-yellow-500' : 'bg-green-500';
              const opacity = Math.max(0.3, intensity / 100);

              return (
                <div
                  key={index}
                  className={`risk-cell ${colorClass} group cursor-pointer relative`}
                  style={{ opacity }}
                  onClick={() => handleCellClick(item)}
                >
                  <span className="text-white text-sm font-medium">{item.count || 0}</span>
                  {interactive && (
                    <div className="risk-cell-tooltip">
                      <div className="font-medium">{item.x} - {item.y}</div>
                      <div>Risk Score: {item.value}/100</div>
                      <div>Count: {item.count || 0}</div>
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        </div>
      );
    """
  end

  defp network_graph_body do
    """
      return (
        <div className="network-graph bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-6 shadow-lg">
          <div className="flex items-center justify-between mb-6">
            <h3 className="text-lg font-semibold text-gray-900 dark:text-white">Network Graph</h3>
            <div className="text-sm text-gray-600 dark:text-gray-400">
              {data?.nodes?.length || 0} nodes, {data?.links?.length || 0} links
            </div>
          </div>

          <div className="network-graph-container bg-gray-50 dark:bg-gray-900 rounded-lg" style={{height: `${height}px`}}>
            <svg width={width} height={height} className="w-full h-full">
              {/* Network visualization would be implemented here with D3.js */}
              <text x={width/2} y={height/2} textAnchor="middle" className="text-gray-500">
                Network Graph Visualization
              </text>
            </svg>
          </div>
        </div>
      );
    """
  end

  defp default_component_body(component) do
    """
      return (
        <div className="prismatic-component-card">
          <div className="prismatic-component-header">
            <h3 className="prismatic-component-title">#{component.name}</h3>
            <p className="prismatic-component-subtitle">#{component.description}</p>
          </div>
          <div className="p-6">
            {/* Component implementation goes here */}
          </div>
        </div>
      );
    """
  end

  # Vue.js Code Generation

  defp generate_vue_component(component) do
    """
    <template>
      <div class="prismatic-component-card">
        <div class="prismatic-component-header">
          <h3 class="prismatic-component-title">#{component.name}</h3>
          <p class="prismatic-component-subtitle">#{component.description}</p>
        </div>
        <div class="p-6">
          <!-- Component implementation goes here -->
        </div>
      </div>
    </template>

    <script setup lang="ts">
    import { ref, computed, watch } from 'vue';
    #{generate_vue_props(component)}

    // Component logic here
    </script>

    <style scoped>
    #{generate_component_scoped_styles(component)}
    </style>
    """
  end

  defp generate_vue_props(component) do
    props = Map.get(component, :props, %{})

    if Enum.empty?(props) do
      ""
    else
      """

      interface Props {
      #{Enum.map_join(props, "\n", fn {name, prop_def} ->
        required = if Map.get(prop_def, :required, false), do: "", else: "?"
        prop_type = convert_type_to_typescript(prop_def.type)
        "  #{name}#{required}: #{prop_type};"
      end)}
      }

      const props = defineProps<Props>();
      """
    end
  end

  # Web Components Code Generation

  defp generate_web_component(component) do
    """
    import { LitElement, html, css } from 'lit';
    import { customElement, property, state } from 'lit/decorators.js';
    #{if component[:types], do: generate_type_imports(component), else: ""}

    /**
     * #{component.description}
     *
     * @category #{component.category}
     */
    @customElement('prismatic-#{kebab_case(component.name)}')
    export class Prismatic#{component.name} extends LitElement {
    #{generate_web_component_properties(component)}

      static styles = css`
    #{generate_component_scoped_styles(component)}
      `;

      render() {
        return html`
          <div class="prismatic-component-card">
            <div class="prismatic-component-header">
              <h3 class="prismatic-component-title">#{component.name}</h3>
              <p class="prismatic-component-subtitle">#{component.description}</p>
            </div>
            <div class="p-6">
              <!-- Component implementation goes here -->
            </div>
          </div>
        `;
      }
    #{generate_web_component_methods(component)}
    }

    declare global {
      interface HTMLElementTagNameMap {
        'prismatic-#{kebab_case(component.name)}': Prismatic#{component.name};
      }
    }
    """
  end

  defp generate_web_component_properties(component) do
    props = Map.get(component, :props, %{})

    props
    |> Enum.map(fn {name, prop_def} ->
      prop_type = convert_type_to_typescript(prop_def.type)
      default_val = Map.get(prop_def, :default)

      property_decorator =
        if default_val,
          do: "@property({ type: Object })",
          else: "@property({ type: Object })"

      default_assignment = if default_val, do: " = #{inspect(default_val)}", else: ""

      """
        #{property_decorator}
        #{name}: #{prop_type}#{default_assignment};
      """
    end)
    |> Enum.join("\n")
  end

  defp generate_web_component_methods(component) do
    events = Map.get(component, :events, [])

    events
    |> Enum.map(fn event ->
      method_name = "emit#{String.capitalize(String.replace(event.name, "-", ""))}"

      """

        private #{method_name}(detail: any) {
          this.dispatchEvent(new CustomEvent('#{event.name}', {
            detail,
            bubbles: true,
            composed: true
          }));
        }
      """
    end)
    |> Enum.join("")
  end

  # Utility Functions

  defp generate_props_destructuring(component) do
    props = Map.get(component, :props, %{})

    props
    |> Enum.map(fn {name, prop_def} ->
      default_val = Map.get(prop_def, :default)

      if default_val do
        "  #{name} = #{inspect(default_val)},"
      else
        "  #{name},"
      end
    end)
    |> Enum.join("\n")
  end

  defp convert_type_to_typescript(type) do
    case type do
      "string" -> "string"
      "number" -> "number"
      "boolean" -> "boolean"
      "function" -> "() => void"
      "object" -> "Record<string, any>"
      type when is_binary(type) ->
        if String.ends_with?(type, "[]") do
          "#{String.slice(type, 0..-3//1)}[]"
        else
          type
        end
    end
  end


  defp generate_typescript_interface(component) do
    props = Map.get(component, :props, %{})

    prop_definitions =
      props
      |> Enum.map(fn {name, prop_def} ->
        required = if Map.get(prop_def, :required, false), do: "", else: "?"
        prop_type = convert_type_to_typescript(prop_def.type)
        description = Map.get(prop_def, :description, "")

        comment = if description != "", do: "  /** #{description} */\n", else: ""
        "#{comment}  #{name}#{required}: #{prop_type};"
      end)
      |> Enum.join("\n")

    """
    export interface #{component.name}Props {
    #{prop_definitions}
    }
    """
  end

  defp generate_component_styles(components) do
    base_styles = """
    /* Prismatic UI Components - Generated Styles */

    .prismatic-component-card {
      @apply bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 shadow-lg;
    }

    .prismatic-component-header {
      @apply flex items-center justify-between mb-6 p-6 border-b border-gray-200 dark:border-gray-700;
    }

    .prismatic-component-title {
      @apply text-xl font-bold text-gray-900 dark:text-white;
    }

    .prismatic-component-subtitle {
      @apply text-sm text-gray-600 dark:text-gray-400;
    }

    """

    component_styles =
      components
      |> Enum.flat_map(fn component ->
        Map.get(component, :css_classes, [])
      end)
      |> Enum.uniq()
      |> Enum.map(fn class_name ->
        generate_css_class_styles(class_name)
      end)
      |> Enum.join("\n")

    base_styles <> component_styles
  end

  defp generate_component_scoped_styles(component) do
    classes = Map.get(component, :css_classes, [])

    classes
    |> Enum.map(&generate_css_class_styles/1)
    |> Enum.join("\n")
  end

  defp generate_css_class_styles(class_name) do
    case class_name do
      "security-rating-card" ->
        """
        .security-rating-card {
          @apply transition-all duration-200 hover:shadow-xl;
        }
        """

      "security-rating-grade" ->
        """
        .security-rating-grade {
          @apply inline-flex items-center justify-center rounded-full font-bold;
        }
        """

      "security-factor" ->
        """
        .security-factor {
          @apply flex items-center justify-between p-3 rounded-lg transition-all duration-200;
        }
        .security-factor:hover {
          @apply transform translate-y-px;
        }
        """

      "intelligence-grid" ->
        """
        .intelligence-grid {
          @apply overflow-hidden;
        }
        """

      "intelligence-row" ->
        """
        .intelligence-row {
          @apply transition-colors duration-200;
        }
        """

      "risk-heatmap" ->
        """
        .risk-heatmap {
          @apply relative;
        }
        """

      "risk-cell" ->
        """
        .risk-cell {
          @apply relative rounded-lg transition-all duration-200 hover:scale-105 cursor-pointer flex items-center justify-center text-white text-sm font-medium;
        }
        """

      "network-graph" ->
        """
        .network-graph {
          @apply relative;
        }
        """

      _ ->
        """
        .#{class_name} {
          /* Styles for #{class_name} */
        }
        """
    end
  end

  # Package Generation

  defp generate_react_package_json(_options) do
    """
    {
      "name": "@prismatic-platform/ui-components-react",
      "version": "0.6.0",
      "description": "Production-ready React components for intelligence dashboards",
      "main": "dist/index.js",
      "module": "dist/index.esm.js",
      "types": "dist/index.d.ts",
      "files": [
        "dist/**/*"
      ],
      "scripts": {
        "build": "rollup -c",
        "dev": "rollup -c -w",
        "test": "jest",
        "lint": "eslint src --ext .ts,.tsx",
        "type-check": "tsc --noEmit"
      },
      "keywords": [
        "react",
        "components",
        "intelligence",
        "dashboard",
        "security",
        "osint"
      ],
      "author": "Tomáš Korcak (korczis)",
      "license": "MIT",
      "repository": {
        "type": "git",
        "url": "https://github.com/prismatic-platform/prismatic-ui-components.git",
        "directory": "packages/react"
      },
      "peerDependencies": {
        "react": ">=16.8.0",
        "react-dom": ">=16.8.0"
      },
      "devDependencies": {
        "@types/react": "^18.2.0",
        "@types/react-dom": "^18.2.0",
        "typescript": "^5.0.0",
        "rollup": "^3.0.0"
      }
    }
    """ |> Jason.decode!() |> Jason.encode!(pretty: true)
  end

  defp generate_vue_package_json(_options) do
    """
    {
      "name": "@prismatic-platform/ui-components-vue",
      "version": "0.6.0",
      "description": "Production-ready Vue.js components for intelligence dashboards",
      "main": "dist/index.js",
      "module": "dist/index.esm.js",
      "types": "dist/index.d.ts",
      "files": [
        "dist/**/*"
      ],
      "scripts": {
        "build": "vue-tsc && vite build",
        "dev": "vite",
        "test": "vitest",
        "lint": "eslint . --ext .vue,.js,.jsx,.cjs,.mjs,.ts,.tsx,.cts,.mts",
        "type-check": "vue-tsc --noEmit"
      },
      "keywords": [
        "vue",
        "components",
        "intelligence",
        "dashboard",
        "security",
        "osint"
      ],
      "author": "Tomáš Korcak (korczis)",
      "license": "MIT",
      "repository": {
        "type": "git",
        "url": "https://github.com/prismatic-platform/prismatic-ui-components.git",
        "directory": "packages/vue"
      },
      "peerDependencies": {
        "vue": ">=3.0.0"
      },
      "devDependencies": {
        "@vitejs/plugin-vue": "^4.0.0",
        "typescript": "^5.0.0",
        "vite": "^4.0.0",
        "vue-tsc": "^1.0.0"
      }
    }
    """ |> Jason.decode!() |> Jason.encode!(pretty: true)
  end

  defp generate_web_package_json(_options) do
    """
    {
      "name": "@prismatic-platform/ui-components-web",
      "version": "0.6.0",
      "description": "Production-ready Web Components for intelligence dashboards",
      "main": "dist/index.js",
      "module": "dist/index.esm.js",
      "types": "dist/index.d.ts",
      "files": [
        "dist/**/*"
      ],
      "scripts": {
        "build": "tsc && rollup -c",
        "dev": "rollup -c -w",
        "test": "web-test-runner",
        "lint": "eslint src --ext .ts",
        "type-check": "tsc --noEmit"
      },
      "keywords": [
        "web-components",
        "lit",
        "intelligence",
        "dashboard",
        "security",
        "osint"
      ],
      "author": "Tomáš Korcak (korczis)",
      "license": "MIT",
      "repository": {
        "type": "git",
        "url": "https://github.com/prismatic-platform/prismatic-ui-components.git",
        "directory": "packages/web"
      },
      "dependencies": {
        "lit": "^2.0.0"
      },
      "devDependencies": {
        "typescript": "^5.0.0",
        "rollup": "^3.0.0",
        "@web/test-runner": "^0.15.0"
      }
    }
    """ |> Jason.decode!() |> Jason.encode!(pretty: true)
  end

  defp generate_tsconfig do
    """
    {
      "compilerOptions": {
        "target": "ES2020",
        "lib": ["DOM", "DOM.Iterable", "ES2020"],
        "allowJs": false,
        "skipLibCheck": true,
        "esModuleInterop": false,
        "allowSyntheticDefaultImports": true,
        "strict": true,
        "forceConsistentCasingInFileNames": true,
        "module": "ESNext",
        "moduleResolution": "node",
        "resolveJsonModule": true,
        "isolatedModules": true,
        "noEmit": false,
        "declaration": true,
        "declarationMap": true,
        "jsx": "react-jsx",
        "outDir": "dist"
      },
      "include": [
        "src/**/*"
      ],
      "exclude": [
        "node_modules",
        "dist"
      ]
    }
    """ |> Jason.decode!() |> Jason.encode!(pretty: true)
  end

  defp generate_react_index(components) do
    exports =
      components
      |> Enum.map(fn component ->
        "export { default as #{component.name} } from './components/#{component.name}';"
      end)
      |> Enum.join("\n")

    """
    // Prismatic UI Components - React Library
    #{exports}

    // Export styles
    import './styles.css';

    // Export types
    #{Enum.map_join(components, "\n", fn component ->
      "export type { #{component.name}Props } from './components/#{component.name}';"
    end)}
    """
  end

  defp generate_vue_index(components) do
    exports =
      components
      |> Enum.map(fn component ->
        "export { default as #{component.name} } from './components/#{component.name}.vue';"
      end)
      |> Enum.join("\n")

    """
    // Prismatic UI Components - Vue.js Library
    #{exports}
    """
  end

  defp generate_web_index(components) do
    exports =
      components
      |> Enum.map(fn component ->
        "export { Prismatic#{component.name} } from './components/#{kebab_case(component.name)}';"
      end)
      |> Enum.join("\n")

    """
    // Prismatic UI Components - Web Components Library
    #{exports}
    """
  end

  defp generate_react_readme(components, _options) do
    """
    # Prismatic UI Components - React

    Production-ready React components for building intelligence dashboards.

    ## Installation

    ```bash
    npm install @prismatic-platform/ui-components-react
    ```

    ## Quick Start

    ```jsx
    import { SecurityRatingCard } from '@prismatic-platform/ui-components-react';

    function App() {
      return (
        <SecurityRatingCard
          domain="example.com" # REAL:DOCTEST_OK - documentation/test example
          showDetails={true}
          onDrillDown={(factor) => console.log(factor)}
        />
      );
    }
    ```

    ## Components

    #{Enum.map_join(components, "\n\n", fn component ->
      """
      ### #{component.name}

      #{component.description}

      **Category**: #{component.category}

      **Props**:
      #{if component[:props] do
        component.props
        |> Enum.map_join("\n", fn {name, prop_def} ->
          "- `#{name}`: #{prop_def.type} - #{Map.get(prop_def, :description, "")}"
        end)
      else
        "No props defined"
      end}
      """
    end)}

    ## License

    MIT
    """
  end

  defp generate_type_imports(component) do
    types = Map.get(component, :types, %{})

    if Enum.empty?(types) do
      ""
    else
      """
      // Type definitions
      #{Enum.map_join(types, "\n", fn {type_name, type_def} ->
        if is_map(type_def) do
          fields = Enum.map_join(type_def, "\n  ", fn {field, field_type} ->
            "#{field}: #{convert_type_to_typescript(field_type)};"
          end)

          "export interface #{type_name} {\n  #{fields}\n}"
        else
          "export type #{type_name} = #{convert_type_to_typescript(type_def)};"
        end
      end)}
      """
    end
  end

  defp kebab_case(string) do
    string
    |> String.replace(~r/([A-Z])/, "-\\1")
    |> String.downcase()
    |> String.trim_leading("-")
  end
end