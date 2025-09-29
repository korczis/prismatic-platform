/**
 * Advanced Theme Management System for Prismatic Web Interface
 *
 * This module provides comprehensive theme management capabilities including:
 * - System theme detection and automatic switching
 * - Theme persistence across sessions using localStorage
 * - Advanced theme customization options
 * - Accessibility features and reduced motion support
 * - Smooth transitions and animations
 * - Integration with Flowbite design system
 */

class ThemeManager {
  constructor() {
    this.currentTheme = 'system';
    this.systemTheme = this.getSystemTheme();
    this.customColors = {
      primary: 'indigo',
      accent: 'purple',
    };
    this.accessibility = {
      reduceMotion: false,
      highContrast: false,
      largeText: false,
    };

    this.init();
  }

  /**
   * Initialize the theme management system
   */
  init() {
    // Load saved preferences
    this.loadThemePreferences();

    // Set up system theme detection
    this.setupSystemThemeDetection();

    // Apply initial theme
    this.applyTheme();

    // Set up accessibility features
    this.setupAccessibilityFeatures();

    console.log('Advanced Theme Manager initialized');
  }

  /**
   * Get the current system theme preference
   */
  getSystemTheme() {
    if (window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches) {
      return 'dark';
    }
    return 'light';
  }

  /**
   * Set up system theme detection with media query listener
   */
  setupSystemThemeDetection() {
    if (window.matchMedia) {
      const mediaQuery = window.matchMedia('(prefers-color-scheme: dark)');

      // Modern browsers
      if (mediaQuery.addEventListener) {
        mediaQuery.addEventListener('change', (e) => {
          this.systemTheme = e.matches ? 'dark' : 'light';
          if (this.currentTheme === 'system') {
            this.applyTheme();
          }
        });
      } else {
        // Fallback for older browsers
        mediaQuery.addListener((e) => {
          this.systemTheme = e.matches ? 'dark' : 'light';
          if (this.currentTheme === 'system') {
            this.applyTheme();
          }
        });
      }
    }
  }

  /**
   * Load theme preferences from localStorage
   */
  loadThemePreferences() {
    try {
      const saved = localStorage.getItem('prismatic-theme-preferences');
      if (saved) {
        const preferences = JSON.parse(saved);
        this.currentTheme = preferences.theme || 'system';
        this.customColors = preferences.colors || this.customColors;
        this.accessibility = preferences.accessibility || this.accessibility;
      }
    } catch (error) {
      console.warn('Failed to load theme preferences:', error);
    }
  }

  /**
   * Save theme preferences to localStorage
   */
  saveThemePreferences() {
    try {
      const preferences = {
        theme: this.currentTheme,
        colors: this.customColors,
        accessibility: this.accessibility,
        timestamp: Date.now(),
      };
      localStorage.setItem('prismatic-theme-preferences', JSON.stringify(preferences));
    } catch (error) {
      console.warn('Failed to save theme preferences:', error);
    }
  }

  /**
   * Set the theme mode (light, dark, or system)
   */
  setTheme(theme) {
    if (['light', 'dark', 'system'].includes(theme)) {
      this.currentTheme = theme;
      this.applyTheme();
      this.saveThemePreferences();
      this.updateThemeButtons();
    }
  }

  /**
   * Apply the current theme to the document
   */
  applyTheme() {
    const effectiveTheme = this.currentTheme === 'system' ? this.systemTheme : this.currentTheme;

    // Apply theme class
    if (effectiveTheme === 'dark') {
      document.documentElement?.classList.add('dark');
    } else {
      document.documentElement?.classList.remove('dark');
    }

    // Apply custom colors
    this.applyCustomColors();

    // Apply accessibility preferences
    this.applyAccessibilitySettings();

    // Update theme toggle buttons
    this.updateThemeButtons();

    // Dispatch theme change event
    this.dispatchThemeChangeEvent(effectiveTheme);
  }

