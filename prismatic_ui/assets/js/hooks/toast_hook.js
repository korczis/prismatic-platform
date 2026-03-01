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

export default ToastHook;