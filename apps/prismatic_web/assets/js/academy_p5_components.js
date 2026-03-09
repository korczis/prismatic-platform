/**
 * Academy P5.js Alpine.js Integration Components
 *
 * Alpine.js components that integrate P5.js visualizations with the existing
 * Academy ecosystem, working alongside Chart.js and existing Alpine components.
 *
 * Features:
 * - Visualization control panels
 * - Real-time data binding between Alpine.js and P5.js
 * - Integration with existing Academy store and events
 * - Responsive design controls
 * - Performance optimization settings
 */

document.addEventListener('alpine:init', () => {

  /**
   * P5 Visualization Manager - Controls multiple P5.js sketches
   */
  Alpine.data('p5VisualizationManager', () => ({
    // State
    activeVisualizations: new Set(),
    globalSettings: {
      quality: 'high',
      performance: 'balanced',
      effects: true,
      responsiveUpdates: true
    },
    isFullscreen: false,
    selectedVisualization: null,

    // Performance monitoring
    frameRates: new Map(),
    memoryUsage: 0,
    performanceWarning: false,

    init() {
      console.log('P5 Visualization Manager initialized');
      this.setupPerformanceMonitoring();
      this.bindToAcademyStore();
      this.setupEventListeners();
    },

    // Visualization management
    registerVisualization(id, type) {
      this.activeVisualizations.add(id);
      this.frameRates.set(id, 60);

      console.log(`Registered P5 visualization: ${id} (${type})`);

      this.$dispatch('visualization-registered', {
        id: id,
        type: type,
        count: this.activeVisualizations.size
      });
    },

    unregisterVisualization(id) {
      this.activeVisualizations.delete(id);
      this.frameRates.delete(id);

      console.log(`Unregistered P5 visualization: ${id}`);

      this.$dispatch('visualization-unregistered', {
        id: id,
        count: this.activeVisualizations.size
      });
    },

    // Performance optimization
    optimizePerformance() {
      const avgFrameRate = this.getAverageFrameRate();

      if (avgFrameRate < 30) {
        this.globalSettings.quality = 'low';
        this.globalSettings.effects = false;
        this.performanceWarning = true;

        this.broadcastSettings();
        this.showPerformanceWarning();
      } else if (avgFrameRate > 55) {
        this.globalSettings.quality = 'high';
        this.globalSettings.effects = true;
        this.performanceWarning = false;
      }
    },

    getAverageFrameRate() {
      if (this.frameRates.size === 0) return 60;

      const rates = Array.from(this.frameRates.values());
      return rates.reduce((sum, rate) => sum + rate, 0) / rates.length;
    },

    updateFrameRate(id, frameRate) {
      this.frameRates.set(id, frameRate);
      this.optimizePerformance();
    },

    // Settings management
    updateGlobalSettings(settings) {
      Object.assign(this.globalSettings, settings);
      this.broadcastSettings();
    },

    broadcastSettings() {
      this.$dispatch('p5-settings-updated', {
        settings: this.globalSettings
      });

      // Send to all P5 instances
      window.AcademyP5Instances.forEach((instance, id) => {
        if (instance.updateSettings) {
          instance.updateSettings(this.globalSettings);
        }
      });
    },

    // Academy store integration
    bindToAcademyStore() {
      // Listen for Academy evidence updates
      this.$watch('$store.academy.evidence', (evidence) => {
        if (evidence) {
          this.propagateToVisualizations('evidence_updated', evidence);
        }
      });

      // Listen for confidence changes
      this.$watch('$store.academy.confidence', (confidence) => {
        this.propagateToVisualizations('confidence_changed', {
          value: confidence / 100
        });
      });
    },

    propagateToVisualizations(event, data) {
      // Send events to all active P5 visualizations
      this.$dispatch(`p5-${event}`, data);

      // Also trigger DOM events for direct P5 listener hookup
      document.dispatchEvent(new CustomEvent(`academy:${event}`, {
        detail: data
      }));
    },

    // Fullscreen management
    toggleFullscreen(visualizationId) {
      if (!this.isFullscreen) {
        this.enterFullscreen(visualizationId);
      } else {
        this.exitFullscreen();
      }
    },

    enterFullscreen(visualizationId) {
      const element = document.getElementById(visualizationId);
      if (element) {
        // Create fullscreen overlay
        const overlay = document.createElement('div');
        overlay.id = 'p5-fullscreen-overlay';
        overlay.className = 'fixed inset-0 z-50 bg-gray-900 flex items-center justify-center';

        // Move visualization to overlay
        const clone = element.cloneNode(true);
        clone.style.width = '100vw';
        clone.style.height = '100vh';

        overlay.appendChild(clone);

        // Add close button
        const closeButton = document.createElement('button');
        closeButton.className = 'absolute top-4 right-4 text-white bg-gray-800 hover:bg-gray-700 rounded-lg p-2 z-10';
        closeButton.textContent = '✕ Exit Fullscreen';
        closeButton.onclick = () => this.exitFullscreen();

        overlay.appendChild(closeButton);
        document.body.appendChild(overlay);

        this.isFullscreen = true;
        this.selectedVisualization = visualizationId;

        // Update visualization for fullscreen
        this.$dispatch('visualization-fullscreen-entered', {
          id: visualizationId
        });
      }
    },

    exitFullscreen() {
      const overlay = document.getElementById('p5-fullscreen-overlay');
      if (overlay) {
        overlay.remove();
      }

      this.isFullscreen = false;

      // Update visualization for normal view
      this.$dispatch('visualization-fullscreen-exited', {
        id: this.selectedVisualization
      });

      this.selectedVisualization = null;
    },

    setupPerformanceMonitoring() {
      setInterval(() => {
        this.updateMemoryUsage();
        this.optimizePerformance();
      }, 5000); // Check every 5 seconds
    },

    updateMemoryUsage() {
      if (performance.memory) {
        this.memoryUsage = Math.round(performance.memory.usedJSHeapSize / 1024 / 1024);
      }
    },

    setupEventListeners() {
      // Keyboard shortcuts
      document.addEventListener('keydown', (e) => {
        if (e.key === 'F11' && this.selectedVisualization) {
          e.preventDefault();
          this.toggleFullscreen(this.selectedVisualization);
        }

        if (e.key === 'Escape' && this.isFullscreen) {
          this.exitFullscreen();
        }
      });

      // Window resize
      window.addEventListener('resize', () => {
        if (this.globalSettings.responsiveUpdates) {
          this.$dispatch('p5-resize-requested');
        }
      });
    },

    showPerformanceWarning() {
      this.$dispatch('show-notification', {
        type: 'warning',
        title: 'Performance Notice',
        message: 'Visualization quality reduced due to low frame rate. Consider closing other applications.',
        duration: 5000
      });
    },

    // Utility methods
    getVisualizationStats() {
      return {
        active: this.activeVisualizations.size,
        averageFrameRate: this.getAverageFrameRate(),
        memoryUsage: this.memoryUsage,
        quality: this.globalSettings.quality,
        performanceWarning: this.performanceWarning
      };
    }
  }));

  /**
   * P5 Visualization Controls - Control panel for individual visualizations
   */
  Alpine.data('p5VisualizationControls', () => ({
    // Visualization-specific settings
    visualizationId: '',
    visualizationType: '',
    isPlaying: true,
    settings: {
      particleCount: 50,
      animationSpeed: 1.0,
      showTrails: true,
      showLabels: true,
      colorScheme: 'default',
      interactionMode: 'hover'
    },

    // Control panel state
    isExpanded: false,
    activeTab: 'general',
    availableTabs: ['general', 'visual', 'interaction', 'performance'],

    init() {
      this.visualizationId = this.$el.dataset.visualizationId || '';
      this.visualizationType = this.$el.dataset.visualizationType || '';

      console.log(`P5 Controls initialized for: ${this.visualizationId}`);

      this.setupVisualizationSpecificSettings();
      this.bindToVisualization();
    },

    setupVisualizationSpecificSettings() {
      // Customize settings based on visualization type
      const typeSettings = {
        'signal-synthesis': {
          signalCount: 4,
          conflictSensitivity: 0.7,
          confidenceDecay: 0.05,
          showConnections: true
        },
        'network-analysis': {
          nodeRepulsion: 500,
          edgeAttraction: 0.01,
          showThreatIndicators: true,
          zoomLevel: 1.0
        },
        'data-flow': {
          flowSpeed: 2.0,
          particleLifetime: 5.0,
          stageDelay: 1000,
          showMetrics: true
        },
        'learning-progress': {
          knowledgeDecay: 0.005,
          confidenceFieldDensity: 20,
          progressAnimationSpeed: 1.0,
          showMilestones: true
        }
      };

      if (typeSettings[this.visualizationType]) {
        Object.assign(this.settings, typeSettings[this.visualizationType]);
      }
    },

    bindToVisualization() {
      // Listen for visualization events
      this.$el.addEventListener('p5-settings-requested', () => {
        this.sendSettingsToVisualization();
      });

      // Initial settings send
      setTimeout(() => this.sendSettingsToVisualization(), 100);
    },

    // Playback controls
    togglePlayback() {
      this.isPlaying = !this.isPlaying;

      this.sendToVisualization('playback_changed', {
        playing: this.isPlaying
      });
    },

    resetVisualization() {
      this.sendToVisualization('reset_requested', {});

      this.$dispatch('show-notification', {
        type: 'info',
        title: 'Visualization Reset',
        message: `${this.visualizationType} has been reset to initial state.`,
        duration: 3000
      });
    },

    exportVisualization() {
      this.sendToVisualization('export_requested', {
        format: 'png',
        timestamp: Date.now()
      });

      this.$dispatch('show-notification', {
        type: 'success',
        title: 'Export Started',
        message: 'Your visualization is being exported...',
        duration: 3000
      });
    },

    // Settings management
    updateSetting(key, value) {
      this.settings[key] = value;
      this.sendSettingsToVisualization();
    },

    sendSettingsToVisualization() {
      this.sendToVisualization('settings_updated', {
        settings: this.settings
      });
    },

    sendToVisualization(event, data) {
      // Send to specific visualization
      const element = document.getElementById(this.visualizationId);
      if (element) {
        element.dispatchEvent(new CustomEvent(`p5:${event}`, {
          detail: data
        }));
      }
    },

    // Tab management
    switchTab(tabName) {
      this.activeTab = tabName;
    },

    isActiveTab(tabName) {
      return this.activeTab === tabName;
    },

    getTabClass(tabName) {
      const base = 'px-3 py-2 text-sm font-medium rounded-lg transition-colors';
      return this.isActiveTab(tabName)
        ? `${base} bg-blue-600 text-white`
        : `${base} text-gray-400 hover:text-white hover:bg-gray-800`;
    },

    // Preset management
    applyPreset(presetName) {
      const presets = {
        'performance': {
          particleCount: 25,
          animationSpeed: 0.8,
          showTrails: false,
          showLabels: false
        },
        'quality': {
          particleCount: 100,
          animationSpeed: 1.2,
          showTrails: true,
          showLabels: true
        },
        'interactive': {
          particleCount: 50,
          animationSpeed: 1.0,
          showTrails: true,
          interactionMode: 'click'
        }
      };

      if (presets[presetName]) {
        Object.assign(this.settings, presets[presetName]);
        this.sendSettingsToVisualization();

        this.$dispatch('show-notification', {
          type: 'success',
          title: 'Preset Applied',
          message: `${presetName.charAt(0).toUpperCase() + presetName.slice(1)} preset has been applied.`,
          duration: 3000
        });
      }
    },

    // Color scheme management
    getColorSchemes() {
      return [
        { value: 'default', label: 'Default Blue', preview: '#3b82f6' },
        { value: 'warm', label: 'Warm Sunset', preview: '#f59e0b' },
        { value: 'cool', label: 'Cool Ocean', preview: '#06b6d4' },
        { value: 'monochrome', label: 'Monochrome', preview: '#6b7280' },
        { value: 'neon', label: 'Neon Cyber', preview: '#8b5cf6' },
        { value: 'nature', label: 'Natural Green', preview: '#10b981' }
      ];
    },

    // Responsive helpers
    isMobile() {
      return window.innerWidth < 768;
    },

    getControlsClass() {
      const base = 'bg-gray-800/90 backdrop-blur-sm border border-gray-700 rounded-lg shadow-lg';
      return this.isMobile()
        ? `${base} p-3 text-sm`
        : `${base} p-4`;
    }
  }));

  /**
   * P5 Academy Integration Bridge - Bridges P5.js with Academy ecosystem
   */
  Alpine.data('p5AcademyBridge', () => ({
    // Bridge state
    bridgeActive: false,
    connectedComponents: [],
    dataFlowActive: false,

    // Academy integration points
    topicSlug: '',
    currentSignals: [],
    confidenceHistory: [],
    networkNodes: [],
    learningProgress: 0,

    init() {
      this.topicSlug = this.$el.dataset.topicSlug || '';

      console.log(`P5 Academy Bridge initialized for topic: ${this.topicSlug}`);

      this.setupAcademyIntegration();
      this.activateBridge();
    },

    setupAcademyIntegration() {
      // Connect to existing Academy components
      this.connectToSignalMatrix();
      this.connectToConfidenceTracker();
      this.connectToInterconnectionNav();
      this.connectToGraceWizard();
    },

    connectToSignalMatrix() {
      // Listen for signal matrix updates and forward to P5.js
      document.addEventListener('alpine:signal-selected', (event) => {
        const signal = event.detail.signal;
        this.broadcastToP5('signal_selected', signal);
      });

      // Get initial signals from Academy store
      if (this.$store.academy && this.$store.academy.currentTopic) {
        this.loadSignalsFromTopic(this.$store.academy.currentTopic);
      }
    },

    connectToConfidenceTracker() {
      // Forward confidence updates to P5.js visualizations
      document.addEventListener('alpine:confidence-updated', (event) => {
        const data = event.detail;
        this.confidenceHistory = data.history || [];

        this.broadcastToP5('confidence_updated', {
          current: data.confidence / 100,
          history: this.confidenceHistory.map(h => h / 100)
        });
      });
    },

    connectToInterconnectionNav() {
      // Forward navigation events to network visualizations
      document.addEventListener('alpine:show-preview', (event) => {
        const data = event.detail;
        this.broadcastToP5('item_preview', data);
      });

      document.addEventListener('alpine:navigate', (event) => {
        const data = event.detail;
        this.broadcastToP5('navigation_requested', data);
      });
    },

    connectToGraceWizard() {
      // Forward GRACE framework progress to P5.js
      document.addEventListener('alpine:step-changed', (event) => {
        const data = event.detail;
        this.broadcastToP5('grace_step_changed', data);
      });

      document.addEventListener('alpine:methodology-exported', (event) => {
        const data = event.detail;
        this.broadcastToP5('methodology_exported', data);
      });
    },

    // Data flow management
    activateBridge() {
      this.bridgeActive = true;
      this.dataFlowActive = true;

      this.$dispatch('p5-bridge-activated', {
        topicSlug: this.topicSlug,
        connectedComponents: this.connectedComponents.length
      });
    },

    deactivateBridge() {
      this.bridgeActive = false;
      this.dataFlowActive = false;

      this.$dispatch('p5-bridge-deactivated', {
        topicSlug: this.topicSlug
      });
    },

    broadcastToP5(event, data) {
      if (!this.bridgeActive) return;

      // Enhanced data with Academy context
      const enhancedData = {
        ...data,
        topicSlug: this.topicSlug,
        timestamp: Date.now(),
        source: 'academy_bridge'
      };

      // Send to all P5 instances
      this.$dispatch(`p5-${event}`, enhancedData);

      // Also send as DOM event for direct P5 listeners
      document.dispatchEvent(new CustomEvent(`academy:${event}`, {
        detail: enhancedData
      }));
    },

    // Data helpers for P5.js
    loadSignalsFromTopic(topicSlug) {
      // Simulate loading signals from Academy topic registry
      const mockSignals = [
        { id: 'whois', name: 'WHOIS', confidence: 0.85, risk: 'high' },
        { id: 'social', name: 'Social Media', confidence: 0.70, risk: 'low' },
        { id: 'technical', name: 'Technical', confidence: 0.60, risk: 'medium' },
        { id: 'behavioral', name: 'Behavioral', confidence: 0.90, risk: 'high' }
      ];

      this.currentSignals = mockSignals;
      this.broadcastToP5('signals_loaded', { signals: mockSignals });
    },

    formatDataForP5(data, visualizationType) {
      // Format Academy data for specific P5.js visualization types
      const formatters = {
        'signal-synthesis': this.formatForSignalSynthesis,
        'network-analysis': this.formatForNetworkAnalysis,
        'data-flow': this.formatForDataFlow,
        'learning-progress': this.formatForLearningProgress
      };

      const formatter = formatters[visualizationType];
      return formatter ? formatter(data) : data;
    },

    formatForSignalSynthesis(data) {
      return {
        signals: data.signals || this.currentSignals,
        conflicts: data.conflicts || [],
        confidence: data.confidence || 0.5
      };
    },

    formatForNetworkAnalysis(data) {
      return {
        nodes: data.nodes || this.networkNodes,
        edges: data.edges || [],
        threats: data.threats || []
      };
    },

    formatForDataFlow(data) {
      return {
        stages: data.stages || [],
        flow: data.flow || { active: false, rate: 0 },
        metrics: data.metrics || {}
      };
    },

    formatForLearningProgress(data) {
      return {
        progress: this.learningProgress,
        knowledge: data.knowledge || [],
        confidence: data.confidence || 0.5,
        milestones: data.milestones || []
      };
    },

    // Status reporting
    getBridgeStatus() {
      return {
        active: this.bridgeActive,
        dataFlow: this.dataFlowActive,
        connectedComponents: this.connectedComponents.length,
        topicSlug: this.topicSlug,
        lastUpdate: Date.now()
      };
    }
  }));

  // Enhanced Academy store for P5.js integration
  if (Alpine.store('academy')) {
    // Extend existing Academy store
    Object.assign(Alpine.store('academy'), {
      p5Visualizations: new Map(),
      p5Events: [],

      registerP5Visualization(id, type) {
        this.p5Visualizations.set(id, {
          type: type,
          active: true,
          lastUpdate: Date.now()
        });
      },

      unregisterP5Visualization(id) {
        this.p5Visualizations.delete(id);
      },

      broadcastToP5(event, data) {
        // Store event for P5 components that register later
        this.p5Events.push({
          event: event,
          data: data,
          timestamp: Date.now()
        });

        // Keep only recent events
        if (this.p5Events.length > 50) {
          this.p5Events = this.p5Events.slice(-50);
        }
      }
    });
  }
});