  /**
   * Apply custom color scheme
   */
  applyCustomColors() {
    const root = document.documentElement;
    if (!root) {
      return;
    }

    // Define color mappings
    const colorMappings = {
      indigo: {
        50: '#eef2ff',
        500: '#6366f1',
        600: '#4f46e5',
        700: '#4338ca',
      },
      blue: {
        50: '#eff6ff',
        500: '#3b82f6',
        600: '#2563eb',
        700: '#1d4ed8',
      },
      purple: {
        50: '#faf5ff',
        500: '#a855f7',
        600: '#9333ea',
        700: '#7c3aed',
      },
      emerald: {
        50: '#ecfdf5',
        500: '#10b981',
        600: '#059669',
        700: '#047857',
      },
      orange: {
        50: '#fff7ed',
        500: '#f97316',
        600: '#ea580c',
        700: '#c2410c',
      },
      red: {
        50: '#fef2f2',
        500: '#ef4444',
        600: '#dc2626',
        700: '#b91c1c',
      },
    };

    const primaryColors = colorMappings[this.customColors.primary];
    if (primaryColors) {
      Object.entries(primaryColors).forEach(([shade, value]) => {
        root.style.setProperty(`--color-primary-${shade}`, value);
      });
    }
  }

  /**
   * Apply accessibility settings
   */
  applyAccessibilitySettings() {
    const root = document.documentElement;
    if (!root) {
      return;
    }

    // Reduced motion
    if (this.accessibility.reduceMotion) {
      root.style.setProperty('--transition-duration', '0s');
      root.style.setProperty('--animation-duration', '0s');
    } else {
      root.style.removeProperty('--transition-duration');
      root.style.removeProperty('--animation-duration');
    }

    // High contrast
    if (this.accessibility.highContrast) {
      root.classList.add('high-contrast');
    } else {
      root.classList.remove('high-contrast');
    }

    // Large text
    if (this.accessibility.largeText) {
      root.classList.add('large-text');
    } else {
      root.classList.remove('large-text');
    }
  }

  /**
   * Set up accessibility features detection
   */
  setupAccessibilityFeatures() {
    // Detect system reduce motion preference
    if (window.matchMedia) {
      const motionQuery = window.matchMedia('(prefers-reduced-motion: reduce)');
      this.accessibility.reduceMotion = motionQuery.matches;

      motionQuery.addEventListener('change', (e) => {
        this.accessibility.reduceMotion = e.matches;
        this.applyAccessibilitySettings();
      });
    }
  }

  /**
   * Update theme toggle button states
   */
  updateThemeButtons() {
    const effectiveTheme = this.currentTheme === 'system' ? this.systemTheme : this.currentTheme;

    // Update all theme toggle buttons
    document.querySelectorAll('[data-theme-toggle]').forEach((button) => {
      if (!button) {
        return;
      }
      const lightIcon = button.querySelector('[id$="-light-icon"]');
      const darkIcon = button.querySelector('[id$="-dark-icon"]');
      const systemIcon = button.querySelector('[id$="-system-icon"]');

      if (lightIcon && darkIcon) {
        if (this.currentTheme === 'system' && systemIcon) {
          // Show system icon
          lightIcon.classList.add('hidden');
          darkIcon.classList.add('hidden');
          systemIcon.classList.remove('hidden');
        } else if (effectiveTheme === 'dark') {
          // Show sun icon (for switching to light)
          lightIcon.classList.add('hidden');
          darkIcon.classList.remove('hidden');
          if (systemIcon) {
            systemIcon.classList.add('hidden');
          }
        } else {
          // Show moon icon (for switching to dark)
          lightIcon.classList.remove('hidden');
          darkIcon.classList.add('hidden');
          if (systemIcon) {
            systemIcon.classList.add('hidden');
          }
        }
      }
    });

    // Update dropdown selections
    document.querySelectorAll('[data-theme]').forEach((item) => {
      const theme = item.dataset.theme;
      if (theme === this.currentTheme) {
        item.classList.add('selected');
        item.setAttribute('aria-selected', 'true');
      } else {
        item.classList.remove('selected');
        item.setAttribute('aria-selected', 'false');
      }
    });
  }

