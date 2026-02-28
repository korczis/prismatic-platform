import { LiveViewHook } from '../types';

export interface ThemeToggleHook extends LiveViewHook {
  idPrefix: string;
  initializeTheme(): void;
  bindThemeToggle(): void;
  toggleTheme(): void;
  updateAllThemeIcons(): void;
}

export const ThemeToggleHook: ThemeToggleHook = {
  idPrefix: '',
  el: null as unknown as HTMLElement,
  pushEvent: null as any,
  pushEventTo: null as any,
  handleEvent: null as any,
  upload: null as any,
  uploadTo: null as any,

  mounted() {
    this.idPrefix = this.el.dataset.idPrefix || '';
    this.initializeTheme();
    this.bindThemeToggle();
  },

  initializeTheme() {
    // Set initial theme based on localStorage or system preference
    const savedTheme = localStorage.getItem('color-theme');
    const systemDarkMode = window.matchMedia('(prefers-color-scheme: dark)').matches;

    if (savedTheme === 'dark' || (!savedTheme && systemDarkMode)) {
      document.documentElement.classList.add('dark');
    } else {
      document.documentElement.classList.remove('dark');
    }

    // Update all theme icons after setting the theme
    this.updateAllThemeIcons();
  },

  bindThemeToggle() {
    this.el.addEventListener('click', (e) => {
      e.preventDefault();
      this.toggleTheme();
    });
  },

  toggleTheme() {
    const isDarkMode = document.documentElement.classList.contains('dark');

    if (isDarkMode) {
      document.documentElement.classList.remove('dark');
      localStorage.setItem('color-theme', 'light');
    } else {
      document.documentElement.classList.add('dark');
      localStorage.setItem('color-theme', 'dark');
    }

    // Update all theme toggle icons across the page
    this.updateAllThemeIcons();
  },

  updateAllThemeIcons() {
    const isDarkMode = document.documentElement.classList.contains('dark');
    const prefixes = ['desktop', 'mobile'];

    prefixes.forEach((prefix) => {
      const darkIcon = document.getElementById(`${prefix}-theme-toggle-dark-icon`);
      const lightIcon = document.getElementById(`${prefix}-theme-toggle-light-icon`);

      if (darkIcon && lightIcon) {
        if (isDarkMode) {
          // In dark mode, show sun icon (to switch back to light)
          darkIcon.classList.add('hidden');
          lightIcon.classList.remove('hidden');
        } else {
          // In light mode, show moon icon (to switch to dark)
          darkIcon.classList.remove('hidden');
          lightIcon.classList.add('hidden');
        }
      }
    });
  },

  updated() {
    // Re-apply theme state after LiveView updates
    this.idPrefix = this.el.dataset.idPrefix || '';
    this.updateAllThemeIcons();
  },
};
