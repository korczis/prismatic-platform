(function (global, factory) {
  typeof exports === 'object' && typeof module !== 'undefined' ? factory(exports, require('chart.js/auto')) :
  typeof define === 'function' && define.amd ? define(['exports', 'chart.js/auto'], factory) :
  (global = typeof globalThis !== 'undefined' ? globalThis : global || self, factory(global.PrismaticUI = {}, global.Chart));
})(this, (function (exports, Chart) { 'use strict';

  /**
   * Chart Hook for Phoenix LiveView integration with Chart.js
   *
   * This hook manages Chart.js instances for PrismaticUI chart components,
   * providing real-time updates, responsive behavior, and proper cleanup.
   *
   * Features:
   * - Real-time data streaming from LiveView
   * - Responsive chart resizing
   * - Smooth animations and transitions
   * - Memory leak prevention with proper cleanup
   * - Error handling and fallback states
   *
   * Events handled:
   * - update_chart: Update chart data and labels
   * - refresh_chart: Force chart refresh
   * - export_chart: Export chart as image
   * - toggle_realtime: Toggle real-time updates
   */


  const ChartHook = {
    mounted() {
      this.chart = null;
      this.realtimeEnabled = false;
      this.updateQueue = [];
      this.isUpdating = false;

      try {
        this.initChart();
        this.setupEventHandlers();
        this.setupResizeObserver();
      } catch (error) {
        console.error('Failed to initialize chart:', error);
        this.showErrorState();
      }
    },

    updated() {
      if (!this.chart) {
        this.initChart();
        return;
      }

      try {
        const newConfig = this.getChartConfig();
        if (this.configChanged(newConfig)) {
          this.updateChartConfig(newConfig);
        }
      } catch (error) {
        console.error('Failed to update chart:', error);
      }
    },

    destroyed() {
      this.cleanup();
    },

    // Initialize Chart.js instance
    initChart() {
      const canvas = this.el.querySelector('canvas');
      if (!canvas) {
        throw new Error('Canvas element not found');
      }

      const ctx = canvas.getContext('2d');
      const config = this.getChartConfig();

      // Add default options for better UX
      const enhancedConfig = this.enhanceConfig(config);

      this.chart = new Chart(ctx, enhancedConfig);
      this.originalConfig = JSON.parse(JSON.stringify(enhancedConfig));
    },

    // Get chart configuration from data attribute
    getChartConfig() {
      try {
        const configStr = this.el.dataset.chartConfig;
        return JSON.parse(configStr);
      } catch (error) {
        throw new Error('Invalid chart configuration: ' + error.message);
      }
    },

    // Enhance chart config with PrismaticUI defaults
    enhanceConfig(config) {
      return {
        ...config,
        options: {
          ...config.options,
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            ...config.options?.plugins,
            legend: {
              ...config.options?.plugins?.legend,
              labels: {
                ...config.options?.plugins?.legend?.labels,
                color: '#D1D5DB',
                font: {
                  size: 12,
                  ...config.options?.plugins?.legend?.labels?.font
                }
              }
            },
            tooltip: {
              backgroundColor: 'rgba(17, 24, 39, 0.95)',
              titleColor: '#F9FAFB',
              bodyColor: '#F9FAFB',
              borderColor: '#4F46E5',
              borderWidth: 1,
              cornerRadius: 8,
              padding: 12,
              ...config.options?.plugins?.tooltip
            }
          },
          scales: this.enhanceScales(config.options?.scales || {}),
          animation: {
            duration: 800,
            easing: 'easeInOutQuart',
            ...config.options?.animation
          }
        }
      };
    },

    // Enhance scales for dark theme
    enhanceScales(scales) {
      const enhancedScales = {};

      for (const [axis, scaleConfig] of Object.entries(scales)) {
        enhancedScales[axis] = {
          ...scaleConfig,
          grid: {
            color: 'rgba(255, 255, 255, 0.1)',
            ...scaleConfig.grid
          },
          ticks: {
            color: '#9CA3AF',
            font: { size: 11 },
            ...scaleConfig.ticks
          }
        };
      }

      return enhancedScales;
    },

    // Setup Phoenix LiveView event handlers
    setupEventHandlers() {
      // Real-time data updates
      this.handleEvent("update_chart", ({data, labels, datasets}) => {
        this.queueUpdate(() => this.updateChart(data, labels, datasets));
      });

      // Manual refresh
      this.handleEvent("refresh_chart", () => {
        this.refreshChart();
      });

      // Export functionality
      this.handleEvent("export_chart", ({format = 'png'}) => {
        this.exportChart(format);
      });

      // Toggle real-time updates
      this.handleEvent("toggle_realtime", ({enabled}) => {
        this.realtimeEnabled = enabled;
        this.updateRealtimeIndicator();
      });

      // Dataset visibility toggle
      this.handleEvent("toggle_dataset", ({datasetIndex}) => {
        this.toggleDatasetVisibility(datasetIndex);
      });
    },

    // Setup resize observer for responsive behavior
    setupResizeObserver() {
      if (typeof ResizeObserver !== 'undefined') {
        this.resizeObserver = new ResizeObserver(() => {
          if (this.chart) {
            this.chart.resize();
          }
        });
        this.resizeObserver.observe(this.el);
      }
    },

    // Queue updates to prevent rapid successive updates
    queueUpdate(updateFn) {
      this.updateQueue.push(updateFn);
      if (!this.isUpdating) {
        this.processUpdateQueue();
      }
    },

    async processUpdateQueue() {
      this.isUpdating = true;

      while (this.updateQueue.length > 0) {
        const update = this.updateQueue.shift();
        try {
          await update();
          // Small delay to ensure smooth animations
          await new Promise(resolve => setTimeout(resolve, 50));
        } catch (error) {
          console.error('Chart update failed:', error);
        }
      }

      this.isUpdating = false;
    },

    // Update chart data
    updateChart(data, labels, datasets) {
      if (!this.chart) return;

      try {
        // Update labels if provided
        if (labels && Array.isArray(labels)) {
          this.chart.data.labels = labels;
        }

        // Update datasets
        if (datasets && Array.isArray(datasets)) {
          this.chart.data.datasets = datasets;
        } else if (data && Array.isArray(data)) {
          // Single dataset update
          if (this.chart.data.datasets[0]) {
            this.chart.data.datasets[0].data = data;
          }
        }

        // Animate update based on real-time status
        const animationMode = this.realtimeEnabled ? 'active' : 'resize';
        this.chart.update(animationMode);

      } catch (error) {
        console.error('Failed to update chart data:', error);
      }
    },

    // Force chart refresh
    refreshChart() {
      if (!this.chart) return;

      try {
        const newConfig = this.getChartConfig();
        this.updateChartConfig(newConfig);
      } catch (error) {
        console.error('Failed to refresh chart:', error);
      }
    },

    // Update entire chart configuration
    updateChartConfig(newConfig) {
      if (!this.chart) return;

      try {
        // Destroy and recreate for major config changes
        this.chart.destroy();
        this.initChart();
      } catch (error) {
        console.error('Failed to update chart config:', error);
      }
    },

    // Check if configuration has changed
    configChanged(newConfig) {
      try {
        return JSON.stringify(newConfig) !== JSON.stringify(this.originalConfig);
      } catch (error) {
        return true; // Assume changed if comparison fails
      }
    },

    // Export chart as image
    exportChart(format = 'png') {
      if (!this.chart) return;

      try {
        const canvas = this.chart.canvas;
        const url = canvas.toDataURL(`image/${format}`);

        // Create download link
        const link = document.createElement('a');
        link.download = `chart.${format}`;
        link.href = url;
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);

      } catch (error) {
        console.error('Failed to export chart:', error);
      }
    },

    // Toggle dataset visibility
    toggleDatasetVisibility(datasetIndex) {
      if (!this.chart || !this.chart.data.datasets[datasetIndex]) return;

      try {
        const meta = this.chart.getDatasetMeta(datasetIndex);
        meta.hidden = !meta.hidden;
        this.chart.update();
      } catch (error) {
        console.error('Failed to toggle dataset visibility:', error);
      }
    },

    // Update real-time indicator
    updateRealtimeIndicator() {
      const indicator = this.el.querySelector('.realtime-indicator');
      if (indicator) {
        indicator.classList.toggle('active', this.realtimeEnabled);
      }
    },

    // Show error state using safe DOM methods
    showErrorState() {
      // Clear existing content safely
      this.el.textContent = '';

      // Create error elements safely
      const container = document.createElement('div');
      container.className = 'flex items-center justify-center h-64 bg-gray-900 rounded-lg';

      const content = document.createElement('div');
      content.className = 'text-center';

      const icon = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      icon.setAttribute('class', 'w-12 h-12 mx-auto text-red-500 mb-4');
      icon.setAttribute('fill', 'none');
      icon.setAttribute('stroke', 'currentColor');
      icon.setAttribute('viewBox', '0 0 24 24');

      const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      path.setAttribute('stroke-linecap', 'round');
      path.setAttribute('stroke-linejoin', 'round');
      path.setAttribute('stroke-width', '2');
      path.setAttribute('d', 'M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z');

      icon.appendChild(path);

      const text = document.createElement('p');
      text.className = 'text-gray-400';
      text.textContent = 'Failed to load chart';

      content.appendChild(icon);
      content.appendChild(text);
      container.appendChild(content);
      this.el.appendChild(container);
    },

    // Cleanup resources
    cleanup() {
      if (this.chart) {
        this.chart.destroy();
        this.chart = null;
      }

      if (this.resizeObserver) {
        this.resizeObserver.disconnect();
        this.resizeObserver = null;
      }

      this.updateQueue = [];
      this.isUpdating = false;
    }
  };

  /**
   * Modal Hook for Phoenix LiveView integration
   *
   * This hook manages modal dialogs, drawers, and overlay components,
   * providing smooth animations, focus management, and accessibility features.
   *
   * Features:
   * - Smooth show/hide animations
   * - Focus trapping and management
   * - Keyboard navigation (ESC to close)
   * - Click outside to close
   * - Accessibility compliance (ARIA attributes)
   * - Body scroll prevention
   * - Multiple modal stacking
   *
   * Events handled:
   * - show_modal: Show modal with optional animation
   * - hide_modal: Hide modal with animation
   * - toggle_modal: Toggle modal visibility
   */

  const ModalHook = {
    mounted() {
      this.isVisible = false;
      this.focusableElements = [];
      this.previousActiveElement = null;
      this.stackIndex = 0;

      this.setupEventHandlers();
      this.setupFocusManagement();
      this.updateModalStack();
    },

    updated() {
      this.setupFocusManagement();
      this.updateAccessibility();
    },

    destroyed() {
      this.cleanup();
    },

    // Setup event handlers
    setupEventHandlers() {
      // Phoenix LiveView events
      this.handleEvent("show_modal", (params) => {
        this.showModal(params);
      });

      this.handleEvent("hide_modal", (params) => {
        this.hideModal(params);
      });

      this.handleEvent("toggle_modal", (params) => {
        this.toggleModal(params);
      });

      // DOM events
      this.setupDOMEventListeners();
    },

    // Setup DOM event listeners
    setupDOMEventListeners() {
      // ESC key to close
      this.keydownHandler = (event) => {
        if (event.key === 'Escape' && this.isVisible) {
          this.hideModal();
        } else if (event.key === 'Tab' && this.isVisible) {
          this.handleTabKeyPress(event);
        }
      };
      document.addEventListener('keydown', this.keydownHandler);

      // Click outside to close
      this.clickHandler = (event) => {
        if (this.isVisible && this.shouldCloseOnOutsideClick(event)) {
          this.hideModal();
        }
      };
      this.el.addEventListener('click', this.clickHandler);

      // Close button clicks
      const closeButtons = this.el.querySelectorAll('[data-modal-close]');
      closeButtons.forEach(button => {
        button.addEventListener('click', () => this.hideModal());
      });
    },

    // Setup focus management
    setupFocusManagement() {
      this.focusableElements = this.getFocusableElements();
      this.updateAccessibility();
    },

    // Get all focusable elements in modal
    getFocusableElements() {
      const focusableSelectors = [
        'button:not([disabled])',
        'input:not([disabled])',
        'select:not([disabled])',
        'textarea:not([disabled])',
        'a[href]',
        '[tabindex]:not([tabindex="-1"])'
      ].join(', ');

      return Array.from(this.el.querySelectorAll(focusableSelectors))
        .filter(el => this.isElementVisible(el));
    },

    // Check if element is visible
    isElementVisible(element) {
      const style = window.getComputedStyle(element);
      return style.display !== 'none' &&
             style.visibility !== 'hidden' &&
             style.opacity !== '0';
    },

    // Update accessibility attributes
    updateAccessibility() {
      // Set ARIA attributes
      this.el.setAttribute('role', 'dialog');
      this.el.setAttribute('aria-modal', 'true');

      // Set aria-labelledby if title exists
      const title = this.el.querySelector('[data-modal-title]');
      if (title && !title.id) {
        title.id = `modal-title-${Math.random().toString(36).substr(2, 9)}`;
      }
      if (title) {
        this.el.setAttribute('aria-labelledby', title.id);
      }

      // Set aria-describedby if description exists
      const description = this.el.querySelector('[data-modal-description]');
      if (description && !description.id) {
        description.id = `modal-desc-${Math.random().toString(36).substr(2, 9)}`;
      }
      if (description) {
        this.el.setAttribute('aria-describedby', description.id);
      }
    },

    // Show modal with animation
    showModal(params = {}) {
      if (this.isVisible) return;

      this.isVisible = true;
      this.previousActiveElement = document.activeElement;

      // Update modal stack
      this.updateModalStack();

      // Prevent body scroll
      this.preventBodyScroll();

      // Show modal elements
      this.el.classList.remove('hidden');

      // Force reflow before adding animation classes
      this.el.offsetHeight;

      // Apply show animation
      this.applyShowAnimation(params.animation);

      // Focus management
      requestAnimationFrame(() => {
        this.focusFirstElement();
      });

      // Dispatch custom event
      this.dispatchModalEvent('modal:shown');
    },

    // Hide modal with animation
    hideModal(params = {}) {
      if (!this.isVisible) return;

      this.isVisible = false;

      // Apply hide animation
      this.applyHideAnimation(params.animation, () => {
        // Hide modal after animation
        this.el.classList.add('hidden');

        // Restore focus
        this.restoreFocus();

        // Allow body scroll if no other modals
        this.allowBodyScroll();

        // Update modal stack
        this.updateModalStack();

        // Dispatch custom event
        this.dispatchModalEvent('modal:hidden');
      });
    },

    // Toggle modal visibility
    toggleModal(params = {}) {
      if (this.isVisible) {
        this.hideModal(params);
      } else {
        this.showModal(params);
      }
    },

    // Apply show animation
    applyShowAnimation(animationType = 'fade') {
      const backdrop = this.el.querySelector('[data-modal-backdrop]');
      const content = this.el.querySelector('[data-modal-content]');

      if (!backdrop || !content) return;

      switch (animationType) {
        case 'slide':
          this.applySlideInAnimation(backdrop, content);
          break;
        case 'scale':
          this.applyScaleInAnimation(backdrop, content);
          break;
        default:
          this.applyFadeInAnimation(backdrop, content);
      }
    },

    // Apply hide animation
    applyHideAnimation(animationType = 'fade', callback) {
      const backdrop = this.el.querySelector('[data-modal-backdrop]');
      const content = this.el.querySelector('[data-modal-content]');

      if (!backdrop || !content) {
        callback();
        return;
      }

      const duration = 200; // milliseconds

      switch (animationType) {
        case 'slide':
          this.applySlideOutAnimation(backdrop, content, duration);
          break;
        case 'scale':
          this.applyScaleOutAnimation(backdrop, content, duration);
          break;
        default:
          this.applyFadeOutAnimation(backdrop, content, duration);
      }

      setTimeout(callback, duration);
    },

    // Fade in animation
    applyFadeInAnimation(backdrop, content) {
      backdrop.style.opacity = '0';
      content.style.opacity = '0';
      content.style.transform = 'translateY(-10px)';

      requestAnimationFrame(() => {
        backdrop.style.transition = 'opacity 300ms ease-out';
        content.style.transition = 'opacity 300ms ease-out, transform 300ms ease-out';
        backdrop.style.opacity = '1';
        content.style.opacity = '1';
        content.style.transform = 'translateY(0)';
      });
    },

    // Fade out animation
    applyFadeOutAnimation(backdrop, content, duration) {
      backdrop.style.transition = `opacity ${duration}ms ease-in`;
      content.style.transition = `opacity ${duration}ms ease-in, transform ${duration}ms ease-in`;
      backdrop.style.opacity = '0';
      content.style.opacity = '0';
      content.style.transform = 'translateY(-10px)';
    },

    // Slide in animation
    applySlideInAnimation(backdrop, content) {
      backdrop.style.opacity = '0';
      content.style.transform = 'translateX(100%)';

      requestAnimationFrame(() => {
        backdrop.style.transition = 'opacity 300ms ease-out';
        content.style.transition = 'transform 300ms cubic-bezier(0.34, 1.56, 0.64, 1)';
        backdrop.style.opacity = '1';
        content.style.transform = 'translateX(0)';
      });
    },

    // Slide out animation
    applySlideOutAnimation(backdrop, content, duration) {
      backdrop.style.transition = `opacity ${duration}ms ease-in`;
      content.style.transition = `transform ${duration}ms cubic-bezier(0.4, 0, 1, 1)`;
      backdrop.style.opacity = '0';
      content.style.transform = 'translateX(100%)';
    },

    // Scale in animation
    applyScaleInAnimation(backdrop, content) {
      backdrop.style.opacity = '0';
      content.style.transform = 'scale(0.95)';
      content.style.opacity = '0';

      requestAnimationFrame(() => {
        backdrop.style.transition = 'opacity 300ms ease-out';
        content.style.transition = 'transform 300ms cubic-bezier(0.34, 1.56, 0.64, 1), opacity 300ms ease-out';
        backdrop.style.opacity = '1';
        content.style.transform = 'scale(1)';
        content.style.opacity = '1';
      });
    },

    // Scale out animation
    applyScaleOutAnimation(backdrop, content, duration) {
      backdrop.style.transition = `opacity ${duration}ms ease-in`;
      content.style.transition = `transform ${duration}ms cubic-bezier(0.4, 0, 1, 1), opacity ${duration}ms ease-in`;
      backdrop.style.opacity = '0';
      content.style.transform = 'scale(0.95)';
      content.style.opacity = '0';
    },

    // Focus first focusable element
    focusFirstElement() {
      if (this.focusableElements.length > 0) {
        this.focusableElements[0].focus();
      } else {
        // Focus the modal itself if no focusable elements
        this.el.focus();
      }
    },

    // Restore focus to previous element
    restoreFocus() {
      if (this.previousActiveElement && typeof this.previousActiveElement.focus === 'function') {
        try {
          this.previousActiveElement.focus();
        } catch (error) {
          // Focus restoration failed, focus body
          document.body.focus();
        }
      }
    },

    // Handle Tab key for focus trapping
    handleTabKeyPress(event) {
      if (this.focusableElements.length === 0) return;

      const firstElement = this.focusableElements[0];
      const lastElement = this.focusableElements[this.focusableElements.length - 1];

      if (event.shiftKey) {
        // Shift + Tab
        if (document.activeElement === firstElement) {
          event.preventDefault();
          lastElement.focus();
        }
      } else {
        // Tab
        if (document.activeElement === lastElement) {
          event.preventDefault();
          firstElement.focus();
        }
      }
    },

    // Check if click should close modal
    shouldCloseOnOutsideClick(event) {
      const content = this.el.querySelector('[data-modal-content]');
      return content && !content.contains(event.target);
    },

    // Prevent body scroll
    preventBodyScroll() {
      document.body.style.overflow = 'hidden';
    },

    // Allow body scroll
    allowBodyScroll() {
      // Only allow if no other modals are open
      const openModals = document.querySelectorAll('[data-modal][aria-modal="true"]:not(.hidden)');
      if (openModals.length <= 1) {
        document.body.style.overflow = '';
      }
    },

    // Update modal stack for z-index management
    updateModalStack() {
      const allModals = document.querySelectorAll('[data-modal]');
      const openModals = Array.from(allModals).filter(modal =>
        !modal.classList.contains('hidden')
      );

      openModals.forEach((modal, index) => {
        modal.style.zIndex = 1000 + (index * 10);
      });

      this.stackIndex = openModals.indexOf(this.el);
    },

    // Dispatch custom modal events
    dispatchModalEvent(eventName, detail = {}) {
      const event = new CustomEvent(eventName, {
        detail: { modal: this.el, ...detail },
        bubbles: true,
        cancelable: true
      });
      this.el.dispatchEvent(event);
    },

    // Cleanup on destroy
    cleanup() {
      if (this.keydownHandler) {
        document.removeEventListener('keydown', this.keydownHandler);
      }

      if (this.clickHandler) {
        this.el.removeEventListener('click', this.clickHandler);
      }

      // Restore body scroll
      this.allowBodyScroll();

      // Restore focus if this modal had it
      if (this.isVisible) {
        this.restoreFocus();
      }
    }
  };

  /**
   * Toast Hook for Phoenix LiveView integration
   *
   * This hook manages toast notifications with animations, auto-dismissal,
   * and proper stacking for multiple toasts.
   *
   * Features:
   * - Multiple toast types (success, warning, error, info)
   * - Auto-dismissal with configurable duration
   * - Manual dismissal
   * - Smooth show/hide animations
   * - Toast stacking and positioning
   * - Action buttons support
   *
   * Events handled:
   * - show_toast: Show new toast notification
   * - hide_toast: Hide specific toast
   * - clear_all_toasts: Clear all active toasts
   */

  const ToastHook = {
    mounted() {
      this.toasts = new Map();
      this.nextId = 1;
      this.setupEventHandlers();
    },

    destroyed() {
      this.clearAllToasts();
    },

    // Setup Phoenix LiveView event handlers
    setupEventHandlers() {
      this.handleEvent("show_toast", (params) => {
        this.showToast(params);
      });

      this.handleEvent("hide_toast", (params) => {
        this.hideToast(params.id);
      });

      this.handleEvent("clear_all_toasts", () => {
        this.clearAllToasts();
      });
    },

    // Show new toast notification
    showToast(params) {
      const {
        type = 'info',
        title,
        message,
        duration = 5000,
        actions = [],
        dismissible = true,
        position = 'top-right'
      } = params;

      const toastId = this.nextId++;
      const toastElement = this.createToastElement({
        id: toastId,
        type,
        title,
        message,
        actions,
        dismissible
      });

      // Add to DOM and map
      this.el.appendChild(toastElement);
      this.toasts.set(toastId, {
        element: toastElement,
        timeout: null
      });

      // Apply show animation
      requestAnimationFrame(() => {
        this.applyShowAnimation(toastElement);
      });

      // Setup auto-dismissal
      if (duration > 0) {
        const timeout = setTimeout(() => {
          this.hideToast(toastId);
        }, duration);
        this.toasts.get(toastId).timeout = timeout;
      }

      return toastId;
    },

    // Hide specific toast
    hideToast(toastId) {
      const toast = this.toasts.get(toastId);
      if (!toast) return;

      // Clear timeout if exists
      if (toast.timeout) {
        clearTimeout(toast.timeout);
      }

      // Apply hide animation
      this.applyHideAnimation(toast.element, () => {
        // Remove from DOM and map
        if (toast.element.parentNode) {
          toast.element.parentNode.removeChild(toast.element);
        }
        this.toasts.delete(toastId);

        // Dispatch custom event
        this.dispatchToastEvent('toast:hidden', { toastId });
      });
    },

    // Clear all active toasts
    clearAllToasts() {
      for (const [toastId] of this.toasts) {
        this.hideToast(toastId);
      }
    },

    // Create toast DOM element
    createToastElement({ id, type, title, message, actions, dismissible }) {
      const toast = document.createElement('div');
      toast.className = this.getToastClasses(type);
      toast.dataset.toastId = id;

      const content = document.createElement('div');
      content.className = 'flex items-start';

      // Icon
      const iconContainer = document.createElement('div');
      iconContainer.className = 'flex-shrink-0';
      iconContainer.innerHTML = this.getToastIcon(type);
      content.appendChild(iconContainer);

      // Content
      const textContent = document.createElement('div');
      textContent.className = 'ml-3 w-0 flex-1';

      if (title) {
        const titleElement = document.createElement('p');
        titleElement.className = 'text-sm font-medium text-white';
        titleElement.textContent = title;
        textContent.appendChild(titleElement);
      }

      if (message) {
        const messageElement = document.createElement('p');
        messageElement.className = 'mt-1 text-sm text-gray-300';
        messageElement.textContent = message;
        textContent.appendChild(messageElement);
      }

      // Actions
      if (actions.length > 0) {
        const actionsContainer = document.createElement('div');
        actionsContainer.className = 'mt-3 flex space-x-2';

        actions.forEach(action => {
          const button = document.createElement('button');
          button.className = 'text-sm font-medium text-white underline hover:no-underline';
          button.textContent = action.label;
          button.addEventListener('click', () => {
            if (action.event) {
              this.pushEvent(action.event, action.params || {});
            }
            if (action.dismiss !== false) {
              this.hideToast(id);
            }
          });
          actionsContainer.appendChild(button);
        });

        textContent.appendChild(actionsContainer);
      }

      content.appendChild(textContent);

      // Dismiss button
      if (dismissible) {
        const dismissButton = document.createElement('div');
        dismissButton.className = 'ml-4 flex-shrink-0 flex';

        const button = document.createElement('button');
        button.className = 'inline-flex text-gray-400 hover:text-white focus:outline-none focus:ring-2 focus:ring-white';
        button.innerHTML = this.getDismissIcon();
        button.addEventListener('click', () => this.hideToast(id));

        dismissButton.appendChild(button);
        content.appendChild(dismissButton);
      }

      toast.appendChild(content);
      return toast;
    },

    // Get toast CSS classes based on type
    getToastClasses(type) {
      const baseClasses = 'max-w-sm w-full bg-gray-800 shadow-lg rounded-lg pointer-events-auto ring-1 ring-black ring-opacity-5 overflow-hidden mb-4 transform transition-all duration-300 ease-in-out opacity-0 translate-x-full';
      const typeClasses = {
        success: 'border-l-4 border-green-400',
        warning: 'border-l-4 border-yellow-400',
        error: 'border-l-4 border-red-400',
        info: 'border-l-4 border-blue-400'
      };

      return `${baseClasses} ${typeClasses[type] || typeClasses.info} p-4`;
    },

    // Get icon SVG for toast type
    getToastIcon(type) {
      const icons = {
        success: `
        <svg class="w-6 h-6 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"></path>
        </svg>
      `,
        warning: `
        <svg class="w-6 h-6 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
        </svg>
      `,
        error: `
        <svg class="w-6 h-6 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"></path>
        </svg>
      `,
        info: `
        <svg class="w-6 h-6 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
        </svg>
      `
      };

      return icons[type] || icons.info;
    },

    // Get dismiss button icon
    getDismissIcon() {
      return `
      <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"></path>
      </svg>
    `;
    },

    // Apply show animation
    applyShowAnimation(element) {
      element.style.opacity = '1';
      element.style.transform = 'translateX(0)';
    },

    // Apply hide animation
    applyHideAnimation(element, callback) {
      element.style.opacity = '0';
      element.style.transform = 'translateX(100%)';

      setTimeout(callback, 300);
    },

    // Dispatch custom toast events
    dispatchToastEvent(eventName, detail = {}) {
      const event = new CustomEvent(eventName, {
        detail: { ...detail },
        bubbles: true,
        cancelable: true
      });
      this.el.dispatchEvent(event);
    }
  };

  /**
   * Table Hook for Phoenix LiveView integration
   *
   * This hook manages advanced table interactions including sorting,
   * filtering, selection, and bulk operations.
   *
   * Features:
   * - Column sorting with visual indicators
   * - Row selection (single/multiple)
   * - Bulk operations on selected rows
   * - Search and filtering
   * - Pagination controls
   * - Export functionality
   * - Responsive behavior
   *
   * Events handled:
   * - sort_table: Sort table by column
   * - select_row: Select/deselect row
   * - select_all: Select/deselect all rows
   * - filter_table: Apply filters
   * - export_table: Export table data
   */

  const TableHook = {
    mounted() {
      this.selectedRows = new Set();
      this.sortState = { column: null, direction: null };
      this.filters = new Map();

      this.setupEventHandlers();
      this.initializeTable();
      this.setupKeyboardNavigation();
    },

    updated() {
      this.updateSortIndicators();
      this.updateSelectionState();
      this.updateRowCount();
    },

    destroyed() {
      this.cleanup();
    },

    // Setup Phoenix LiveView event handlers
    setupEventHandlers() {
      this.handleEvent("sort_table", (params) => {
        this.sortTable(params);
      });

      this.handleEvent("select_rows", (params) => {
        this.selectRows(params.row_ids);
      });

      this.handleEvent("clear_selection", () => {
        this.clearSelection();
      });

      this.handleEvent("filter_table", (params) => {
        this.filterTable(params);
      });

      this.handleEvent("export_table", (params) => {
        this.exportTable(params);
      });

      this.handleEvent("refresh_table", () => {
        this.refreshTable();
      });
    },

    // Initialize table interactions
    initializeTable() {
      this.setupColumnSorting();
      this.setupRowSelection();
      this.setupSearch();
      this.setupBulkActions();
      this.updateRowCount();
    },

    // Setup column sorting
    setupColumnSorting() {
      const headers = this.el.querySelectorAll('[data-sortable]');
      headers.forEach(header => {
        header.style.cursor = 'pointer';
        header.addEventListener('click', () => {
          const column = header.dataset.sortable;
          const currentDirection = header.dataset.sortDirection;
          const newDirection = this.getNextSortDirection(currentDirection);

          this.sortTable({ column, direction: newDirection });
        });
      });
    },

    // Setup row selection
    setupRowSelection() {
      // Row checkboxes
      const rowCheckboxes = this.el.querySelectorAll('input[data-row-id]');
      rowCheckboxes.forEach(checkbox => {
        checkbox.addEventListener('change', (event) => {
          const rowId = event.target.dataset.rowId;
          if (event.target.checked) {
            this.selectedRows.add(rowId);
          } else {
            this.selectedRows.delete(rowId);
          }
          this.updateSelectionState();
          this.notifySelectionChange();
        });
      });

      // Select all checkbox
      const selectAllCheckbox = this.el.querySelector('[data-select-all]');
      if (selectAllCheckbox) {
        selectAllCheckbox.addEventListener('change', (event) => {
          const isChecked = event.target.checked;
          this.toggleSelectAll(isChecked);
        });
      }
    },

    // Setup search functionality
    setupSearch() {
      const searchInput = this.el.querySelector('[data-table-search]');
      if (searchInput) {
        let searchTimeout;
        searchInput.addEventListener('input', (event) => {
          clearTimeout(searchTimeout);
          searchTimeout = setTimeout(() => {
            this.filterTable({ search: event.target.value });
          }, 300);
        });
      }
    },

    // Setup bulk actions
    setupBulkActions() {
      const bulkActions = this.el.querySelectorAll('[data-bulk-action]');
      bulkActions.forEach(action => {
        action.addEventListener('click', (event) => {
          const actionType = event.target.dataset.bulkAction;
          const selectedIds = Array.from(this.selectedRows);

          if (selectedIds.length === 0) {
            this.showToast({
              type: 'warning',
              message: 'Please select at least one row'
            });
            return;
          }

          this.pushEvent('bulk_action', {
            action: actionType,
            row_ids: selectedIds
          });
        });
      });
    },

    // Setup keyboard navigation
    setupKeyboardNavigation() {
      this.keydownHandler = (event) => {
        // Ctrl/Cmd + A to select all
        if ((event.ctrlKey || event.metaKey) && event.key === 'a') {
          event.preventDefault();
          this.toggleSelectAll(true);
        }

        // Escape to clear selection
        if (event.key === 'Escape') {
          this.clearSelection();
        }

        // Delete key for bulk delete (if configured)
        if (event.key === 'Delete' && this.selectedRows.size > 0) {
          const deleteAction = this.el.querySelector('[data-bulk-action="delete"]');
          if (deleteAction) {
            deleteAction.click();
          }
        }
      };

      this.el.addEventListener('keydown', this.keydownHandler);
    },

    // Sort table by column
    sortTable({ column, direction }) {
      // Update sort state
      this.sortState = { column, direction };

      // Update UI indicators
      this.updateSortIndicators();

      // Push event to LiveView
      this.pushEvent('sort_table', {
        column: column,
        direction: direction
      });
    },

    // Get next sort direction
    getNextSortDirection(current) {
      switch (current) {
        case 'asc': return 'desc';
        case 'desc': return null;
        default: return 'asc';
      }
    },

    // Update sort indicators in headers
    updateSortIndicators() {
      const headers = this.el.querySelectorAll('[data-sortable]');
      headers.forEach(header => {
        const column = header.dataset.sortable;
        const indicator = header.querySelector('.sort-indicator') ||
                         this.createSortIndicator();

        if (!header.querySelector('.sort-indicator')) {
          header.appendChild(indicator);
        }

        // Update indicator based on current sort state
        if (this.sortState.column === column) {
          header.dataset.sortDirection = this.sortState.direction;
          this.updateSortIndicatorIcon(indicator, this.sortState.direction);
        } else {
          header.removeAttribute('data-sort-direction');
          this.updateSortIndicatorIcon(indicator, null);
        }
      });
    },

    // Create sort indicator element
    createSortIndicator() {
      const indicator = document.createElement('span');
      indicator.className = 'sort-indicator ml-2 inline-flex items-center';
      return indicator;
    },

    // Update sort indicator icon
    updateSortIndicatorIcon(indicator, direction) {
      let icon;
      switch (direction) {
        case 'asc':
          icon = `<svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 15l7-7 7 7"></path>
                </svg>`;
          break;
        case 'desc':
          icon = `<svg class="w-4 h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"></path>
                </svg>`;
          break;
        default:
          icon = `<svg class="w-4 h-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 9l4-4 4 4m0 6l-4 4-4-4"></path>
                </svg>`;
      }
      indicator.innerHTML = icon;
    },

    // Select specific rows
    selectRows(rowIds) {
      rowIds.forEach(id => this.selectedRows.add(String(id)));
      this.updateSelectionState();
      this.notifySelectionChange();
    },

    // Toggle select all rows
    toggleSelectAll(selectAll) {
      const rowCheckboxes = this.el.querySelectorAll('input[data-row-id]');

      if (selectAll) {
        rowCheckboxes.forEach(checkbox => {
          checkbox.checked = true;
          this.selectedRows.add(checkbox.dataset.rowId);
        });
      } else {
        rowCheckboxes.forEach(checkbox => {
          checkbox.checked = false;
          this.selectedRows.delete(checkbox.dataset.rowId);
        });
      }

      this.updateSelectionState();
      this.notifySelectionChange();
    },

    // Clear selection
    clearSelection() {
      this.selectedRows.clear();
      const checkboxes = this.el.querySelectorAll('input[type="checkbox"]');
      checkboxes.forEach(checkbox => {
        checkbox.checked = false;
      });
      this.updateSelectionState();
      this.notifySelectionChange();
    },

    // Update selection state indicators
    updateSelectionState() {
      const selectAllCheckbox = this.el.querySelector('[data-select-all]');
      const selectedCount = this.selectedRows.size;
      const totalRows = this.el.querySelectorAll('input[data-row-id]').length;

      if (selectAllCheckbox) {
        selectAllCheckbox.checked = selectedCount === totalRows && totalRows > 0;
        selectAllCheckbox.indeterminate = selectedCount > 0 && selectedCount < totalRows;
      }

      // Update bulk actions visibility
      const bulkActionsContainer = this.el.querySelector('[data-bulk-actions]');
      if (bulkActionsContainer) {
        bulkActionsContainer.style.display = selectedCount > 0 ? 'block' : 'none';
      }

      // Update selection counter
      const selectionCounter = this.el.querySelector('[data-selection-count]');
      if (selectionCounter) {
        selectionCounter.textContent = `${selectedCount} selected`;
      }
    },

    // Filter table
    filterTable(filters) {
      Object.entries(filters).forEach(([key, value]) => {
        this.filters.set(key, value);
      });

      this.pushEvent('filter_table', Object.fromEntries(this.filters));
    },

    // Export table data
    exportTable({ format = 'csv', filename = 'export' }) {
      const selectedIds = Array.from(this.selectedRows);

      this.pushEvent('export_table', {
        format: format,
        filename: filename,
        selected_rows: selectedIds.length > 0 ? selectedIds : null
      });
    },

    // Refresh table data
    refreshTable() {
      this.pushEvent('refresh_table');
    },

    // Update row count display
    updateRowCount() {
      const totalRows = this.el.querySelectorAll('tbody tr').length;
      const countDisplay = this.el.querySelector('[data-row-count]');

      if (countDisplay) {
        countDisplay.textContent = `${totalRows} rows`;
      }
    },

    // Notify selection change to LiveView
    notifySelectionChange() {
      const selectedIds = Array.from(this.selectedRows);
      this.pushEvent('selection_changed', {
        selected_rows: selectedIds,
        count: selectedIds.length
      });
    },

    // Show toast notification
    showToast({ type, message, duration = 3000 }) {
      // This would typically push an event to show toast
      this.pushEvent('show_toast', { type, message, duration });
    },

    // Cleanup on destroy
    cleanup() {
      if (this.keydownHandler) {
        this.el.removeEventListener('keydown', this.keydownHandler);
      }
    }
  };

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

  /**
   * PrismaticUI JavaScript Hooks
   *
   * This module exports all JavaScript hooks required for PrismaticUI components
   * to work with Phoenix LiveView.
   *
   * Usage:
   *
   *   import {ChartHook, ModalHook, ToastHook} from "prismatic-ui"
   *
   *   let liveSocket = new LiveSocket("/live", Socket, {
   *     hooks: {
   *       Chart: ChartHook,
   *       Modal: ModalHook,
   *       Toast: ToastHook
   *     }
   *   })
   */


  // Default export with all hooks
  var index = {
    Chart: ChartHook,
    Modal: ModalHook,
    Toast: ToastHook,
    Table: TableHook,
    Progress: ProgressHook
  };

  exports.ChartHook = ChartHook;
  exports.ModalHook = ModalHook;
  exports.ProgressHook = ProgressHook;
  exports.TableHook = TableHook;
  exports.ToastHook = ToastHook;
  exports.default = index;

  Object.defineProperty(exports, '__esModule', { value: true });

}));