  /**
   * Dispatch theme change event
   */
  dispatchThemeChangeEvent(theme) {
    const event = new CustomEvent('themechange', {
      detail: {
        theme: theme,
        currentSelection: this.currentTheme,
        systemTheme: this.systemTheme,
        customColors: this.customColors,
        accessibility: this.accessibility,
      },
    });
    document.dispatchEvent(event);
  }

  /**
   * Set custom color scheme
   */
  setCustomColor(type, color) {
    if (
      ['primary', 'accent'].includes(type) &&
      ['indigo', 'blue', 'purple', 'emerald', 'orange', 'red'].includes(color)
    ) {
      this.customColors[type] = color;
      this.applyCustomColors();
      this.saveThemePreferences();
    }
  }

  /**
   * Set accessibility preference
   */
  setAccessibility(feature, enabled) {
    if (['reduceMotion', 'highContrast', 'largeText'].includes(feature)) {
      this.accessibility[feature] = enabled;
      this.applyAccessibilitySettings();
      this.saveThemePreferences();
    }
  }

  /**
   * Reset all preferences to defaults
   */
  resetToDefaults() {
    this.currentTheme = 'system';
    this.customColors = {
      primary: 'indigo',
      accent: 'purple',
    };
    this.accessibility = {
      reduceMotion: false,
      highContrast: false,
      largeText: false,
    };

    this.applyTheme();
    this.saveThemePreferences();
  }

  /**
   * Export theme configuration
   */
  exportConfiguration() {
    return {
      theme: this.currentTheme,
      colors: this.customColors,
      accessibility: this.accessibility,
      version: '1.0',
      exported: new Date().toISOString(),
    };
  }

  /**
   * Import theme configuration
   */
  importConfiguration(config) {
    try {
      if (config.version && config.theme) {
        this.currentTheme = config.theme;
        this.customColors = config.colors || this.customColors;
        this.accessibility = config.accessibility || this.accessibility;

        this.applyTheme();
        this.saveThemePreferences();
        return true;
      }
    } catch (error) {
      console.error('Failed to import theme configuration:', error);
    }
    return false;
  }
}

// Initialize global theme manager
const themeManager = new ThemeManager();

