/**
 * Academy P5.js LiveView Hooks
 *
 * Phoenix LiveView hooks that initialize and manage P5.js visualizations
 * for the Academy learning platform. These hooks bridge LiveView events
 * with P5.js sketches for real-time visualization updates.
 *
 * Features:
 * - Automatic P5.js initialization and cleanup
 * - LiveView event handling and propagation
 * - Performance monitoring and optimization
 * - Responsive canvas management
 * - Integration with existing Academy data flows
 */

import { AcademyP5Hooks } from '../academy_p5_visualizations.js';

// P5.js CDN loader (lazy loading to avoid conflicts)
let p5Loaded = false;

async function loadP5js() {
  if (p5Loaded || window.p5) {
    return Promise.resolve();
  }

  return new Promise((resolve, reject) => {
    const script = document.createElement('script');
    script.src = 'https://cdn.jsdelivr.net/npm/p5@1.7.0/lib/p5.min.js';
    script.onload = () => {
      p5Loaded = true;
      console.log('P5.js loaded successfully');
      resolve();
    };
    script.onerror = () => {
      console.error('Failed to load P5.js from CDN');
      reject(new Error('P5.js CDN load failed'));
    };
    document.head.appendChild(script);
  });
}

/**
 * Signal Synthesis P5.js Hook
 * Interactive OSINT signal visualization with particle physics
 */
export const AcademySignalSynthesisHook = {
  async mounted() {
    await loadP5js();

    this.hookInstance = Object.create(AcademyP5Hooks.SignalSynthesisVisualization);
    this.hookInstance.el = this.el;
    this.hookInstance.pushEvent = (event, data) => this.pushEvent(event, data);
    this.hookInstance.handleEvent = (event, handler) => this.handleEvent(event, handler);

    this.hookInstance.mounted();

    // Register with visualization manager
    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').registerP5Visualization(this.el.id, 'signal-synthesis');
    }

    // Setup performance monitoring
    this.setupPerformanceMonitoring();

    console.log('Academy Signal Synthesis P5.js Hook mounted');
  },

  destroyed() {
    if (this.hookInstance) {
      this.hookInstance.destroyed();
    }

    if (this.performanceTimer) {
      clearInterval(this.performanceTimer);
    }

    // Unregister from visualization manager
    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').unregisterP5Visualization(this.el.id);
    }

    console.log('Academy Signal Synthesis P5.js Hook destroyed');
  },

  setupPerformanceMonitoring() {
    this.frameCount = 0;
    this.lastTime = performance.now();

    this.performanceTimer = setInterval(() => {
      const now = performance.now();
      const deltaTime = now - this.lastTime;
      const frameRate = Math.round((this.frameCount * 1000) / deltaTime);

      // Update performance in visualization manager
      if (window.Alpine) {
        const event = new CustomEvent('p5-performance-update', {
          detail: {
            id: this.el.id,
            frameRate: frameRate,
            memoryUsage: performance.memory ? performance.memory.usedJSHeapSize : 0
          }
        });
        document.dispatchEvent(event);
      }

      // Reset counters
      this.frameCount = 0;
      this.lastTime = now;
    }, 1000);

    // Count frames
    const originalDraw = this.hookInstance.p5Instance?.draw;
    if (originalDraw) {
      this.hookInstance.p5Instance.draw = () => {
        originalDraw();
        this.frameCount++;
      };
    }
  }
};

/**
 * Network Analysis P5.js Hook
 * Interactive network topology visualization for threat hunting
 */
export const AcademyNetworkAnalysisHook = {
  async mounted() {
    await loadP5js();

    this.hookInstance = Object.create(AcademyP5Hooks.NetworkAnalysisVisualization);
    this.hookInstance.el = this.el;
    this.hookInstance.pushEvent = (event, data) => this.pushEvent(event, data);
    this.hookInstance.handleEvent = (event, handler) => this.handleEvent(event, handler);

    this.hookInstance.mounted();

    // Register with visualization manager
    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').registerP5Visualization(this.el.id, 'network-analysis');
    }

    this.setupPerformanceMonitoring();

    console.log('Academy Network Analysis P5.js Hook mounted');
  },

  destroyed() {
    if (this.hookInstance) {
      this.hookInstance.destroyed();
    }

    if (this.performanceTimer) {
      clearInterval(this.performanceTimer);
    }

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').unregisterP5Visualization(this.el.id);
    }

    console.log('Academy Network Analysis P5.js Hook destroyed');
  },

  setupPerformanceMonitoring() {
    this.frameCount = 0;
    this.lastTime = performance.now();

    this.performanceTimer = setInterval(() => {
      const now = performance.now();
      const deltaTime = now - this.lastTime;
      const frameRate = Math.round((this.frameCount * 1000) / deltaTime);

      const event = new CustomEvent('p5-performance-update', {
        detail: {
          id: this.el.id,
          frameRate: frameRate,
          memoryUsage: performance.memory ? performance.memory.usedJSHeapSize : 0
        }
      });
      document.dispatchEvent(event);

      this.frameCount = 0;
      this.lastTime = now;
    }, 1000);

    const originalDraw = this.hookInstance.p5Instance?.draw;
    if (originalDraw) {
      this.hookInstance.p5Instance.draw = () => {
        originalDraw();
        this.frameCount++;
      };
    }
  }
};

