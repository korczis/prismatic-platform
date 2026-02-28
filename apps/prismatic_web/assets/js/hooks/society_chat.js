/**
 * Society Chat JavaScript Hooks
 *
 * Provides interactive features for IRC-like society chat interface:
 * - Auto-scroll to bottom on new messages
 * - Command history navigation with arrow keys
 * - Message notification sounds
 * - Keyboard shortcuts
 */

export const AutoScroll = {
  mounted() {
    this.scrollToBottom();
    this.observer = new MutationObserver(() => this.scrollToBottom());
    this.observer.observe(this.el, { childList: true, subtree: true });
  },

  updated() {
    this.scrollToBottom();
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  },

  scrollToBottom() {
    // Smooth scroll to bottom with slight delay for DOM update
    requestAnimationFrame(() => {
      this.el.scrollTop = this.el.scrollHeight;
    });
  }
};

export const CommandInput = {
  mounted() {
    this.historyIndex = -1;
    this.currentInput = "";

    this.el.addEventListener("keydown", (e) => this.handleKeyDown(e));
  },

  handleKeyDown(e) {
    switch (e.key) {
      case "ArrowUp":
        e.preventDefault();
        this.pushEvent("navigate_history", { direction: "up" });
        break;

      case "ArrowDown":
        e.preventDefault();
        this.pushEvent("navigate_history", { direction: "down" });
        break;

      case "Tab":
        // Command autocomplete (future enhancement)
        if (this.el.value.startsWith("/")) {
          e.preventDefault();
          this.handleAutocomplete();
        }
        break;

      case "Escape":
        // Clear input
        e.preventDefault();
        this.el.value = "";
        this.pushEvent("update_input", { value: "" });
        break;
    }
  },

  handleAutocomplete() {
    const input = this.el.value.toLowerCase();
    const commands = [
      "/investigate",
      "/assign",
      "/snapshot",
      "/pause",
      "/resume",
      "/status",
      "/help"
    ];

    const matches = commands.filter(cmd => cmd.startsWith(input));

    if (matches.length === 1) {
      this.el.value = matches[0] + " ";
      this.pushEvent("update_input", { value: matches[0] + " " });
    } else if (matches.length > 1) {
      // Show autocomplete suggestions (future enhancement)
      console.debug("Multiple matches:", matches);
    }
  }
};

export const MessageNotifications = {
  mounted() {
    this.lastMessageCount = 0;
    this.soundEnabled = true;

    // Load sound preference from localStorage
    const savedPref = localStorage.getItem("society_chat_sound");
    if (savedPref !== null) {
      this.soundEnabled = savedPref === "true";
    }
  },

  updated() {
    const messages = this.el.querySelectorAll("[data-message]");
    const messageCount = messages.length;

    if (messageCount > this.lastMessageCount && this.soundEnabled) {
      this.playNotificationSound();
    }

    this.lastMessageCount = messageCount;
  },

  playNotificationSound() {
    // Simple notification beep using Web Audio API
    try {
      const audioContext = new (window.AudioContext || window.webkitAudioContext)();
      const oscillator = audioContext.createOscillator();
      const gainNode = audioContext.createGain();

      oscillator.connect(gainNode);
      gainNode.connect(audioContext.destination);

      oscillator.frequency.value = 800;
      oscillator.type = "sine";

      gainNode.gain.setValueAtTime(0.1, audioContext.currentTime);
      gainNode.gain.exponentialRampToValueAtTime(0.01, audioContext.currentTime + 0.1);

      oscillator.start(audioContext.currentTime);
      oscillator.stop(audioContext.currentTime + 0.1);
    } catch (error) {
      console.warn("Could not play notification sound:", error);
    }
  },

  toggleSound() {
    this.soundEnabled = !this.soundEnabled;
    localStorage.setItem("society_chat_sound", this.soundEnabled.toString());
  }
};

export const ProgressVisualization = {
  mounted() {
    this.updateProgressBar();
  },

  updated() {
    this.updateProgressBar();
  },

  updateProgressBar() {
    const progressBar = this.el.querySelector("[data-progress-bar]");
    const progressValue = this.el.dataset.progress || "0";

    if (progressBar) {
      // Smooth progress bar animation
      progressBar.style.transition = "width 0.5s ease-in-out";
      progressBar.style.width = `${progressValue}%`;
    }
  }
};

export const AgentStatus = {
  mounted() {
    this.updateAgentStatus();
  },

  updated() {
    this.updateAgentStatus();
  },

  updateAgentStatus() {
    const agents = this.el.querySelectorAll("[data-agent]");

    agents.forEach(agent => {
      const status = agent.dataset.status;
      const statusBadge = agent.querySelector("[data-status-badge]");

      if (statusBadge) {
        // Add pulse animation for active agents
        if (status === "active" || status === "busy") {
          statusBadge.classList.add("animate-pulse");
        } else {
          statusBadge.classList.remove("animate-pulse");
        }
      }
    });
  }
};

// Export all hooks as a single object
export default {
  AutoScroll,
  CommandInput,
  MessageNotifications,
  ProgressVisualization,
  AgentStatus
};
