/**
 * Academy Dashboard - Interactive Dashboard Component
 *
 * Provides interactive features for the Academy dashboard including
 * interconnection visualization, learning path recommendations, and
 * real-time progress tracking.
 */

document.addEventListener('alpine:init', () => {
  Alpine.data('academyDashboard', () => ({
    // Dashboard State
    interconnectionCount: 0,
    recommendedPath: [],
    showRecommendations: false,
    interconnectionViewEnabled: false,

    // Loading States
    loadingInterconnections: false,
    loadingRecommendations: false,

    // Error States
    interconnectionError: null,
    recommendationError: null,

    init() {
      // Initialize dashboard
      console.debug('Academy Dashboard initialized');
      this.loadInterconnections();
      this.setupEventListeners();
    },

    async loadInterconnections() {
      this.loadingInterconnections = true;
      this.interconnectionError = null;

      try {
        // Fetch interconnection data from the Academy API
        const response = await fetch('/api/v1/academy/get_interconnections');

        if (!response.ok) {
          throw new Error(`HTTP ${response.status}: ${response.statusText}`);
        }

        const data = await response.json();

        // Update interconnection state
        this.interconnectionCount = data.total_count || 0;
        this.processInterconnections(data);

        // Load learning path recommendations
        await this.loadRecommendations();

      } catch (error) {
        console.error('Failed to load interconnections:', error);
        this.interconnectionError = error.message;
        this.interconnectionCount = 0;
      } finally {
        this.loadingInterconnections = false;
      }
    },

    async loadRecommendations() {
      this.loadingRecommendations = true;
      this.recommendationError = null;

      try {
        // Fetch learning path recommendations
        const response = await fetch('/api/v1/academy/get_recommendations?user_id=current');

        if (response.ok) {
          const data = await response.json();
          this.recommendedPath = data.recommendations?.slice(0, 5) || [];
        } else {
          // Fallback to sample recommendations
          this.recommendedPath = this.generateSampleRecommendations();
        }

      } catch (error) {
        console.warn('Failed to load recommendations, using fallback:', error);
        this.recommendedPath = this.generateSampleRecommendations();
        this.recommendationError = error.message;
      } finally {
        this.loadingRecommendations = false;
      }
    },

    processInterconnections(data) {
      // Process interconnection data for visualization
      if (data.recommendations) {
        this.interconnectionCount = data.recommendations.length;
      }

      // Trigger interconnection visualization update
      this.$dispatch('interconnections-loaded', {
        count: this.interconnectionCount,
        data: data
      });
    },

    generateSampleRecommendations() {
      // Fallback learning path recommendations
      return [
        { title: 'OSINT Signal Synthesis', slug: 'osint-signal-synthesis', type: 'topic' },
        { title: 'Social Media Intelligence', slug: 'social-media-osint', type: 'topic' },
        { title: 'Advanced Threat Hunting', slug: 'advanced-threat-hunting', type: 'topic' },
        { title: 'API Security Analysis', slug: 'api-security-analysis', type: 'topic' },
        { title: 'Business Logic Testing', slug: 'business-logic-testing', type: 'lab' }
      ];
    },

    toggleInterconnectionView() {
      this.interconnectionViewEnabled = !this.interconnectionViewEnabled;

      // Dispatch event for other components to react
      this.$dispatch('interconnection-view-toggled', {
        enabled: this.interconnectionViewEnabled
      });

      // Update visual indicators
      if (this.interconnectionViewEnabled) {
        this.enableInterconnectionHighlights();
      } else {
        this.disableInterconnectionHighlights();
      }
    },

    enableInterconnectionHighlights() {
      // Add interconnection visual effects
      const topicCards = document.querySelectorAll('[data-topic-card]');

      topicCards.forEach(card => {
        card.classList.add('interconnection-highlight');

        // Add hover effects for interconnections
        card.addEventListener('mouseenter', this.showInterconnections);
        card.addEventListener('mouseleave', this.hideInterconnections);
      });
    },

    disableInterconnectionHighlights() {
      // Remove interconnection visual effects
      const topicCards = document.querySelectorAll('[data-topic-card]');

      topicCards.forEach(card => {
        card.classList.remove('interconnection-highlight');
        card.removeEventListener('mouseenter', this.showInterconnections);
        card.removeEventListener('mouseleave', this.hideInterconnections);
      });

      // Hide any visible interconnection lines
      this.hideAllInterconnections();
    },

    showInterconnections(event) {
      if (!this.interconnectionViewEnabled) return;

      const topicSlug = event.currentTarget.dataset.topicSlug;

      if (topicSlug) {
        // Highlight related topics
        this.highlightRelatedTopics(topicSlug);

        // Show interconnection lines (if implemented)
        this.drawInterconnectionLines(topicSlug);
      }
    },

    hideInterconnections(event) {
      // Remove highlights and lines
      this.removeRelatedHighlights();
      this.hideInterconnectionLines();
    },

    highlightRelatedTopics(topicSlug) {
      // Find and highlight related topics based on interconnections
      const relatedSlugs = this.getRelatedTopics(topicSlug);

      relatedSlugs.forEach(slug => {
        const relatedCard = document.querySelector(`[data-topic-slug="${slug}"]`);
        if (relatedCard) {
          relatedCard.classList.add('interconnection-related');
        }
      });
    },

    removeRelatedHighlights() {
      const highlightedCards = document.querySelectorAll('.interconnection-related');
      highlightedCards.forEach(card => {
        card.classList.remove('interconnection-related');
      });
    },

    getRelatedTopics(topicSlug) {
      // Get related topics from interconnection data
      // This would be populated from the actual interconnection engine
      const relationMap = {
        'osint-signal-synthesis': ['social-media-osint', 'advanced-threat-hunting'],
        'social-media-osint': ['osint-signal-synthesis', 'api-security-analysis'],
        'advanced-threat-hunting': ['osint-signal-synthesis', 'api-security-analysis'],
        'api-security-analysis': ['social-media-osint', 'advanced-threat-hunting']
      };

      return relationMap[topicSlug] || [];
    },

    drawInterconnectionLines(topicSlug) {
      // This would implement SVG line drawing between connected topics
      // For now, we'll use CSS-based visual connections
      const sourceCard = document.querySelector(`[data-topic-slug="${topicSlug}"]`);
      const relatedSlugs = this.getRelatedTopics(topicSlug);

      relatedSlugs.forEach(slug => {
        const targetCard = document.querySelector(`[data-topic-slug="${slug}"]`);
        if (sourceCard && targetCard) {
          this.createConnectionLine(sourceCard, targetCard);
        }
      });
    },

    createConnectionLine(sourceElement, targetElement) {
      // Create a visual connection line between two elements
      const line = document.createElement('div');
      line.className = 'interconnection-line';

      // Calculate positions
      const sourceRect = sourceElement.getBoundingClientRect();
      const targetRect = targetElement.getBoundingClientRect();

      // Position the line (simplified implementation)
      line.style.position = 'absolute';
      line.style.left = `${sourceRect.right}px`;
      line.style.top = `${sourceRect.top + sourceRect.height / 2}px`;
      line.style.width = `${targetRect.left - sourceRect.right}px`;
      line.style.height = '2px';
      line.style.background = 'linear-gradient(90deg, rgba(59, 130, 246, 0.8), rgba(59, 130, 246, 0.3))';
      line.style.zIndex = '10';
      line.style.pointerEvents = 'none';

      document.body.appendChild(line);

      // Store reference for cleanup
      if (!this.interconnectionLines) {
        this.interconnectionLines = [];
      }
      this.interconnectionLines.push(line);
    },

    hideInterconnectionLines() {
      if (this.interconnectionLines) {
        this.interconnectionLines.forEach(line => {
          if (line.parentNode) {
            line.parentNode.removeChild(line);
          }
        });
        this.interconnectionLines = [];
      }
    },

    hideAllInterconnections() {
      this.removeRelatedHighlights();
      this.hideInterconnectionLines();
    },

    setupEventListeners() {
      // Listen for LiveView events
      this.$el.addEventListener('phx:interconnections-updated', (event) => {
        this.interconnectionCount = event.detail.count || 0;
        this.processInterconnections(event.detail);
      });

      // Listen for topic filtering events
      this.$el.addEventListener('phx:topics-filtered', (event) => {
        // Reapply interconnection highlights if enabled
        if (this.interconnectionViewEnabled) {
          setTimeout(() => this.enableInterconnectionHighlights(), 100);
        }
      });

      // Listen for resize events to redraw lines
      window.addEventListener('resize', () => {
        if (this.interconnectionViewEnabled) {
          this.hideInterconnectionLines();
          // Redraw would happen on next hover
        }
      });
    },

    // Utility methods
    formatNumber(num) {
      if (num >= 1000) {
        return (num / 1000).toFixed(1) + 'k';
      }
      return num.toString();
    },

    truncateText(text, maxLength = 50) {
      if (text.length <= maxLength) return text;
      return text.substring(0, maxLength) + '...';
    },

    // Error handling
    retryLoadInterconnections() {
      this.interconnectionError = null;
      this.loadInterconnections();
    },

    retryLoadRecommendations() {
      this.recommendationError = null;
      this.loadRecommendations();
    }
  }));
});