/**
 * Data Flow P5.js Hook
 * Interactive data pipeline visualization
 */
export const AcademyDataFlowHook = {
  async mounted() {
    await loadP5js();

    this.hookInstance = Object.create(AcademyP5Hooks.DataFlowVisualization);
    this.hookInstance.el = this.el;
    this.hookInstance.pushEvent = (event, data) => this.pushEvent(event, data);
    this.hookInstance.handleEvent = (event, handler) => this.handleEvent(event, handler);

    this.hookInstance.mounted();

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').registerP5Visualization(this.el.id, 'data-flow');
    }

    this.setupPerformanceMonitoring();

    console.log('Academy Data Flow P5.js Hook mounted');
  },

  destroyed() {
    if (this.hookInstance) {
      this.hookInstance.destroyed();
    }

    if (this.performanceTimer) {
      clearInterval(this.performanceTimer);
    }

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').unregisterP5Visualization(this.el.id);
    }

    console.log('Academy Data Flow P5.js Hook destroyed');
  },

  setupPerformanceMonitoring() {
    this.frameCount = 0;
    this.lastTime = performance.now();

    this.performanceTimer = setInterval(() => {
      const now = performance.now();
      const deltaTime = now - this.lastTime;
      const frameRate = Math.round((this.frameCount * 1000) / deltaTime);

      const event = new CustomEvent('p5-performance-update', {
        detail: {
          id: this.el.id,
          frameRate: frameRate,
          memoryUsage: performance.memory ? performance.memory.usedJSHeapSize : 0
        }
      });
      document.dispatchEvent(event);

      this.frameCount = 0;
      this.lastTime = now;
    }, 1000);

    const originalDraw = this.hookInstance.p5Instance?.draw;
    if (originalDraw) {
      this.hookInstance.p5Instance.draw = () => {
        originalDraw();
        this.frameCount++;
      };
    }
  }
};

/**
 * Learning Progress P5.js Hook
 * Particle system visualization for learning progress and confidence evolution
 */
export const AcademyLearningProgressHook = {
  async mounted() {
    await loadP5js();

    this.hookInstance = Object.create(AcademyP5Hooks.LearningProgressVisualization);
    this.hookInstance.el = this.el;
    this.hookInstance.pushEvent = (event, data) => this.pushEvent(event, data);
    this.hookInstance.handleEvent = (event, handler) => this.handleEvent(event, handler);

    this.hookInstance.mounted();

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').registerP5Visualization(this.el.id, 'learning-progress');
    }

    this.setupPerformanceMonitoring();

    console.log('Academy Learning Progress P5.js Hook mounted');
  },

  destroyed() {
    if (this.hookInstance) {
      this.hookInstance.destroyed();
    }

    if (this.performanceTimer) {
      clearInterval(this.performanceTimer);
    }

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').unregisterP5Visualization(this.el.id);
    }

    console.log('Academy Learning Progress P5.js Hook destroyed');
  },

  setupPerformanceMonitoring() {
    this.frameCount = 0;
    this.lastTime = performance.now();

    this.performanceTimer = setInterval(() => {
      const now = performance.now();
      const deltaTime = now - this.lastTime;
      const frameRate = Math.round((this.frameCount * 1000) / deltaTime);

      const event = new CustomEvent('p5-performance-update', {
        detail: {
          id: this.el.id,
          frameRate: frameRate,
          memoryUsage: performance.memory ? performance.memory.usedJSHeapSize : 0
        }
      });
      document.dispatchEvent(event);

      this.frameCount = 0;
      this.lastTime = now;
    }, 1000);

    const originalDraw = this.hookInstance.p5Instance?.draw;
    if (originalDraw) {
      this.hookInstance.p5Instance.draw = () => {
        originalDraw();
        this.frameCount++;
      };
    }
  }
};

/**
 * Generic P5.js Academy Hook
 * Flexible hook that can load different P5.js visualizations based on data attributes
 */