// Phoenix LiveView Hooks
export const ThemeManagementHooks = {
  /**
   * Advanced Theme Toggle Hook
   * Handles complex theme switching with system detection
   */
  AdvancedThemeToggle: {
    mounted() {
      this.el.setAttribute('data-theme-toggle', 'true');

      this.el.addEventListener('click', () => {
        // Cycle through themes: light -> dark -> system -> light
        const currentTheme = themeManager.currentTheme;
        let nextTheme;

        switch (currentTheme) {
          case 'light':
            nextTheme = 'dark';
            break;
          case 'dark':
            nextTheme = 'system';
            break;
          case 'system':
          default:
            nextTheme = 'light';
            break;
        }

        themeManager.setTheme(nextTheme);

        // Add click animation
        this.el.classList.add('scale-95');
        setTimeout(() => {
          this.el.classList.remove('scale-95');
        }, 150);
      });

      // Initial button state update
      themeManager.updateThemeButtons();
    },
  },

  /**
   * Theme Settings Panel Hook
   * Manages the comprehensive theme settings interface
   */
  ThemeSettingsPanel: {
    mounted() {
      // Handle theme mode radio buttons
      this.el.querySelectorAll('input[name="theme-mode"]').forEach((radio) => {
        radio.addEventListener('change', (e) => {
          if (e.target.checked) {
            themeManager.setTheme(e.target.value);
          }
        });
      });

      // Handle color swatch selection
      this.el.querySelectorAll('[data-color]').forEach((swatch) => {
        swatch.addEventListener('click', () => {
          const color = swatch.dataset.color;
          themeManager.setCustomColor('primary', color);

          // Update UI selection state
          this.el.querySelectorAll('[data-color]').forEach((s) => s.classList.remove('selected'));
          swatch.classList.add('selected');
        });
      });

      // Handle accessibility checkboxes
      this.el.querySelectorAll('input[type="checkbox"]').forEach((checkbox) => {
        checkbox.addEventListener('change', (e) => {
          const feature = e.target.id.replace(/^[^-]*-/, '').replace(/-/g, '');
          const featureMap = {
            reducemotion: 'reduceMotion',
            highcontrast: 'highContrast',
            largetext: 'largeText',
          };

          const mappedFeature = featureMap[feature.toLowerCase()];
          if (mappedFeature) {
            themeManager.setAccessibility(mappedFeature, e.target.checked);
          }
        });
      });

      // Handle reset button
      const resetBtn = this.el.querySelector('[data-action="reset"]');
      if (resetBtn) {
        resetBtn.addEventListener('click', () => {
          if (confirm('Reset all theme settings to defaults?')) {
            themeManager.resetToDefaults();
            this.updatePanelState();
          }
        });
      }

      // Handle export/import buttons
      const exportBtn = this.el.querySelector('[data-action="export"]');
      if (exportBtn) {
        exportBtn.addEventListener('click', () => {
          const config = themeManager.exportConfiguration();
          const blob = new Blob([JSON.stringify(config, null, 2)], {
            type: 'application/json',
          });
          const url = URL.createObjectURL(blob);
          const a = document.createElement('a');
          a.href = url;
          a.download = 'prismatic-theme-config.json';
          a.click();
          URL.revokeObjectURL(url);
        });
      }

      // Initial panel state
      this.updatePanelState();
    },

    updatePanelState() {
      // Update radio button selection
      const themeRadio = this.el.querySelector(`input[value="${themeManager.currentTheme}"]`);
      if (themeRadio) {
        themeRadio.checked = true;
      }

      // Update color selection
      this.el.querySelectorAll('[data-color]').forEach((swatch) => {
        if (swatch.dataset.color === themeManager.customColors.primary) {
          swatch.classList.add('selected');
        } else {
          swatch.classList.remove('selected');
        }
      });

      // Update accessibility checkboxes
      Object.entries(themeManager.accessibility).forEach(([feature, enabled]) => {
        const checkbox = this.el.querySelector(`#${feature.toLowerCase()}`);
        if (checkbox) {
          checkbox.checked = enabled;
        }
      });
    },
  },

  /**
   * Theme Dropdown Hook
   * Handles compact theme selector dropdown
   */
  ThemeDropdown: {
    mounted() {
      // Handle dropdown item clicks
      this.el.querySelectorAll('[data-theme]').forEach((item) => {
        item.addEventListener('click', () => {
          const theme = item.dataset.theme;
          themeManager.setTheme(theme);

          // Close dropdown (assuming Flowbite dropdown)
          const dropdown = this.el.querySelector('[data-dropdown-toggle]');
          if (dropdown && window.FlowbiteDropdown) {
            dropdown.click(); // Toggle to close
          }
        });
      });

      // Update dropdown state on theme changes
      document.addEventListener('themechange', () => {
        themeManager.updateThemeButtons();
      });
    },
  },

  /**
   * Theme Preview Hook
   * Handles interactive theme preview cards
   */
  ThemePreview: {
    mounted() {
      const theme = this.el.dataset.theme;

      this.el.addEventListener('click', () => {
        if (this.el.dataset.interactive !== 'false') {
          themeManager.setTheme(theme);

          // Add selection visual feedback
          this.el.classList.add('ring-2', 'ring-indigo-500');
          setTimeout(() => {
            this.el.classList.remove('ring-2', 'ring-indigo-500');
          }, 1000);
        }
      });
    },
  },
};

// Export for use in main hooks file
export default ThemeManagementHooks;
