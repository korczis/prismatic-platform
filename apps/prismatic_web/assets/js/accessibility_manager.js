/**
 * Accessibility Manager - WCAG 2.1 AA Compliance Engine
 * NO MERCY, NO DOUBTS implementation of comprehensive accessibility
 */

class AccessibilityManager {
  constructor() {
    this.config = {
      // WCAG 2.1 AA requirements
      colorContrast: {
        normalText: 4.5,
        largeText: 3.0,
        graphicalObjects: 3.0,
        uiComponents: 3.0
      },
      touchTargets: {
        minimumSize: 44, // 44x44px minimum for AA compliance
        spacing: 8 // 8px minimum spacing
      },
      focusManagement: {
        visibleOutline: true,
        skipLinks: true,
        tabOrder: true
      },
      screenReader: {
        liveRegions: true,
        landmarks: true,
        headingStructure: true
      }
    };

    this.userPreferences = this.loadUserPreferences();
    this.initialize();
  }

  initialize() {
    this.setupFocusManagement();
    this.setupKeyboardNavigation();
    this.setupScreenReaderSupport();
    this.setupColorContrastMonitoring();
    this.setupTouchTargetValidation();
    this.setupMotionPreferences();
    this.setupVoiceControl();
    this.startAccessibilityMonitoring();
  }

  // Focus Management with Keyboard Navigation
  setupFocusManagement() {
    // Enhanced focus indicators
    const style = document.createElement('style');
    style.textContent = `
      /* High-contrast focus indicators */
      *:focus {
        outline: 2px solid #2563eb !important;
        outline-offset: 2px !important;
        border-radius: 4px !important;
      }

      /* Focus within for container elements */
      *:focus-within {
        outline: 1px solid #93c5fd !important;
        outline-offset: 1px !important;
      }

      /* Skip links */
      .skip-link {
        position: absolute;
        top: -40px;
        left: 6px;
        background: #2563eb;
        color: white;
        padding: 8px;
        text-decoration: none;
        border-radius: 4px;
        z-index: 9999;
        transition: top 0.3s;
      }

      .skip-link:focus {
        top: 6px;
      }

      /* High contrast mode support */
      @media (prefers-contrast: high) {
        * {
          outline-width: 3px !important;
          border-width: 2px !important;
        }
      }

      /* Reduced motion support */
      @media (prefers-reduced-motion: reduce) {
        *, *::before, *::after {
          animation-duration: 0.01ms !important;
          animation-iteration-count: 1 !important;
          transition-duration: 0.01ms !important;
          scroll-behavior: auto !important;
        }
      }
    `;
    document.head.appendChild(style);

    // Add skip links if not present
    this.addSkipLinks();

    // Focus trap for modals
    this.setupFocusTrap();

    // Auto-focus management for dynamic content
    this.setupAutoFocus();
  }

  addSkipLinks() {
    if (document.querySelector('.skip-link')) return;

    const skipLinksContainer = document.createElement('div');

    const skipToMain = document.createElement('a');
    skipToMain.href = '#main-content';
    skipToMain.className = 'skip-link';
    skipToMain.textContent = 'Skip to main content';

    const skipToNav = document.createElement('a');
    skipToNav.href = '#navigation';
    skipToNav.className = 'skip-link';
    skipToNav.textContent = 'Skip to navigation';

    const skipToSearch = document.createElement('a');
    skipToSearch.href = '#search';
    skipToSearch.className = 'skip-link';
    skipToSearch.textContent = 'Skip to search';

    skipLinksContainer.appendChild(skipToMain);
    skipLinksContainer.appendChild(skipToNav);
    skipLinksContainer.appendChild(skipToSearch);

    document.body.insertBefore(skipLinksContainer, document.body.firstChild);
  }