export const AcademyP5GenericHook = {
  async mounted() {
    await loadP5js();

    const visualizationType = this.el.dataset.p5Type || 'signal-synthesis';
    const hookMap = {
      'signal-synthesis': AcademyP5Hooks.SignalSynthesisVisualization,
      'network-analysis': AcademyP5Hooks.NetworkAnalysisVisualization,
      'data-flow': AcademyP5Hooks.DataFlowVisualization,
      'learning-progress': AcademyP5Hooks.LearningProgressVisualization
    };

    const hookClass = hookMap[visualizationType];
    if (!hookClass) {
      console.error(`Unknown P5.js visualization type: ${visualizationType}`);
      return;
    }

    this.hookInstance = Object.create(hookClass);
    this.hookInstance.el = this.el;
    this.hookInstance.pushEvent = (event, data) => this.pushEvent(event, data);
    this.hookInstance.handleEvent = (event, handler) => this.handleEvent(event, handler);

    this.hookInstance.mounted();

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').registerP5Visualization(this.el.id, visualizationType);
    }

    this.setupPerformanceMonitoring();

    console.log(`Academy P5.js Generic Hook mounted with type: ${visualizationType}`);
  },

  destroyed() {
    if (this.hookInstance) {
      this.hookInstance.destroyed();
    }

    if (this.performanceTimer) {
      clearInterval(this.performanceTimer);
    }

    if (window.Alpine && window.Alpine.store('academy')) {
      window.Alpine.store('academy').unregisterP5Visualization(this.el.id);
    }

    console.log('Academy P5.js Generic Hook destroyed');
  },

  setupPerformanceMonitoring() {
    this.frameCount = 0;
    this.lastTime = performance.now();

    this.performanceTimer = setInterval(() => {
      const now = performance.now();
      const deltaTime = now - this.lastTime;
      const frameRate = Math.round((this.frameCount * 1000) / deltaTime);

      const event = new CustomEvent('p5-performance-update', {
        detail: {
          id: this.el.id,
          frameRate: frameRate,
          memoryUsage: performance.memory ? performance.memory.usedJSHeapSize : 0
        }
      });
      document.dispatchEvent(event);

      this.frameCount = 0;
      this.lastTime = now;
    }, 1000);

    const originalDraw = this.hookInstance.p5Instance?.draw;
    if (originalDraw) {
      this.hookInstance.p5Instance.draw = () => {
        originalDraw();
        this.frameCount++;
      };
    }
  }
};

/**
 * P5.js Manager Hook
 * Manages multiple P5.js instances and global performance optimization
 */
export const AcademyP5ManagerHook = {
  mounted() {
    this.instances = new Map();
    this.globalSettings = {
      quality: 'high',
      performance: 'balanced',
      effects: true,
      maxInstances: 4
    };

    // Listen for performance updates from individual hooks
    document.addEventListener('p5-performance-update', (event) => {
      this.handlePerformanceUpdate(event.detail);
    });

    // Listen for Alpine.js settings updates
    document.addEventListener('p5-settings-updated', (event) => {
      this.updateGlobalSettings(event.detail.settings);
    });

    // Window resize handler
    window.addEventListener('resize', () => {
      this.handleResize();
    });

    console.log('Academy P5.js Manager Hook mounted');
  },

  destroyed() {
    // Cleanup all instances
    this.instances.forEach((instance, id) => {
      if (instance.cleanup) {
        instance.cleanup();
      }
    });

    this.instances.clear();

    console.log('Academy P5.js Manager Hook destroyed');
  },

  handlePerformanceUpdate(data) {
    this.instances.set(data.id, {
      frameRate: data.frameRate,
      memoryUsage: data.memoryUsage,
      lastUpdate: Date.now()
    });

    // Check if performance optimization is needed
    this.optimizePerformance();
  },

  optimizePerformance() {
    const instances = Array.from(this.instances.values());

    if (instances.length === 0) return;

    const avgFrameRate = instances.reduce((sum, instance) => sum + instance.frameRate, 0) / instances.length;
    const totalMemory = instances.reduce((sum, instance) => sum + instance.memoryUsage, 0);

    // Performance thresholds
    const lowFrameRateThreshold = 30;
    const highMemoryThreshold = 100 * 1024 * 1024; // 100MB

    if (avgFrameRate < lowFrameRateThreshold || totalMemory > highMemoryThreshold) {
      // Reduce quality for all instances
      this.globalSettings.quality = 'low';
      this.globalSettings.effects = false;

      this.broadcastGlobalSettings();

      console.warn('P5.js performance optimization triggered', {
        avgFrameRate,
        totalMemory: totalMemory / 1024 / 1024 + 'MB'
      });
    } else if (avgFrameRate > 55 && totalMemory < 50 * 1024 * 1024) {
      // Restore quality if performance is good
      this.globalSettings.quality = 'high';
      this.globalSettings.effects = true;

      this.broadcastGlobalSettings();
    }
  },

  updateGlobalSettings(settings) {
    Object.assign(this.globalSettings, settings);
    this.broadcastGlobalSettings();
  },

  broadcastGlobalSettings() {
    // Send settings to all P5 instances
    window.AcademyP5Instances.forEach((instance, id) => {
      if (instance.updateSettings) {
        instance.updateSettings(this.globalSettings);
      }
    });

    // Dispatch event for Alpine.js components
    document.dispatchEvent(new CustomEvent('p5-global-settings-updated', {
      detail: { settings: this.globalSettings }
    }));
  },

  handleResize() {
    // Notify all P5 instances about resize
    window.AcademyP5Instances.forEach((instance, id) => {
      if (instance.windowResized) {
        instance.windowResized();
      }
    });
  }
};

// Export all hooks for use in main hooks.js
export default {
  AcademySignalSynthesisHook,
  AcademyNetworkAnalysisHook,
  AcademyDataFlowHook,
  AcademyLearningProgressHook,
  AcademyP5GenericHook,
  AcademyP5ManagerHook
};