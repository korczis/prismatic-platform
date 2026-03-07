/**
 * Crisis Video Player JavaScript Hook
 *
 * Provides interactive video playback with decision points,
 * time tracking, and real-time communication with LiveView.
 */
export const CrisisVideoPlayer = {
  mounted() {
    console.log("Crisis Video Player mounted");

    this.video = this.el.querySelector('#scenario-video');
    this.userId = this.el.dataset.userId;
    this.scenarioId = this.el.dataset.scenarioId;

    // State tracking
    this.decisionTimer = null;
    this.currentSegment = null;
    this.segmentStartTime = null;
    this.isDecisionActive = false;
    this.playbackStartTime = Date.now();

    this.setupVideoEvents();
    this.setupPhoenixEvents();

    // Initialize video
    this.initializeVideo();
  },

  setupVideoEvents() {
    if (!this.video) {
      console.error("Video element not found");
      return;
    }

    // Video ready event
    this.video.addEventListener('loadedmetadata', () => {
      console.log("Video metadata loaded");
      this.pushEvent("video_ready", {
        duration: this.video.duration,
        userId: this.userId,
        scenarioId: this.scenarioId
      });
    });

    // Time update for decision point detection
    this.video.addEventListener('timeupdate', () => {
      if (!this.isDecisionActive) {
        this.pushEvent("video_timeupdate", {
          currentTime: this.video.currentTime,
          duration: this.video.duration,
          userId: this.userId
        });
      }
    });

    // Video ended
    this.video.addEventListener('ended', () => {
      console.log("Video segment ended");
      this.pushEvent("segment_completed", {
        segmentId: this.currentSegment?.id,
        completionTime: Date.now() - (this.segmentStartTime || Date.now()),
        userId: this.userId
      });
    });

    // Video pause/play events for analytics
    this.video.addEventListener('pause', () => {
      this.recordPlaybackEvent('pause', {
        currentTime: this.video.currentTime,
        timestamp: Date.now()
      });
    });

    this.video.addEventListener('play', () => {
      this.recordPlaybackEvent('play', {
        currentTime: this.video.currentTime,
        timestamp: Date.now()
      });
    });

    // Video seeking events
    this.video.addEventListener('seeking', () => {
      this.recordPlaybackEvent('seeking', {
        currentTime: this.video.currentTime,
        timestamp: Date.now()
      });
    });

    // Error handling
    this.video.addEventListener('error', (e) => {
      console.error("Video error:", e);
      this.pushEvent("video_error", {
        error: e.message,
        code: e.code,
        userId: this.userId
      });
    });
  },

  setupPhoenixEvents() {
    // Load next video segment
    this.handleEvent("load_next_segment", (data) => {
      console.log("Loading next segment:", data);
      this.loadSegment(data.segment_index);
    });

    // Show decision overlay
    this.handleEvent("show_decision", (data) => {
      console.log("Showing decision overlay:", data);
      this.showDecisionOverlay(data);
    });

    // Hide decision overlay
    this.handleEvent("hide_decision", () => {
      console.log("Hiding decision overlay");
      this.hideDecisionOverlay();
    });

    // Decision timeout
    this.handleEvent("decision_timeout", (data) => {
      console.log("Decision timeout:", data);
      this.handleDecisionTimeout(data);
    });

    // Timer update
    this.handleEvent("timer_update", (data) => {
      this.updateDecisionTimer(data.time_remaining);
    });

    // Restart scenario
    this.handleEvent("restart_scenario", () => {
      console.log("Restarting scenario");
      this.restartScenario();
    });
  },

  initializeVideo() {
    // Set initial playback parameters
    if (this.video) {
      this.video.preload = 'metadata';
      this.video.controls = true;

      // Mark segment start time
      this.segmentStartTime = Date.now();

      console.log("Video initialized for user:", this.userId);
    }
  },

  loadSegment(segmentIndex) {
    if (!this.video) return;

    // This would typically fetch segment data from the server
    // For now, we'll trigger the segment load event
    this.segmentStartTime = Date.now();
    this.isDecisionActive = false;

    // Clear any active decision timers
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
      this.decisionTimer = null;
    }

    // Resume video playback
    if (this.video.paused) {
      this.video.play().catch(e => {
        console.warn("Auto-play failed:", e);
      });
    }

    this.recordPlaybackEvent('segment_loaded', {
      segmentIndex: segmentIndex,
      timestamp: Date.now()
    });
  },

  showDecisionOverlay(data) {
    // Pause the video
    this.video.pause();
    this.isDecisionActive = true;

    // Start decision timer
    this.startDecisionTimer(data.timeLimit || 30);

    // Record decision point reached
    this.recordPlaybackEvent('decision_point_reached', {
      options: data.options?.length || 0,
      timeLimit: data.timeLimit,
      timestamp: Date.now()
    });
  },

  hideDecisionOverlay() {
    this.isDecisionActive = false;

    // Clear decision timer
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
      this.decisionTimer = null;
    }

    // Resume video playback
    if (this.video.paused) {
      this.video.play().catch(e => {
        console.warn("Auto-play failed after decision:", e);
      });
    }
  },

  startDecisionTimer(timeLimit) {
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
    }

    let remaining = timeLimit;
    const totalTime = timeLimit;

    this.decisionTimer = setInterval(() => {
      remaining -= 1;

      const percentage = Math.max(0, (remaining / totalTime) * 100);

      this.pushEvent("update_timer", {
        time_remaining: percentage,
        seconds_remaining: remaining
      });

      if (remaining <= 0) {
        clearInterval(this.decisionTimer);
        this.decisionTimer = null;

        // Trigger timeout
        this.pushEvent("decision_timeout", {
          userId: this.userId,
          timestamp: Date.now()
        });
      }
    }, 1000);
  },

  handleDecisionTimeout(data) {
    this.isDecisionActive = false;

    // Clear timer
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
      this.decisionTimer = null;
    }

    this.recordPlaybackEvent('decision_timeout', {
      defaultOption: data.defaultOption,
      timestamp: Date.now()
    });
  },

  updateDecisionTimer(percentage) {
    // Update timer visualization
    const timerBars = this.el.querySelectorAll('.timer-bar');
    timerBars.forEach(bar => {
      bar.style.width = percentage + '%';
    });
  },

  restartScenario() {
    // Reset video to beginning
    if (this.video) {
      this.video.currentTime = 0;
      this.video.pause();
    }

    // Clear all timers
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
      this.decisionTimer = null;
    }

    // Reset state
    this.isDecisionActive = false;
    this.segmentStartTime = Date.now();
    this.playbackStartTime = Date.now();

    this.recordPlaybackEvent('scenario_restarted', {
      timestamp: Date.now()
    });
  },

  recordPlaybackEvent(eventType, eventData) {
    // Send playback events to server for analytics
    this.pushEvent("playback_event", {
      eventType: eventType,
      eventData: eventData,
      userId: this.userId,
      scenarioId: this.scenarioId,
      sessionTime: Date.now() - this.playbackStartTime
    });
  },

  // Utility methods
  getCurrentVideoState() {
    if (!this.video) return null;

    return {
      currentTime: this.video.currentTime,
      duration: this.video.duration,
      paused: this.video.paused,
      ended: this.video.ended,
      volume: this.video.volume,
      playbackRate: this.video.playbackRate
    };
  },

  setVideoSource(src) {
    if (!this.video) return;

    console.log("Setting video source:", src);
    this.video.src = src;
    this.video.load();
  },

  // Analytics helpers
  getViewingStats() {
    return {
      sessionDuration: Date.now() - this.playbackStartTime,
      currentSegmentTime: this.segmentStartTime ? Date.now() - this.segmentStartTime : 0,
      videoState: this.getCurrentVideoState(),
      decisionActive: this.isDecisionActive
    };
  },

  // Cleanup
  destroyed() {
    console.log("Crisis Video Player destroyed");

    // Clear any active timers
    if (this.decisionTimer) {
      clearInterval(this.decisionTimer);
    }

    // Remove video event listeners
    if (this.video) {
      // Clean up event listeners
      const events = ['loadedmetadata', 'timeupdate', 'ended', 'pause', 'play', 'seeking', 'error'];
      events.forEach(event => {
        this.video.removeEventListener(event, () => {});
      });
    }

    // Send session end analytics
    this.recordPlaybackEvent('session_ended', {
      totalDuration: Date.now() - this.playbackStartTime,
      timestamp: Date.now()
    });
  }
};