  setupFocusTrap() {
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Tab') {
        const modal = document.querySelector('[role="dialog"][aria-modal="true"]:not([style*="display: none"])');
        if (modal) {
          this.trapFocusInModal(e, modal);
        }
      }
    });
  }

  trapFocusInModal(e, modal) {
    const focusableElements = modal.querySelectorAll(
      'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
    );
    const firstElement = focusableElements[0];
    const lastElement = focusableElements[focusableElements.length - 1];

    if (e.shiftKey && document.activeElement === firstElement) {
      e.preventDefault();
      lastElement.focus();
    } else if (!e.shiftKey && document.activeElement === lastElement) {
      e.preventDefault();
      firstElement.focus();
    }
  }

  setupAutoFocus() {
    // Focus first interactive element in dynamically loaded content
    const observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.type === 'childList') {
          mutation.addedNodes.forEach((node) => {
            if (node.nodeType === 1 && node.hasAttribute('data-auto-focus')) {
              const focusTarget = node.querySelector('[autofocus], button, [href], input, select, textarea');
              if (focusTarget) {
                setTimeout(() => focusTarget.focus(), 100);
              }
            }
          });
        }
      });
    });

    observer.observe(document.body, { childList: true, subtree: true });
  }

  // Enhanced Keyboard Navigation
  setupKeyboardNavigation() {
    // Arrow key navigation for menus and lists
    document.addEventListener('keydown', (e) => {
      const currentElement = document.activeElement;

      if (this.isInNavigableList(currentElement)) {
        this.handleArrowKeyNavigation(e, currentElement);
      }

      // Global keyboard shortcuts
      this.handleGlobalShortcuts(e);
    });

    // Escape key handling
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        this.handleEscapeKey();
      }
    });
  }

  isInNavigableList(element) {
    return element.closest('[role="menu"], [role="listbox"], [role="tree"], .navigation-list');
  }

  handleArrowKeyNavigation(e, currentElement) {
    const container = currentElement.closest('[role="menu"], [role="listbox"], [role="tree"], .navigation-list');
    const items = container.querySelectorAll('[role="menuitem"], [role="option"], [role="treeitem"], .nav-item');
    const currentIndex = Array.from(items).indexOf(currentElement);

    let nextIndex;

    switch (e.key) {
      case 'ArrowDown':
        e.preventDefault();
        nextIndex = (currentIndex + 1) % items.length;
        items[nextIndex].focus();
        break;

      case 'ArrowUp':
        e.preventDefault();
        nextIndex = currentIndex > 0 ? currentIndex - 1 : items.length - 1;
        items[nextIndex].focus();
        break;

      case 'Home':
        e.preventDefault();
        items[0].focus();
        break;

      case 'End':
        e.preventDefault();
        items[items.length - 1].focus();
        break;
    }
  }

  handleGlobalShortcuts(e) {
    // Alt + number keys for quick navigation
    if (e.altKey && e.key >= '1' && e.key <= '9') {
      e.preventDefault();
      const shortcutElement = document.querySelector(`[data-shortcut="Alt+${e.key}"]`);
      if (shortcutElement) {
        shortcutElement.click();
        shortcutElement.focus();
      }
    }

    // Alt + S for search
    if (e.altKey && e.key.toLowerCase() === 's') {
      e.preventDefault();
      const searchInput = document.querySelector('#global-search-input, [type="search"]');
      if (searchInput) {
        searchInput.focus();
      }
    }

    // Alt + H for help/keyboard shortcuts
    if (e.altKey && e.key.toLowerCase() === 'h') {
      e.preventDefault();
      this.showKeyboardShortcutsHelp();
    }
  }

  handleEscapeKey() {
    // Close modals
    const openModal = document.querySelector('[role="dialog"][aria-modal="true"]:not([style*="display: none"])');
    if (openModal) {
      const closeButton = openModal.querySelector('[aria-label*="close" i], [data-close]');
      if (closeButton) {
        closeButton.click();
      }
      return;
    }

    // Close dropdowns
    const openDropdown = document.querySelector('[aria-expanded="true"]');
    if (openDropdown) {
      openDropdown.setAttribute('aria-expanded', 'false');
      openDropdown.focus();
      return;
    }

    // Clear search
    const searchInput = document.activeElement;
    if (searchInput && searchInput.type === 'search') {
      searchInput.value = '';
      searchInput.dispatchEvent(new Event('input'));
    }
  }

  // Screen Reader Support
  setupScreenReaderSupport() {
    // Live regions for dynamic content
    this.createLiveRegions();

    // ARIA landmark validation
    this.validateLandmarks();

    // Heading structure validation
    this.validateHeadingStructure();

    // Image alt text validation
    this.validateImageAltText();

    // Form label association
    this.validateFormLabels();
  }

  createLiveRegions() {
    if (!document.getElementById('sr-live-region')) {
      const liveRegion = document.createElement('div');
      liveRegion.id = 'sr-live-region';
      liveRegion.setAttribute('aria-live', 'polite');
      liveRegion.setAttribute('aria-atomic', 'true');
      liveRegion.className = 'sr-only';
      liveRegion.style.cssText = `
        position: absolute !important;
        width: 1px !important;
        height: 1px !important;
        padding: 0 !important;
        margin: -1px !important;
        overflow: hidden !important;
        clip: rect(0, 0, 0, 0) !important;
        white-space: nowrap !important;
        border: 0 !important;
      `;
      document.body.appendChild(liveRegion);
    }

    if (!document.getElementById('sr-assertive-region')) {
      const assertiveRegion = document.createElement('div');
      assertiveRegion.id = 'sr-assertive-region';
      assertiveRegion.setAttribute('aria-live', 'assertive');
      assertiveRegion.setAttribute('aria-atomic', 'true');
      assertiveRegion.className = 'sr-only';
      assertiveRegion.style.cssText = `
        position: absolute !important;
        width: 1px !important;
        height: 1px !important;
        padding: 0 !important;
        margin: -1px !important;
        overflow: hidden !important;
        clip: rect(0, 0, 0, 0) !important;
        white-space: nowrap !important;
        border: 0 !important;
      `;
      document.body.appendChild(assertiveRegion);
    }
  }

  announceToScreenReader(message, priority = 'polite') {
    const region = priority === 'assertive'
      ? document.getElementById('sr-assertive-region')
      : document.getElementById('sr-live-region');

    if (region) {
      region.textContent = '';
      setTimeout(() => {
        region.textContent = message;
      }, 100);
    }
  }

  validateLandmarks() {
    const requiredLandmarks = ['main', 'navigation'];
    const missingLandmarks = [];

    requiredLandmarks.forEach(landmark => {
      if (!document.querySelector(`[role="${landmark}"], ${landmark}`)) {
        missingLandmarks.push(landmark);
      }
    });

    if (missingLandmarks.length > 0) {
      console.warn('Missing ARIA landmarks:', missingLandmarks);
      this.logAccessibilityIssue('missing_landmarks', { landmarks: missingLandmarks });
    }
  }

  validateHeadingStructure() {
    const headings = document.querySelectorAll('h1, h2, h3, h4, h5, h6, [role="heading"]');
    const headingLevels = Array.from(headings).map(h => {
      if (h.tagName.startsWith('H')) {
        return parseInt(h.tagName.charAt(1));
      }
      return parseInt(h.getAttribute('aria-level')) || 1;
    });

    let hasH1 = headingLevels.includes(1);
    if (!hasH1) {
      console.warn('Page is missing an h1 heading');
      this.logAccessibilityIssue('missing_h1');
    }

    // Check for skipped heading levels
    for (let i = 1; i < headingLevels.length; i++) {
      const current = headingLevels[i];
      const previous = headingLevels[i - 1];
      if (current - previous > 1) {
        console.warn('Skipped heading level detected');
        this.logAccessibilityIssue('skipped_heading_level', {
          previous,
          current,
          position: i
        });
        break;
      }
    }
  }

  validateImageAltText() {
    const images = document.querySelectorAll('img');
    images.forEach((img, index) => {
      if (!img.hasAttribute('alt')) {
        console.warn('Image missing alt attribute:', img);
        this.logAccessibilityIssue('missing_alt_text', { index, src: img.src });
      } else if (img.alt === '' && !img.hasAttribute('role')) {
        // Decorative images should have role="presentation"
        img.setAttribute('role', 'presentation');
      }
    });
  }

  validateFormLabels() {
    const inputs = document.querySelectorAll('input, select, textarea');
    inputs.forEach((input, index) => {
      const hasLabel = input.id && document.querySelector(`label[for="${input.id}"]`);
      const hasAriaLabel = input.hasAttribute('aria-label');
      const hasAriaLabelledBy = input.hasAttribute('aria-labelledby');

      if (!hasLabel && !hasAriaLabel && !hasAriaLabelledBy) {
        console.warn('Form input missing label:', input);
        this.logAccessibilityIssue('missing_input_label', {
          index,
          type: input.type || input.tagName.toLowerCase()
        });
      }
    });
  }

  // Color Contrast Monitoring
  setupColorContrastMonitoring() {
    // Check contrast ratios for text elements
    this.checkColorContrast();

    // Monitor for dynamic content changes
    const observer = new MutationObserver(() => {
      clearTimeout(this.contrastCheckTimeout);
      this.contrastCheckTimeout = setTimeout(() => {
        this.checkColorContrast();
      }, 500);
    });

    observer.observe(document.body, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ['style', 'class']
    });
  }

  checkColorContrast() {
    const textElements = document.querySelectorAll('p, span, a, button, label, h1, h2, h3, h4, h5, h6');

    textElements.forEach((element, index) => {
      if (!this.isVisible(element)) return;

      const styles = getComputedStyle(element);
      const backgroundColor = this.getEffectiveBackgroundColor(element);
      const textColor = styles.color;

      if (backgroundColor && textColor) {
        const contrastRatio = this.calculateContrastRatio(textColor, backgroundColor);
        const fontSize = parseFloat(styles.fontSize);
        const isLargeText = fontSize >= 18 || (fontSize >= 14 && styles.fontWeight >= 700);

        const requiredRatio = isLargeText
          ? this.config.colorContrast.largeText
          : this.config.colorContrast.normalText;

        if (contrastRatio < requiredRatio) {
          console.warn(`Low contrast ratio detected: ${contrastRatio.toFixed(2)}:1 (required: ${requiredRatio}:1)`, element);
          this.logAccessibilityIssue('low_contrast', {
            index,
            ratio: contrastRatio,
            required: requiredRatio,
            isLargeText,
            textColor,
            backgroundColor
          });

          // Add warning indicator in dev mode
          if (window.location.hostname === 'localhost') {
            element.style.outline = '2px dashed orange';
            element.title = `Low contrast: ${contrastRatio.toFixed(2)}:1 (needs ${requiredRatio}:1)`;
          }
        }
      }
    });
  }

  getEffectiveBackgroundColor(element) {
    let currentElement = element;

    while (currentElement && currentElement !== document.body) {
      const styles = getComputedStyle(currentElement);
      const bgColor = styles.backgroundColor;

      if (bgColor !== 'rgba(0, 0, 0, 0)' && bgColor !== 'transparent') {
        return bgColor;
      }

      currentElement = currentElement.parentElement;
    }

    return 'rgb(255, 255, 255)'; // Default to white
  }

  calculateContrastRatio(color1, color2) {
    const rgb1 = this.parseColor(color1);
    const rgb2 = this.parseColor(color2);

    const l1 = this.getRelativeLuminance(rgb1);
    const l2 = this.getRelativeLuminance(rgb2);

    const lighter = Math.max(l1, l2);
    const darker = Math.min(l1, l2);

    return (lighter + 0.05) / (darker + 0.05);
  }

  parseColor(color) {
    const div = document.createElement('div');
    div.style.color = color;
    document.body.appendChild(div);
    const computedColor = getComputedStyle(div).color;
    document.body.removeChild(div);

    const match = computedColor.match(/^rgba?\((\d+),\s*(\d+),\s*(\d+)/);
    return match ? [parseInt(match[1]), parseInt(match[2]), parseInt(match[3])] : [0, 0, 0];
  }

  getRelativeLuminance([r, g, b]) {
    const [rs, gs, bs] = [r, g, b].map(c => {
      c = c / 255;
      return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    });

    return 0.2126 * rs + 0.7152 * gs + 0.0722 * bs;
  }

  // Touch Target Validation
  setupTouchTargetValidation() {
    this.validateTouchTargets();

    // Re-validate on window resize
    let resizeTimeout;
    window.addEventListener('resize', () => {
      clearTimeout(resizeTimeout);
      resizeTimeout = setTimeout(() => {
        this.validateTouchTargets();
      }, 250);
    });
  }

  validateTouchTargets() {
    const interactiveElements = document.querySelectorAll(
      'button, a, input, select, textarea, [role="button"], [role="link"], [tabindex]:not([tabindex="-1"])'
    );

    interactiveElements.forEach((element, index) => {
      if (!this.isVisible(element)) return;

      const rect = element.getBoundingClientRect();
      const minSize = this.config.touchTargets.minimumSize;

      if (rect.width < minSize || rect.height < minSize) {
        console.warn(`Touch target too small: ${rect.width}x${rect.height}px (minimum: ${minSize}x${minSize}px)`, element);
        this.logAccessibilityIssue('small_touch_target', {
          index,
          width: rect.width,
          height: rect.height,
          required: minSize
        });

        // Auto-fix small touch targets
        if (rect.width < minSize) {
          element.style.minWidth = `${minSize}px`;
        }
        if (rect.height < minSize) {
          element.style.minHeight = `${minSize}px`;
        }
      }
    });
  }

  // Motion Preferences
  setupMotionPreferences() {
    // Detect system preference for reduced motion
    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

    this.applyMotionPreferences(prefersReducedMotion.matches);

    prefersReducedMotion.addListener((e) => {
      this.applyMotionPreferences(e.matches);
    });

    // User override controls
    this.addMotionControls();
  }

  applyMotionPreferences(reduceMotion) {
    if (reduceMotion || this.userPreferences.reduceMotion) {
      document.documentElement.classList.add('reduce-motion');
      this.announceToScreenReader('Animations reduced for better accessibility');
    } else {
      document.documentElement.classList.remove('reduce-motion');
    }
  }

  addMotionControls() {
    const controlsContainer = document.createElement('div');

    const motionControlsDiv = document.createElement('div');
    motionControlsDiv.id = 'motion-controls';
    motionControlsDiv.className = 'fixed bottom-4 left-4 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-lg p-3 z-50';
    motionControlsDiv.style.display = 'none';

    const label = document.createElement('label');
    label.className = 'flex items-center text-sm';

    const checkbox = document.createElement('input');
    checkbox.type = 'checkbox';
    checkbox.id = 'reduce-motion-toggle';
    checkbox.className = 'mr-2';
    checkbox.checked = this.userPreferences.reduceMotion || false;

    const labelText = document.createTextNode('Reduce motion');

    label.appendChild(checkbox);
    label.appendChild(labelText);
    motionControlsDiv.appendChild(label);
    controlsContainer.appendChild(motionControlsDiv);

    document.body.appendChild(controlsContainer);

    checkbox.addEventListener('change', (e) => {
      this.userPreferences.reduceMotion = e.target.checked;
      this.saveUserPreferences();
      this.applyMotionPreferences(e.target.checked);
    });
  }

  // Voice Control Integration
  setupVoiceControl() {
    if ('webkitSpeechRecognition' in window || 'SpeechRecognition' in window) {
      this.initializeVoiceRecognition();
    }
  }

  initializeVoiceRecognition() {
    const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
    this.recognition = new SpeechRecognition();

    this.recognition.continuous = false;
    this.recognition.interimResults = false;
    this.recognition.lang = 'en-US';

    this.recognition.onresult = (event) => {
      const command = event.results[0][0].transcript.toLowerCase();
      this.processVoiceCommand(command);
    };

    this.recognition.onerror = (event) => {
      console.warn('Voice recognition error:', event.error);
    };

    // Add voice control trigger
    document.addEventListener('keydown', (e) => {
      if (e.ctrlKey && e.key === ' ') {
        e.preventDefault();
        this.startVoiceRecognition();
      }
    });
  }

  startVoiceRecognition() {
    if (this.recognition) {
      this.recognition.start();
      this.announceToScreenReader('Voice control activated. Say a command.');
    }
  }

  processVoiceCommand(command) {
    const commands = {
      'go to dashboard': () => window.location.href = '/dashboard',
      'open search': () => document.getElementById('global-search-input')?.focus(),
      'show settings': () => window.location.href = '/settings',
      'close modal': () => document.querySelector('[aria-label*="close" i]')?.click(),
      'help': () => this.showKeyboardShortcutsHelp(),
      'scroll to top': () => window.scrollTo({ top: 0, behavior: 'smooth' })
    };

    if (commands[command]) {
      commands[command]();
      this.announceToScreenReader(`Executed: ${command}`);
    } else {
      this.announceToScreenReader(`Command not recognized: ${command}`);
    }
  }

  // Accessibility Monitoring and Reporting
  startAccessibilityMonitoring() {
    this.accessibilityIssues = [];

    // Periodic accessibility checks
    setInterval(() => {
      this.performAccessibilityAudit();
    }, 30000); // Check every 30 seconds

    // Generate daily accessibility report
    if (this.userPreferences.generateReports) {
      this.scheduleAccessibilityReport();
    }
  }

  performAccessibilityAudit() {
    const issues = [];

    // Quick checks for common issues
    if (!document.querySelector('h1')) {
      issues.push({ type: 'missing_h1', severity: 'high' });
    }

    if (!document.querySelector('[role="main"], main')) {
      issues.push({ type: 'missing_main_landmark', severity: 'high' });
    }

    const imagesWithoutAlt = document.querySelectorAll('img:not([alt])');
    if (imagesWithoutAlt.length > 0) {
      issues.push({ type: 'missing_alt_text', count: imagesWithoutAlt.length, severity: 'medium' });
    }

    // Update accessibility score
    this.updateAccessibilityScore(issues);

    return issues;
  }

  updateAccessibilityScore(issues) {
    const maxScore = 100;
    let score = maxScore;

    issues.forEach(issue => {
      switch (issue.severity) {
        case 'high':
          score -= 20;
          break;
        case 'medium':
          score -= 10;
          break;
        case 'low':
          score -= 5;
          break;
      }
    });

    score = Math.max(0, score);

    // Update accessibility indicator
    this.updateAccessibilityIndicator(score);

    return score;
  }

  updateAccessibilityIndicator(score) {
    let indicator = document.getElementById('accessibility-score-indicator');
    if (!indicator) {
      indicator = document.createElement('div');
      indicator.id = 'accessibility-score-indicator';
      indicator.className = 'fixed top-4 right-4 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-full w-12 h-12 flex items-center justify-center text-xs font-medium shadow-lg z-50';
      indicator.style.display = window.location.hostname === 'localhost' ? 'flex' : 'none';
      document.body.appendChild(indicator);
    }

    const color = score >= 90 ? 'text-green-600' : score >= 70 ? 'text-yellow-600' : 'text-red-600';
    indicator.className = indicator.className.replace(/text-\w+-\d+/, color);
    indicator.textContent = score;
    indicator.title = `Accessibility Score: ${score}/100`;
  }

  logAccessibilityIssue(type, data = {}) {
    this.accessibilityIssues.push({
      type,
      data,
      timestamp: new Date().toISOString(),
      url: window.location.href
    });

    // Send to analytics if available
    if (window.gtag) {
      window.gtag('event', 'accessibility_issue', {
        issue_type: type,
        page_path: window.location.pathname
      });
    }
  }

  showKeyboardShortcutsHelp() {
    const modal = document.createElement('div');
    modal.className = 'fixed inset-0 bg-gray-500 bg-opacity-75 flex items-center justify-center z-50';
    modal.id = 'shortcuts-modal';

    const modalContent = document.createElement('div');
    modalContent.className = 'bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-2xl w-full m-4 max-h-96 overflow-y-auto';

    const modalBody = document.createElement('div');
    modalBody.className = 'p-6';

    const title = document.createElement('h2');
    title.className = 'text-lg font-medium text-gray-900 dark:text-gray-100 mb-4';
    title.textContent = 'Keyboard Shortcuts';

    const grid = document.createElement('div');
    grid.className = 'grid grid-cols-1 md:grid-cols-2 gap-4 text-sm';

    // Navigation section
    const navSection = document.createElement('div');
    const navTitle = document.createElement('h3');
    navTitle.className = 'font-medium text-gray-700 dark:text-gray-300 mb-2';
    navTitle.textContent = 'Navigation';

    const navList = document.createElement('div');
    navList.className = 'space-y-1';

    const shortcuts = [
      ['Dashboard', 'Alt+1'],
      ['Search', 'Alt+S'],
      ['Settings', 'Alt+2'],
      ['Help', 'Alt+H']
    ];

    shortcuts.forEach(([label, shortcut]) => {
      const item = document.createElement('div');
      item.className = 'flex justify-between';

      const labelSpan = document.createElement('span');
      labelSpan.textContent = label;

      const kbd = document.createElement('kbd');
      kbd.className = 'px-2 py-1 bg-gray-100 dark:bg-gray-700 rounded';
      kbd.textContent = shortcut;

      item.appendChild(labelSpan);
      item.appendChild(kbd);
      navList.appendChild(item);
    });

    navSection.appendChild(navTitle);
    navSection.appendChild(navList);

    // Controls section
    const controlsSection = document.createElement('div');
    const controlsTitle = document.createElement('h3');
    controlsTitle.className = 'font-medium text-gray-700 dark:text-gray-300 mb-2';
    controlsTitle.textContent = 'Controls';

    const controlsList = document.createElement('div');
    controlsList.className = 'space-y-1';

    const controlShortcuts = [
      ['Close Modal', 'Esc'],
      ['Voice Control', 'Ctrl+Space'],
      ['Skip to Content', 'Tab']
    ];

    controlShortcuts.forEach(([label, shortcut]) => {
      const item = document.createElement('div');
      item.className = 'flex justify-between';

      const labelSpan = document.createElement('span');
      labelSpan.textContent = label;

      const kbd = document.createElement('kbd');
      kbd.className = 'px-2 py-1 bg-gray-100 dark:bg-gray-700 rounded';
      kbd.textContent = shortcut;

      item.appendChild(labelSpan);
      item.appendChild(kbd);
      controlsList.appendChild(item);
    });

    controlsSection.appendChild(controlsTitle);
    controlsSection.appendChild(controlsList);

    grid.appendChild(navSection);
    grid.appendChild(controlsSection);

    // Close button
    const buttonContainer = document.createElement('div');
    buttonContainer.className = 'mt-6 flex justify-end';

    const closeButton = document.createElement('button');
    closeButton.type = 'button';
    closeButton.className = 'px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700';
    closeButton.textContent = 'Close';
    closeButton.addEventListener('click', () => modal.remove());

    buttonContainer.appendChild(closeButton);

    modalBody.appendChild(title);
    modalBody.appendChild(grid);
    modalBody.appendChild(buttonContainer);
    modalContent.appendChild(modalBody);
    modal.appendChild(modalContent);
    document.body.appendChild(modal);
    closeButton.focus();
  }

  // Utility Functions
  isVisible(element) {
    const rect = element.getBoundingClientRect();
    const style = getComputedStyle(element);

    return rect.width > 0 &&
           rect.height > 0 &&
           style.visibility !== 'hidden' &&
           style.display !== 'none' &&
           style.opacity !== '0';
  }

  loadUserPreferences() {
    try {
      return JSON.parse(localStorage.getItem('accessibility-preferences') || '{}');
    } catch {
      return {};
    }
  }

  saveUserPreferences() {
    try {
      localStorage.setItem('accessibility-preferences', JSON.stringify(this.userPreferences));
    } catch (error) {
      console.warn('Could not save accessibility preferences:', error);
    }
  }

  // Public API
  setFontScale(scale) {
    document.documentElement.style.fontSize = `${scale}%`;
    this.userPreferences.fontScale = scale;
    this.saveUserPreferences();
    this.announceToScreenReader(`Font size set to ${scale}%`);
  }

  setContrastLevel(level) {
    document.documentElement.classList.remove('contrast-normal', 'contrast-high', 'contrast-maximum');
    document.documentElement.classList.add(`contrast-${level}`);
    this.userPreferences.contrastLevel = level;
    this.saveUserPreferences();
    this.announceToScreenReader(`Contrast level set to ${level}`);
  }

  toggleReduceMotion() {
    this.userPreferences.reduceMotion = !this.userPreferences.reduceMotion;
    this.saveUserPreferences();
    this.applyMotionPreferences(this.userPreferences.reduceMotion);
  }

  getAccessibilityReport() {
    return {
      score: this.updateAccessibilityScore(this.performAccessibilityAudit()),
      issues: this.accessibilityIssues,
      preferences: this.userPreferences,
      timestamp: new Date().toISOString()
    };
  }
}

// Initialize accessibility manager when DOM is ready
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', () => {
    window.accessibilityManager = new AccessibilityManager();
  });
} else {
  window.accessibilityManager = new AccessibilityManager();
}

// Export for use in LiveView hooks
window.AccessibilityManager = AccessibilityManager;