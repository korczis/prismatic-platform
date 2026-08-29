defmodule PrismaticWeb.Academy.P5VisualizationExamples do
  @moduledoc """
  Example templates for Academy P5.js visualizations.

  These templates show how to integrate P5.js creative visualizations
  with LiveView and Alpine.js components in the Academy learning platform.
  """

  use Phoenix.Component

  @doc """
  Signal Synthesis Visualization Template

  Interactive OSINT signal correlation with particle physics.
  Shows conflicting signals as particles that interact based on confidence levels.

  ## Attributes

  * `topic_slug` - The Academy topic slug for context
  * `signals` - List of signals with confidence and risk levels
  * `conflicts` - List of signal conflicts
  * `class` - Additional CSS classes
  """
  attr(:topic_slug, :string, required: true)
  attr(:signals, :list, default: [])
  attr(:conflicts, :list, default: [])
  attr(:class, :string, default: "")

  def signal_synthesis_visualization(assigns) do
    ~H"""
    <div
      class={["p5-visualization-container", @class]}
      x-data="p5AcademyBridge"
      data-topic-slug={@topic_slug}
    >
      
    <!-- P5.js Canvas Container -->
      <div
        id="signal-synthesis-p5"
        phx-hook="AcademySignalSynthesisHook"
        class="w-full h-96 bg-gray-900 rounded-lg border border-gray-700"
      >
      </div>
      
    <!-- Alpine.js Control Panel -->
      <div
        x-data="p5VisualizationControls"
        data-visualization-id="signal-synthesis-p5"
        data-visualization-type="signal-synthesis"
        x-bind:class="getControlsClass()"
        class="mt-4"
      >
        
    <!-- Control Tabs -->
        <div class="p5-control-tabs">
          <button
            x-bind:class="getTabClass('general')"
            @click="switchTab('general')"
          >
            General
          </button>
          <button
            x-bind:class="getTabClass('visual')"
            @click="switchTab('visual')"
          >
            Visual
          </button>
          <button
            x-bind:class="getTabClass('interaction')"
            @click="switchTab('interaction')"
          >
            Interaction
          </button>
        </div>
        
    <!-- General Tab -->
        <div x-show="isActiveTab('general')" x-transition>
          <div class="p5-setting-group">
            <label class="p5-setting-label">Signal Count</label>
            <input
              type="range"
              class="p5-slider"
              min="2"
              max="8"
              step="1"
              x-model="settings.signalCount"
              @input="updateSetting('signalCount', $event.target.value)"
            />
            <span class="text-xs text-gray-400" x-text="settings.signalCount + ' signals'"></span>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">Conflict Sensitivity</label>
            <input
              type="range"
              class="p5-slider"
              min="0.1"
              max="1.0"
              step="0.1"
              x-model="settings.conflictSensitivity"
              @input="updateSetting('conflictSensitivity', parseFloat($event.target.value))"
            />
            <span class="text-xs text-gray-400" x-text="(settings.conflictSensitivity * 100).toFixed(0) + '%'"></span>
          </div>

          <div class="flex gap-2">
            <button class="p5-button" @click="togglePlayback()">
              <span x-text="isPlaying ? '⏸ Pause' : '▶ Play'"></span>
            </button>
            <button class="p5-button secondary" @click="resetVisualization()">
              🔄 Reset
            </button>
            <button class="p5-button secondary" @click="exportVisualization()">
              📷 Export
            </button>
          </div>
        </div>
        
    <!-- Visual Tab -->
        <div x-show="isActiveTab('visual')" x-transition>
          <div class="p5-setting-group">
            <label class="p5-setting-label">Color Scheme</label>
            <div class="p5-color-scheme-grid">
              <template x-for="scheme in getColorSchemes()">
                <div
                  class="p5-color-preview"
                  x-bind:style="`background: ${scheme.preview}`"
                  x-bind:class="{ 'selected': settings.colorScheme === scheme.value }"
                  @click="updateSetting('colorScheme', scheme.value)"
                  x-bind:title="scheme.label"
                >
                </div>
              </template>
            </div>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">
              <input
                type="checkbox"
                x-model="settings.showConnections"
                @change="updateSetting('showConnections', $event.target.checked)"
                class="mr-2"
              /> Show Connections
            </label>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">
              <input
                type="checkbox"
                x-model="settings.showLabels"
                @change="updateSetting('showLabels', $event.target.checked)"
                class="mr-2"
              /> Show Labels
            </label>
          </div>
        </div>
        
    <!-- Interaction Tab -->
        <div x-show="isActiveTab('interaction')" x-transition>
          <div class="p5-setting-group">
            <label class="p5-setting-label">Interaction Mode</label>
            <select
              class="p5-setting-control"
              x-model="settings.interactionMode"
              @change="updateSetting('interactionMode', $event.target.value)"
            >
              <option value="hover">Hover</option>
              <option value="click">Click</option>
              <option value="drag">Drag</option>
            </select>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">Animation Speed</label>
            <input
              type="range"
              class="p5-slider"
              min="0.1"
              max="3.0"
              step="0.1"
              x-model="settings.animationSpeed"
              @input="updateSetting('animationSpeed', parseFloat($event.target.value))"
            />
            <span class="text-xs text-gray-400" x-text="settings.animationSpeed + 'x'"></span>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">Quick Presets</label>
            <div class="flex gap-2">
              <button class="p5-button secondary text-xs px-2 py-1" @click="applyPreset('performance')">
                Performance
              </button>
              <button class="p5-button secondary text-xs px-2 py-1" @click="applyPreset('quality')">
                Quality
              </button>
              <button class="p5-button secondary text-xs px-2 py-1" @click="applyPreset('interactive')">
                Interactive
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Integration with existing Academy components -->
      <div class="mt-4 grid grid-cols-1 md:grid-cols-2 gap-4">
        <!-- Signal Matrix Integration -->
        <div x-data="signalMatrix" class="bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-semibold text-gray-200 mb-3">Signal Matrix</h3>
          <template x-for="signal in signals">
            <div
              class="flex items-center justify-between py-2 px-3 mb-2 rounded"
              x-bind:class="getSignalColor(signal.assessment)"
              @click="selectSignal(signal)"
            >
              <span class="font-medium" x-text="signal.name"></span>
              <span class="text-xs" x-text="signal.confidence + '%'"></span>
            </div>
          </template>
        </div>
        
    <!-- Confidence Tracker Integration -->
        <div x-data="confidenceTracker" class="bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-semibold text-gray-200 mb-3">Confidence Evolution</h3>
          <div class="relative w-full h-4 bg-gray-700 rounded-full mb-2">
            <div
              class="absolute left-0 top-0 h-full bg-gradient-to-r from-blue-500 to-blue-400 rounded-full transition-all confidence-bar"
              x-bind:style="`width: ${getProgressWidth()}`"
            >
            </div>
            <div
              class="absolute top-0 h-full w-1 bg-yellow-400 rounded-full"
              x-bind:style="`left: ${getTargetPosition()}`"
            >
            </div>
          </div>
          <div class="flex justify-between text-xs text-gray-400">
            <span>Current: <span x-bind:class="getConfidenceColor()" x-text="currentConfidence + '%'"></span></span>
            <span>Target: <span class="text-yellow-400" x-text="target + '%'"></span></span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Network Analysis Visualization Template

  Interactive network topology visualization for threat hunting.
  Shows entities, relationships, and threat indicators in a force-directed graph.
  """
  attr(:topic_slug, :string, required: true)
  attr(:nodes, :list, default: [])
  attr(:edges, :list, default: [])
  attr(:threats, :list, default: [])
  attr(:class, :string, default: "")

  def network_analysis_visualization(assigns) do
    ~H"""
    <div
      class={["p5-visualization-container", @class]}
      x-data="p5AcademyBridge"
      data-topic-slug={@topic_slug}
    >
      
    <!-- P5.js Canvas Container -->
      <div
        id="network-analysis-p5"
        phx-hook="AcademyNetworkAnalysisHook"
        class="w-full h-96 bg-gray-900 rounded-lg border border-gray-700"
      >
      </div>
      
    <!-- Network Controls -->
      <div
        x-data="p5VisualizationControls"
        data-visualization-id="network-analysis-p5"
        data-visualization-type="network-analysis"
        x-bind:class="getControlsClass()"
        class="mt-4"
      >
        
    <!-- Zoom and Pan Controls -->
        <div class="flex justify-between items-center mb-4">
          <div class="flex gap-2">
            <button
              class="p5-button secondary text-xs px-2 py-1"
              @click="sendToVisualization('zoom_in', {})"
            >
              🔍 Zoom In
            </button>
            <button
              class="p5-button secondary text-xs px-2 py-1"
              @click="sendToVisualization('zoom_out', {})"
            >
              🔍 Zoom Out
            </button>
            <button
              class="p5-button secondary text-xs px-2 py-1"
              @click="sendToVisualization('reset_view', {})"
            >
              🏠 Reset View
            </button>
          </div>

          <button
            class="p5-button"
            @click="sendToVisualization('center_on_threats', {})"
          >
            🎯 Center on Threats
          </button>
        </div>
        
    <!-- Physics Settings -->
        <div class="p5-setting-group">
          <label class="p5-setting-label">Node Repulsion</label>
          <input
            type="range"
            class="p5-slider"
            min="100"
            max="1000"
            step="50"
            x-model="settings.nodeRepulsion"
            @input="updateSetting('nodeRepulsion', parseFloat($event.target.value))"
          />
          <span class="text-xs text-gray-400" x-text="settings.nodeRepulsion"></span>
        </div>

        <div class="p5-setting-group">
          <label class="p5-setting-label">Edge Attraction</label>
          <input
            type="range"
            class="p5-slider"
            min="0.001"
            max="0.1"
            step="0.001"
            x-model="settings.edgeAttraction"
            @input="updateSetting('edgeAttraction', parseFloat($event.target.value))"
          />
          <span class="text-xs text-gray-400" x-text="settings.edgeAttraction.toFixed(3)"></span>
        </div>
        
    <!-- Threat Indicators Toggle -->
        <div class="p5-setting-group">
          <label class="p5-setting-label">
            <input
              type="checkbox"
              x-model="settings.showThreatIndicators"
              @change="updateSetting('showThreatIndicators', $event.target.checked)"
              class="mr-2"
            /> Show Threat Indicators
          </label>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Learning Progress Visualization Template

  Particle system showing learning progress and knowledge acquisition.
  Beautiful floating particles represent knowledge gained over time.
  """
  attr(:topic_slug, :string, required: true)
  attr(:progress_percentage, :integer, default: 0)
  attr(:knowledge_points, :list, default: [])
  attr(:milestones, :list, default: [])
  attr(:class, :string, default: "")

  def learning_progress_visualization(assigns) do
    ~H"""
    <div
      class={["p5-visualization-container", @class]}
      x-data="p5AcademyBridge"
      data-topic-slug={@topic_slug}
    >
      
    <!-- P5.js Canvas Container -->
      <div
        id="learning-progress-p5"
        phx-hook="AcademyLearningProgressHook"
        class="w-full h-96 bg-gradient-to-b from-gray-900 to-gray-800 rounded-lg border border-gray-700"
      >
      </div>
      
    <!-- Progress Controls -->
      <div
        x-data="p5VisualizationControls"
        data-visualization-id="learning-progress-p5"
        data-visualization-type="learning-progress"
        x-bind:class="getControlsClass()"
        class="mt-4"
      >
        
    <!-- Progress Overview -->
        <div class="bg-gray-800 rounded-lg p-4 mb-4">
          <h3 class="text-sm font-semibold text-gray-200 mb-3">Learning Progress</h3>
          <div class="flex justify-between text-xs text-gray-400 mb-2">
            <span>Current Progress</span>
            <span class="text-blue-400">{@progress_percentage}%</span>
          </div>
          <div class="w-full h-2 bg-gray-700 rounded-full">
            <div
              class="h-full bg-gradient-to-r from-blue-500 to-purple-500 rounded-full transition-all duration-1000"
              style={"width: #{@progress_percentage}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Knowledge Particle Settings -->
        <div class="p5-setting-group">
          <label class="p5-setting-label">Knowledge Decay Rate</label>
          <input
            type="range"
            class="p5-slider"
            min="0.001"
            max="0.02"
            step="0.001"
            x-model="settings.knowledgeDecay"
            @input="updateSetting('knowledgeDecay', parseFloat($event.target.value))"
          />
          <span class="text-xs text-gray-400" x-text="(settings.knowledgeDecay * 100).toFixed(1) + '%'"></span>
        </div>

        <div class="p5-setting-group">
          <label class="p5-setting-label">Confidence Field Density</label>
          <input
            type="range"
            class="p5-slider"
            min="10"
            max="50"
            step="5"
            x-model="settings.confidenceFieldDensity"
            @input="updateSetting('confidenceFieldDensity', parseInt($event.target.value))"
          />
          <span class="text-xs text-gray-400" x-text="settings.confidenceFieldDensity + ' points'"></span>
        </div>

        <div class="p5-setting-group">
          <label class="p5-setting-label">
            <input
              type="checkbox"
              x-model="settings.showMilestones"
              @change="updateSetting('showMilestones', $event.target.checked)"
              class="mr-2"
            /> Show Learning Milestones
          </label>
        </div>
        
    <!-- Interactive Controls -->
        <div class="flex gap-2">
          <button
            class="p5-button"
            @click="sendToVisualization('add_knowledge_burst', { x: 300, y: 200 })"
          >
            ✨ Add Knowledge
          </button>
          <button
            class="p5-button secondary"
            @click="sendToVisualization('trigger_milestone', { level: 1 })"
          >
            🏆 Trigger Milestone
          </button>
        </div>
      </div>
      
    <!-- Knowledge Statistics -->
      <div class="mt-4 grid grid-cols-3 gap-4">
        <div class="bg-gray-800 rounded-lg p-4 text-center">
          <div class="text-2xl font-bold text-blue-400">{length(@knowledge_points)}</div>
          <div class="text-xs text-gray-400">Knowledge Points</div>
        </div>
        <div class="bg-gray-800 rounded-lg p-4 text-center">
          <div class="text-2xl font-bold text-purple-400">{length(@milestones)}</div>
          <div class="text-xs text-gray-400">Milestones Reached</div>
        </div>
        <div class="bg-gray-800 rounded-lg p-4 text-center">
          <div class="text-2xl font-bold text-green-400">
            {if @progress_percentage > 0, do: @progress_percentage / 10, else: 0}
          </div>
          <div class="text-xs text-gray-400">Learning Velocity</div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Data Flow Visualization Template

  Interactive pipeline visualization showing data flowing through
  Academy learning processes with particle effects.
  """
  attr(:topic_slug, :string, required: true)
  attr(:stages, :list, default: [])
  attr(:flow_active, :boolean, default: false)
  attr(:metrics, :map, default: %{})
  attr(:class, :string, default: "")

  def data_flow_visualization(assigns) do
    ~H"""
    <div
      class={["p5-visualization-container", @class]}
      x-data="p5AcademyBridge"
      data-topic-slug={@topic_slug}
    >
      
    <!-- P5.js Canvas Container -->
      <div
        id="data-flow-p5"
        phx-hook="AcademyDataFlowHook"
        class="w-full h-64 bg-gray-900 rounded-lg border border-gray-700"
      >
      </div>
      
    <!-- Flow Controls -->
      <div
        x-data="p5VisualizationControls"
        data-visualization-id="data-flow-p5"
        data-visualization-type="data-flow"
        x-bind:class="getControlsClass()"
        class="mt-4"
      >
        
    <!-- Flow Status and Controls -->
        <div class="flex justify-between items-center mb-4">
          <div class="flex items-center gap-3">
            <div class="flex items-center gap-2">
              <div class={[
                "w-3 h-3 rounded-full",
                if(@flow_active, do: "bg-green-500 animate-pulse", else: "bg-gray-500")
              ]}>
              </div>
              <span class="text-sm text-gray-300">
                Flow {if @flow_active, do: "Active", else: "Inactive"}
              </span>
            </div>
          </div>

          <div class="flex gap-2">
            <%= if @flow_active do %>
              <button
                class="p5-button secondary"
                phx-click="stop_flow"
              >
                ⏹ Stop Flow
              </button>
            <% else %>
              <button
                class="p5-button"
                phx-click="start_flow"
              >
                ▶ Start Flow
              </button>
            <% end %>
            <button
              class="p5-button secondary"
              phx-click="reset_pipeline"
            >
              🔄 Reset Pipeline
            </button>
          </div>
        </div>
        
    <!-- Flow Settings -->
        <div class="grid grid-cols-2 gap-4">
          <div class="p5-setting-group">
            <label class="p5-setting-label">Flow Speed</label>
            <input
              type="range"
              class="p5-slider"
              min="0.5"
              max="5.0"
              step="0.1"
              x-model="settings.flowSpeed"
              @input="updateSetting('flowSpeed', parseFloat($event.target.value))"
            />
            <span class="text-xs text-gray-400" x-text="settings.flowSpeed + 'x'"></span>
          </div>

          <div class="p5-setting-group">
            <label class="p5-setting-label">Particle Lifetime</label>
            <input
              type="range"
              class="p5-slider"
              min="1.0"
              max="10.0"
              step="0.5"
              x-model="settings.particleLifetime"
              @input="updateSetting('particleLifetime', parseFloat($event.target.value))"
            />
            <span class="text-xs text-gray-400" x-text="settings.particleLifetime + 's'"></span>
          </div>
        </div>

        <div class="p5-setting-group">
          <label class="p5-setting-label">
            <input
              type="checkbox"
              x-model="settings.showMetrics"
              @change="updateSetting('showMetrics', $event.target.checked)"
              class="mr-2"
            /> Show Performance Metrics
          </label>
        </div>
      </div>
      
    <!-- Stage Status -->
      <%= if @stages != [] do %>
        <div class="mt-4 bg-gray-800 rounded-lg p-4">
          <h3 class="text-sm font-semibold text-gray-200 mb-3">Pipeline Stages</h3>
          <div class="grid grid-cols-5 gap-2">
            <%= for stage <- @stages do %>
              <div class={[
                "p-2 rounded text-center text-xs",
                case stage.status do
                  "active" -> "bg-blue-600 text-white"
                  "completed" -> "bg-green-600 text-white"
                  "error" -> "bg-red-600 text-white"
                  _ -> "bg-gray-600 text-gray-300"
                end
              ]}>
                <div class="font-medium">{stage.name}</div>
                <div class="text-xs opacity-75">{stage.status}</div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  P5.js Visualization Manager Component

  Global manager for all P5.js visualizations on a page.
  Handles performance optimization and cross-visualization coordination.
  """
  attr(:class, :string, default: "")
  slot(:inner_block, required: true)

  def p5_visualization_manager(assigns) do
    ~H"""
    <div
      id="p5-visualization-manager"
      x-data="p5VisualizationManager"
      phx-hook="AcademyP5ManagerHook"
      class={["p5-visualization-manager", @class]}
    >
      <!-- Global Performance Monitor -->
      <div class="bg-gray-800/50 backdrop-blur-sm border border-gray-700 rounded-lg p-3 mb-4">
        <div class="flex justify-between items-center">
          <h3 class="text-sm font-semibold text-gray-200">P5.js Visualization Manager</h3>
          <div class="flex items-center gap-3 text-xs text-gray-400">
            <span>Active: <span class="text-blue-400" x-text="activeVisualizations.size"></span></span>
            <span>
              FPS:
              <span
                x-bind:class="getAverageFrameRate() > 30 ? 'text-green-400' : 'text-red-400'"
                x-text="getAverageFrameRate().toFixed(1)"
              >
              </span>
            </span>
            <span>Memory: <span class="text-yellow-400" x-text="memoryUsage + 'MB'"></span></span>
          </div>
        </div>
        
    <!-- Performance Warning -->
        <div
          x-show="performanceWarning"
          x-transition
          class="mt-2 p-2 bg-yellow-600/20 border border-yellow-600/30 rounded text-xs text-yellow-200"
        >
          ⚠️ Performance degraded. Visualization quality has been automatically reduced.
        </div>
        
    <!-- Global Settings -->
        <div class="mt-3 flex flex-wrap gap-2">
          <select
            class="p5-setting-control w-auto text-xs"
            x-model="globalSettings.quality"
            @change="updateGlobalSettings({ quality: $event.target.value })"
          >
            <option value="low">Low Quality</option>
            <option value="medium">Medium Quality</option>
            <option value="high">High Quality</option>
          </select>

          <select
            class="p5-setting-control w-auto text-xs"
            x-model="globalSettings.performance"
            @change="updateGlobalSettings({ performance: $event.target.value })"
          >
            <option value="power-save">Power Save</option>
            <option value="balanced">Balanced</option>
            <option value="performance">Performance</option>
          </select>

          <label class="flex items-center text-xs text-gray-300">
            <input
              type="checkbox"
              x-model="globalSettings.effects"
              @change="updateGlobalSettings({ effects: $event.target.checked })"
              class="mr-2"
            /> Effects
          </label>
        </div>
      </div>
      
    <!-- Slot for individual visualizations -->
      {render_slot(@inner_block)}
    </div>
    """
  end
end