// Additional helper functions for video scenario management
export const VideoScenarioHelpers = {
  /**
   * Format time in MM:SS format
   */
  formatTime(seconds) {
    const mins = Math.floor(seconds / 60);
    const secs = Math.floor(seconds % 60);
    return `${mins}:${secs.toString().padStart(2, '0')}`;
  },

  /**
   * Calculate decision response time
   */
  calculateResponseTime(startTime, endTime = Date.now()) {
    return Math.max(0, endTime - startTime);
  },

  /**
   * Generate decision confidence based on response time
   */
  generateConfidenceScore(responseTime, timeLimit) {
    // Faster decisions (within 50% of time limit) get higher confidence
    const normalizedTime = responseTime / (timeLimit * 1000); // Convert to seconds

    if (normalizedTime <= 0.5) {
      return Math.max(0.7, 1.0 - (normalizedTime * 0.3));
    } else {
      return Math.max(0.3, 0.7 - ((normalizedTime - 0.5) * 0.8));
    }
  },

  /**
   * Validate video element and source
   */
  validateVideo(videoElement) {
    if (!videoElement) {
      throw new Error("Video element not found");
    }

    if (!videoElement.src && !videoElement.querySelector('source')) {
      throw new Error("No video source specified");
    }

    return true;
  }
};

// Export for use in other modules
export default {
  CrisisVideoPlayer,
  VideoScenarioHelpers
};