// CSS Styles for P5.js integration components
const academyP5Styles = `
/* P5 Visualization Container */
.p5-visualization-container {
  position: relative;
  border: 1px solid rgba(75, 85, 99, 0.3);
  border-radius: 8px;
  overflow: hidden;
  background: linear-gradient(135deg, rgba(15, 23, 42, 0.9), rgba(30, 41, 59, 0.9));
  box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1);
}

.p5-visualization-container canvas {
  display: block;
  width: 100% !important;
  height: 100% !important;
}

/* Controls Panel */
.p5-controls-panel {
  position: absolute;
  top: 10px;
  right: 10px;
  background: rgba(17, 24, 39, 0.95);
  backdrop-filter: blur(8px);
  border: 1px solid rgba(75, 85, 99, 0.3);
  border-radius: 8px;
  padding: 12px;
  min-width: 200px;
  transition: all 0.3s ease;
}

.p5-controls-panel.collapsed {
  width: 40px;
  height: 40px;
  padding: 8px;
  overflow: hidden;
}

/* Control Tabs */
.p5-control-tabs {
  display: flex;
  gap: 4px;
  margin-bottom: 12px;
  border-bottom: 1px solid rgba(75, 85, 99, 0.3);
  padding-bottom: 8px;
}

.p5-control-tab {
  padding: 6px 12px;
  font-size: 12px;
  font-weight: 500;
  border-radius: 6px;
  cursor: pointer;
  transition: all 0.2s ease;
  white-space: nowrap;
}

.p5-control-tab:hover {
  background: rgba(75, 85, 99, 0.3);
}

.p5-control-tab.active {
  background: rgb(59, 130, 246);
  color: white;
}

/* Setting Controls */
.p5-setting-group {
  margin-bottom: 16px;
}

.p5-setting-label {
  display: block;
  font-size: 12px;
  font-weight: 500;
  color: rgb(156, 163, 175);
  margin-bottom: 4px;
}

.p5-setting-control {
  width: 100%;
  padding: 6px 8px;
  background: rgba(31, 41, 55, 0.8);
  border: 1px solid rgba(75, 85, 99, 0.3);
  border-radius: 4px;
  color: white;
  font-size: 12px;
}

.p5-setting-control:focus {
  outline: none;
  border-color: rgb(59, 130, 246);
  box-shadow: 0 0 0 2px rgba(59, 130, 246, 0.2);
}

/* Slider Controls */
.p5-slider {
  width: 100%;
  height: 4px;
  background: rgba(75, 85, 99, 0.5);
  border-radius: 2px;
  outline: none;
  -webkit-appearance: none;
  appearance: none;
}

.p5-slider::-webkit-slider-thumb {
  appearance: none;
  width: 16px;
  height: 16px;
  background: rgb(59, 130, 246);
  border-radius: 50%;
  cursor: pointer;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.2);
}

.p5-slider::-moz-range-thumb {
  width: 16px;
  height: 16px;
  background: rgb(59, 130, 246);
  border-radius: 50%;
  cursor: pointer;
  border: none;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.2);
}

/* Button Controls */
.p5-button {
  padding: 8px 12px;
  background: rgb(59, 130, 246);
  color: white;
  border: none;
  border-radius: 6px;
  font-size: 12px;
  font-weight: 500;
  cursor: pointer;
  transition: all 0.2s ease;
}

.p5-button:hover {
  background: rgb(37, 99, 235);
  transform: translateY(-1px);
}

.p5-button.secondary {
  background: rgba(75, 85, 99, 0.6);
}

.p5-button.secondary:hover {
  background: rgba(75, 85, 99, 0.8);
}

/* Color Scheme Picker */
.p5-color-scheme-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 6px;
}

.p5-color-preview {
  width: 100%;
  height: 24px;
  border-radius: 4px;
  cursor: pointer;
  border: 2px solid transparent;
  transition: all 0.2s ease;
}

.p5-color-preview:hover {
  border-color: rgba(255, 255, 255, 0.3);
}

.p5-color-preview.selected {
  border-color: rgb(59, 130, 246);
  box-shadow: 0 0 0 2px rgba(59, 130, 246, 0.3);
}

/* Performance Indicator */
.p5-performance-indicator {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 6px 8px;
  background: rgba(31, 41, 55, 0.6);
  border-radius: 6px;
  font-size: 11px;
  margin-top: 8px;
}

.p5-performance-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  transition: all 0.3s ease;
}

.p5-performance-dot.good {
  background: rgb(34, 197, 94);
}

.p5-performance-dot.warning {
  background: rgb(245, 158, 11);
}

.p5-performance-dot.poor {
  background: rgb(239, 68, 68);
}

/* Fullscreen Overlay */
#p5-fullscreen-overlay {
  z-index: 9999;
  background: rgba(17, 24, 39, 0.98);
}

#p5-fullscreen-overlay canvas {
  max-width: 100vw;
  max-height: 100vh;
  object-fit: contain;
}

/* Responsive Design */
@media (max-width: 768px) {
  .p5-controls-panel {
    position: static;
    width: 100%;
    margin-top: 10px;
    border-radius: 0 0 8px 8px;
  }

  .p5-control-tabs {
    flex-wrap: wrap;
  }

  .p5-color-scheme-grid {
    grid-template-columns: repeat(2, 1fr);
  }
}

/* Animation Effects */
.p5-fade-in {
  animation: p5FadeIn 0.3s ease-out;
}

@keyframes p5FadeIn {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.p5-pulse {
  animation: p5Pulse 2s infinite;
}

@keyframes p5Pulse {
  0%, 100% {
    opacity: 1;
  }
  50% {
    opacity: 0.7;
  }
}

/* Loading States */
.p5-loading {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 200px;
  color: rgb(156, 163, 175);
  font-size: 14px;
}

.p5-loading::before {
  content: '';
  width: 20px;
  height: 20px;
  border: 2px solid rgba(59, 130, 246, 0.3);
  border-top: 2px solid rgb(59, 130, 246);
  border-radius: 50%;
  animation: spin 1s linear infinite;
  margin-right: 8px;
}

@keyframes spin {
  0% { transform: rotate(0deg); }
  100% { transform: rotate(360deg); }
}
`;

// Create and inject styles safely
(() => {
  const styleEl = document.createElement('style');
  styleEl.textContent = academyP5Styles;
  document.head.appendChild(styleEl);
})();