/**
 * Academy Interactive Components - Alpine.js powered widgets
 *
 * These components provide rich, interactive experiences for the Prismatic Academy
 * with real-time updates, smooth animations, and deep interconnection support.
 */

// Signal Matrix Visualization Component
document.addEventListener('alpine:init', () => {
  Alpine.data('signalMatrix', () => ({
    signals: [
      { name: 'WHOIS', assessment: 'HIGH RISK', confidence: 85, color: 'red' },
      { name: 'Social', assessment: 'LOW RISK', confidence: 70, color: 'green' },
      { name: 'Technical', assessment: 'MEDIUM RISK', confidence: 60, color: 'yellow' },
      { name: 'Behavioral', assessment: 'HIGH RISK', confidence: 90, color: 'red' }
    ],
    conflicts: [
      { signal1: 'WHOIS', signal2: 'Social', severity: 'high' },
      { signal1: 'Technical', signal2: 'Behavioral', severity: 'medium' }
    ],
    selectedSignal: null,
    animationSpeed: 'duration-300',

    init() {
      // Start real-time updates simulation
      this.startRealTimeUpdates();
    },

    selectSignal(signal) {
      this.selectedSignal = signal;
      this.$dispatch('signal-selected', { signal });
    },

    getSignalColor(assessment) {
      const colors = {
        'HIGH RISK': 'bg-red-500/20 border-red-500 text-red-300',
        'MEDIUM RISK': 'bg-yellow-500/20 border-yellow-500 text-yellow-300',
        'LOW RISK': 'bg-green-500/20 border-green-500 text-green-300'
      };
      return colors[assessment] || 'bg-gray-500/20 border-gray-500 text-gray-300';
    },

    getConflictSeverityColor(severity) {
      const colors = {
        'high': 'border-red-400 bg-red-500/10',
        'medium': 'border-yellow-400 bg-yellow-500/10',
        'low': 'border-green-400 bg-green-500/10'
      };
      return colors[severity] || 'border-gray-400 bg-gray-500/10';
    },

    startRealTimeUpdates() {
      setInterval(() => {
        // Simulate confidence fluctuations
        this.signals.forEach(signal => {
          const variation = (Math.random() - 0.5) * 5; // ±2.5% variation
          signal.confidence = Math.max(0, Math.min(100, signal.confidence + variation));
        });
      }, 2000);
    }
  }));

  // Confidence Tracker Component
  Alpine.data('confidenceTracker', () => ({
    confidenceHistory: [],
    currentConfidence: 50,
    target: 75,
    maxHistory: 20,

    init() {
      this.confidenceHistory = [this.currentConfidence];
      this.startTracking();
    },

    updateConfidence(newConfidence) {
      this.currentConfidence = Math.max(0, Math.min(100, newConfidence));
      this.confidenceHistory.push(this.currentConfidence);

      // Keep only last maxHistory entries
      if (this.confidenceHistory.length > this.maxHistory) {
        this.confidenceHistory.shift();
      }

      this.$dispatch('confidence-updated', {
        confidence: this.currentConfidence,
        history: this.confidenceHistory
      });
    },

    getConfidenceColor() {
      if (this.currentConfidence >= 80) return 'text-green-400';
      if (this.currentConfidence >= 60) return 'text-yellow-400';
      return 'text-red-400';
    },

    getProgressWidth() {
      return `${this.currentConfidence}%`;
    },

    getTargetPosition() {
      return `${this.target}%`;
    },

    startTracking() {
      // Listen for evidence updates from LiveView
      this.$watch('$store.academy.evidence', (evidence) => {
        if (evidence && evidence.confidence) {
          this.updateConfidence(evidence.confidence * 100);
        }
      });
    }
  }));

  // Interconnection Navigator Component
  Alpine.data('interconnectionNav', () => ({
    currentTopic: null,
    relatedTopics: [],
    relatedLabs: [],
    relatedGlossary: [],
    showDetails: false,
    hoveredItem: null,

    init() {
      this.loadInterconnections();
    },

    async loadInterconnections() {
      // Fetch interconnection data from LiveView
      const topicSlug = this.$el.dataset.topic;
      if (topicSlug) {
        try {
          const response = await fetch(`/api/v1/academy/get_interconnections?topic_slug=${topicSlug}`);
          const data = await response.json();
          this.processInterconnections(data);
        } catch (error) {
          console.warn('Failed to load interconnections:', error);
        }
      }
    },

    processInterconnections(data) {
      this.relatedTopics = data.filter(item => item.type === 'topic');
      this.relatedLabs = data.filter(item => item.type === 'labs');
      this.relatedGlossary = data.filter(item => item.type === 'glossary');
    },

    hoverItem(item, type) {
      this.hoveredItem = { item, type };
      this.showPreview(item, type);
    },

    clearHover() {
      this.hoveredItem = null;
    },

    showPreview(item, type) {
      // Show preview tooltip with item details
      this.$dispatch('show-preview', { item, type });
    },

    navigateToItem(item, type) {
      const routes = {
        'topic': `/academy/cases/${item}`,
        'labs': `/labs/experiments/${item}`,
        'glossary': `/glossary/terms/${item}`
      };

      const route = routes[type];
      if (route) {
        this.$dispatch('navigate', { route });
      }
    }
  }));

  // GRACE Framework Wizard Component
  Alpine.data('graceWizard', () => ({
    steps: [
      { id: 'gather', title: 'Gather', description: 'Collect all available signals', completed: false },
      { id: 'reliability', title: 'Reliability', description: 'Assess source credibility', completed: false },
      { id: 'analyze', title: 'Analyze', description: 'Examine conflicts and patterns', completed: false },
      { id: 'correlate', title: 'Correlate', description: 'Find complementary information', completed: false },
      { id: 'evaluate', title: 'Evaluate', description: 'Final assessment with confidence', completed: false }
    ],
    currentStep: 0,
    stepData: {},

    init() {
      this.stepData = {
        gather: { signals: [], notes: '' },
        reliability: { assessments: {}, methodology: '' },
        analyze: { conflicts: [], patterns: [] },
        correlate: { correlations: [], weights: {} },
        evaluate: { assessment: '', confidence: 50, rationale: '' }
      };
    },

    getCurrentStep() {
      return this.steps[this.currentStep];
    },

    canProceed() {
      const step = this.getCurrentStep();
      // Check if current step has minimum required data
      switch (step.id) {
        case 'gather':
          return this.stepData.gather.signals.length > 0;
        case 'reliability':
          return Object.keys(this.stepData.reliability.assessments).length > 0;
        case 'analyze':
          return this.stepData.analyze.conflicts.length > 0 || this.stepData.analyze.patterns.length > 0;
        case 'correlate':
          return this.stepData.correlate.correlations.length > 0;
        case 'evaluate':
          return this.stepData.evaluate.assessment.length > 10;
        default:
          return true;
      }
    },

    nextStep() {
      if (this.canProceed() && this.currentStep < this.steps.length - 1) {
        this.steps[this.currentStep].completed = true;
        this.currentStep++;
        this.$dispatch('step-changed', {
          step: this.getCurrentStep(),
          data: this.stepData
        });
      }
    },

    previousStep() {
      if (this.currentStep > 0) {
        this.currentStep--;
        this.$dispatch('step-changed', {
          step: this.getCurrentStep(),
          data: this.stepData
        });
      }
    },

    goToStep(stepIndex) {
      if (stepIndex >= 0 && stepIndex < this.steps.length) {
        this.currentStep = stepIndex;
        this.$dispatch('step-changed', {
          step: this.getCurrentStep(),
          data: this.stepData
        });
      }
    },

    getStepClass(stepIndex) {
      const step = this.steps[stepIndex];
      if (step.completed) {
        return 'bg-green-600 text-white border-green-600';
      } else if (stepIndex === this.currentStep) {
        return 'bg-blue-600 text-white border-blue-600';
      } else {
        return 'bg-gray-700 text-gray-400 border-gray-600';
      }
    },

    exportMethodology() {
      const methodology = {
        timestamp: new Date().toISOString(),
        steps: this.steps,
        data: this.stepData,
        completion: this.steps.filter(s => s.completed).length / this.steps.length
      };

      this.$dispatch('methodology-exported', { methodology });

      // Download as JSON
      const blob = new Blob([JSON.stringify(methodology, null, 2)], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `grace-methodology-${new Date().toISOString().split('T')[0]}.json`;
      a.click();
      URL.revokeObjectURL(url);
    }
  }));

  // Topic Filter Component
  Alpine.data('topicFilter', () => ({
    filters: {
      search: '',
      category: 'all',
      difficulty: 'all',
      duration: 'all'
    },
    isExpanded: false,
    availableCategories: ['osint', 'security', 'engineering', 'ai', 'compliance', 'formal_methods'],
    availableDifficulties: ['beginner', 'intermediate', 'advanced'],
    availableDurations: [
      { value: 'short', label: 'Short (< 60 min)' },
      { value: 'medium', label: 'Medium (60-120 min)' },
      { value: 'long', label: 'Long (> 120 min)' }
    ],

    init() {
      this.$watch('filters', () => {
        this.applyFilters();
      }, { deep: true });
    },

    applyFilters() {
      this.$dispatch('filters-changed', { filters: this.filters });
    },

    clearFilters() {
      this.filters = {
        search: '',
        category: 'all',
        difficulty: 'all',
        duration: 'all'
      };
    },

    hasActiveFilters() {
      return this.filters.search !== '' ||
             this.filters.category !== 'all' ||
             this.filters.difficulty !== 'all' ||
             this.filters.duration !== 'all';
    },

    toggleExpanded() {
      this.isExpanded = !this.isExpanded;
    }
  }));

  // Real-time Academy Store
  Alpine.store('academy', {
    evidence: null,
    currentTopic: null,
    confidence: 50,

    updateEvidence(evidence) {
      this.evidence = evidence;
      if (evidence.confidence) {
        this.confidence = evidence.confidence * 100;
      }
    },

    setCurrentTopic(topic) {
      this.currentTopic = topic;
    }
  });
});

// CSS Animations and Transitions
const academyStyles = `
<style>
@keyframes pulse-glow {
  0%, 100% { box-shadow: 0 0 5px rgba(59, 130, 246, 0.5); }
  50% { box-shadow: 0 0 15px rgba(59, 130, 246, 0.8); }
}

.academy-pulse {
  animation: pulse-glow 2s infinite;
}

@keyframes confidence-grow {
  from { width: 0%; }
  to { width: var(--target-width); }
}

.confidence-bar {
  animation: confidence-grow 1s ease-out;
}

@keyframes fade-in-up {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.fade-in-up {
  animation: fade-in-up 0.3s ease-out;
}

@keyframes interconnect-line {
  from { stroke-dashoffset: 100; }
  to { stroke-dashoffset: 0; }
}

.interconnect-path {
  stroke-dasharray: 5,5;
  animation: interconnect-line 1s ease-in-out infinite;
}
</style>
`;

// Inject styles
document.head.insertAdjacentHTML('beforeend', academyStyles);