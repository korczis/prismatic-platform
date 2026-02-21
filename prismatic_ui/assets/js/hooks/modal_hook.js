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

export default ModalHook;