// CSS animations and styles
const academyDashboardStyles = `
<style>
.interconnection-highlight {
  transition: all 0.3s ease;
  position: relative;
}

.interconnection-highlight:hover {
  transform: translateY(-2px);
  box-shadow: 0 10px 25px rgba(59, 130, 246, 0.2);
  border-color: rgba(59, 130, 246, 0.5);
}

.interconnection-related {
  border-color: rgba(34, 197, 94, 0.6) !important;
  box-shadow: 0 0 15px rgba(34, 197, 94, 0.3);
  transform: scale(1.02);
  z-index: 5;
  position: relative;
}

.interconnection-line {
  transition: opacity 0.3s ease;
  opacity: 0;
  animation: drawLine 0.5s ease-out forwards;
}

@keyframes drawLine {
  from {
    opacity: 0;
    width: 0;
  }
  to {
    opacity: 1;
    width: var(--line-width);
  }
}

@keyframes pulse-interconnection {
  0%, 100% {
    box-shadow: 0 0 5px rgba(59, 130, 246, 0.5);
  }
  50% {
    box-shadow: 0 0 15px rgba(59, 130, 246, 0.8), 0 0 25px rgba(59, 130, 246, 0.3);
  }
}

.interconnection-pulse {
  animation: pulse-interconnection 2s infinite;
}

/* Loading states */
.loading-interconnections {
  opacity: 0.6;
  pointer-events: none;
}

.loading-interconnections::after {
  content: '';
  position: absolute;
  top: 50%;
  left: 50%;
  width: 20px;
  height: 20px;
  border: 2px solid rgba(59, 130, 246, 0.3);
  border-top: 2px solid rgb(59, 130, 246);
  border-radius: 50%;
  transform: translate(-50%, -50%);
  animation: spin 1s linear infinite;
}

@keyframes spin {
  0% { transform: translate(-50%, -50%) rotate(0deg); }
  100% { transform: translate(-50%, -50%) rotate(360deg); }
}

/* Error states */
.interconnection-error {
  border: 1px solid rgba(239, 68, 68, 0.5);
  background: rgba(239, 68, 68, 0.1);
}

.error-message {
  color: rgb(248, 113, 113);
  font-size: 0.875rem;
  margin-top: 0.5rem;
}

/* Responsive adjustments */
@media (max-width: 768px) {
  .interconnection-line {
    display: none; /* Hide lines on mobile for performance */
  }

  .interconnection-highlight:hover {
    transform: none; /* Disable transform on mobile */
  }
}
</style>
`;

// Inject styles
document.head.insertAdjacentHTML('beforeend', academyDashboardStyles);