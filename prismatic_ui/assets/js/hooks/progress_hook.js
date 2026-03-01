/**
 * Progress Hook for Phoenix LiveView integration
 *
 * This hook manages progress indicators, loading states, and progress tracking
 * with smooth animations and real-time updates.
 *
 * Features:
 * - Animated progress bars with easing
 * - Circular progress indicators
 * - Multi-step progress tracking
 * - Real-time progress updates
 * - Progress state management
 * - Customizable animations and themes
 *
 * Events handled:
 * - update_progress: Update progress value
 * - set_progress_state: Change progress state (loading, success, error)
 * - reset_progress: Reset to initial state
 * - complete_progress: Mark as complete
 */

const ProgressHook = {
  mounted() {
    this.currentProgress = 0;
    this.targetProgress = 0;
    this.progressState = 'idle';
    this.animationFrameId = null;

    this.initializeProgress();
    this.setupEventHandlers();
  },

  updated() {
    this.updateProgressDisplay();
  },

  destroyed() {
    this.cleanup();
  },

  // Initialize progress elements
  initializeProgress() {
    this.progressBar = this.el.querySelector('[data-progress-bar]');
    this.progressCircle = this.el.querySelector('[data-progress-circle]');
    this.progressText = this.el.querySelector('[data-progress-text]');
    this.progressSteps = this.el.querySelectorAll('[data-progress-step]');

    // Set initial state
    this.updateProgressDisplay();
  },

  // Setup Phoenix LiveView event handlers
  setupEventHandlers() {
    this.handleEvent("update_progress", (params) => {
      this.updateProgress(params);
    });

    this.handleEvent("set_progress_state", (params) => {
      this.setProgressState(params.state, params.message);
    });

    this.handleEvent("reset_progress", () => {
      this.resetProgress();
    });

    this.handleEvent("complete_progress", (params) => {
      this.completeProgress(params.message);
    });

    this.handleEvent("start_progress", (params) => {
      this.startProgress(params);
    });
  },

  // Update progress value with animation
  updateProgress({ value, message, duration = 800 }) {
    this.targetProgress = Math.max(0, Math.min(100, value));

    if (message) {
      this.updateProgressText(message);
    }

    this.animateProgress(duration);
  },

  // Animate progress change
  animateProgress(duration) {
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
    }

    const startProgress = this.currentProgress;
    const progressDiff = this.targetProgress - startProgress;
    const startTime = performance.now();

    const animate = (currentTime) => {
      const elapsed = currentTime - startTime;
      const progress = Math.min(elapsed / duration, 1);

      // Easing function (ease-out-cubic)
      const easeOutCubic = 1 - Math.pow(1 - progress, 3);

      this.currentProgress = startProgress + (progressDiff * easeOutCubic);
      this.updateProgressDisplay();

      if (progress < 1) {
        this.animationFrameId = requestAnimationFrame(animate);
      } else {
        this.currentProgress = this.targetProgress;
        this.updateProgressDisplay();
        this.animationFrameId = null;

        // Dispatch completion event if at 100%
        if (this.currentProgress >= 100 && this.progressState !== 'complete') {
          this.dispatchProgressEvent('progress:complete');
        }
      }
    };

    this.animationFrameId = requestAnimationFrame(animate);
  },

  // Set progress state (idle, loading, success, error, complete)
  setProgressState(state, message) {
    this.progressState = state;

    if (message) {
      this.updateProgressText(message);
    }

    this.updateProgressStateClasses();
    this.updateProgressStateIcon();

    // Dispatch state change event
    this.dispatchProgressEvent('progress:state_changed', { state, message });
  },

  // Start progress tracking
  startProgress({ message = 'Loading...', indeterminate = false }) {
    this.setProgressState('loading', message);

    if (indeterminate) {
      this.startIndeterminateAnimation();
    } else {
      this.updateProgress({ value: 0 });
    }
  },

  // Reset progress to initial state
  resetProgress() {
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }

    this.currentProgress = 0;
    this.targetProgress = 0;
    this.progressState = 'idle';

    this.updateProgressDisplay();
    this.updateProgressStateClasses();
    this.stopIndeterminateAnimation();

    this.dispatchProgressEvent('progress:reset');
  },

  // Complete progress
  completeProgress(message = 'Complete!') {
    this.updateProgress({ value: 100, duration: 300 });
    this.setProgressState('complete', message);

    // Auto-hide after delay if configured
    const autoHideDelay = this.el.dataset.autoHideDelay;
    if (autoHideDelay) {
      setTimeout(() => {
        this.hideProgress();
      }, parseInt(autoHideDelay));
    }
  },

  // Update progress display elements
  updateProgressDisplay() {
    const progress = this.currentProgress;

    // Update progress bar
    if (this.progressBar) {
      this.progressBar.style.width = `${progress}%`;
    }

    // Update circular progress
    if (this.progressCircle) {
      this.updateCircularProgress(progress);
    }

    // Update progress text
    if (this.progressText && this.progressState !== 'loading') {
      const textValue = this.el.dataset.showPercentage !== 'false' ?
        `${Math.round(progress)}%` : '';

      if (textValue && !this.progressText.textContent.includes('%')) {
        this.progressText.textContent = textValue;
      }
    }

    // Update step indicators
    if (this.progressSteps.length > 0) {
      this.updateStepProgress(progress);
    }
  },

  // Update circular progress indicator
  updateCircularProgress(progress) {
    const circle = this.progressCircle.querySelector('circle:last-child');
    if (!circle) return;

    const radius = circle.r.baseVal.value;
    const circumference = 2 * Math.PI * radius;
    const offset = circumference - (progress / 100) * circumference;

    circle.style.strokeDasharray = circumference;
    circle.style.strokeDashoffset = offset;
  },

  // Update step-based progress
  updateStepProgress(progress) {
    const totalSteps = this.progressSteps.length;
    const activeSteps = Math.floor((progress / 100) * totalSteps);

    this.progressSteps.forEach((step, index) => {
      const isActive = index < activeSteps;
      const isCurrent = index === activeSteps && progress < 100;

      step.classList.toggle('active', isActive);
      step.classList.toggle('current', isCurrent);
      step.classList.toggle('completed', isActive && !isCurrent);
    });
  },

  // Update progress state classes
  updateProgressStateClasses() {
    const stateClasses = ['idle', 'loading', 'success', 'error', 'complete'];

    stateClasses.forEach(state => {
      this.el.classList.toggle(`progress-${state}`, this.progressState === state);
    });
  },

  // Update progress state icon
  updateProgressStateIcon() {
    const iconContainer = this.el.querySelector('[data-progress-icon]');
    if (!iconContainer) return;

    const icons = {
      loading: this.getLoadingIcon(),
      success: this.getSuccessIcon(),
      error: this.getErrorIcon(),
      complete: this.getCompleteIcon()
    };

    const icon = icons[this.progressState];
    if (icon) {
      iconContainer.innerHTML = icon;
      iconContainer.style.display = 'block';
    } else {
      iconContainer.style.display = 'none';
    }
  },

  // Update progress text
  updateProgressText(message) {
    if (this.progressText) {
      this.progressText.textContent = message;
    }
  },

  // Start indeterminate animation
  startIndeterminateAnimation() {
    if (this.progressBar) {
      this.progressBar.classList.add('indeterminate');
    }
    if (this.progressCircle) {
      this.progressCircle.classList.add('indeterminate');
    }
  },

  // Stop indeterminate animation
  stopIndeterminateAnimation() {
    if (this.progressBar) {
      this.progressBar.classList.remove('indeterminate');
    }
    if (this.progressCircle) {
      this.progressCircle.classList.remove('indeterminate');
    }
  },

  // Hide progress indicator
  hideProgress() {
    this.el.style.opacity = '0';
    this.el.style.transform = 'translateY(-10px)';

    setTimeout(() => {
      this.el.style.display = 'none';
    }, 300);
  },

  // Show progress indicator
  showProgress() {
    this.el.style.display = 'block';
    requestAnimationFrame(() => {
      this.el.style.opacity = '1';
      this.el.style.transform = 'translateY(0)';
    });
  },

  // Get loading icon SVG
  getLoadingIcon() {
    return `
      <svg class="w-5 h-5 text-blue-500 animate-spin" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"></path>
      </svg>
    `;
  },

  // Get success icon SVG
  getSuccessIcon() {
    return `
      <svg class="w-5 h-5 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"></path>
      </svg>
    `;
  },

  // Get error icon SVG
  getErrorIcon() {
    return `
      <svg class="w-5 h-5 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"></path>
      </svg>
    `;
  },

  // Get complete icon SVG
  getCompleteIcon() {
    return `
      <svg class="w-5 h-5 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
      </svg>
    `;
  },

  // Dispatch custom progress events
  dispatchProgressEvent(eventName, detail = {}) {
    const event = new CustomEvent(eventName, {
      detail: {
        progress: this.currentProgress,
        state: this.progressState,
        ...detail
      },
      bubbles: true,
      cancelable: true
    });
    this.el.dispatchEvent(event);
  },

  // Cleanup on destroy
  cleanup() {
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }

    this.stopIndeterminateAnimation();
  }
};

export default ProgressHook;