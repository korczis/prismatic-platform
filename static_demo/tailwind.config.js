/** @type {import('tailwindcss').Config} */
module.exports = {
  // Enable dark mode via .dark class on html element
  darkMode: 'class',

  // Content paths for PurgeCSS - only scan these files for class names
  content: [
    './index.html',
    './due-diligence/index.html',
    './assets/**/*.js',
    './assets/**/*.html',
    './components/**/*.html',
  ],

  theme: {
    extend: {
      // ---- Colors ----
      colors: {
        // Primary brand colors (Prismatic theme)
        primary: {
          50: '#f8f9fc',
          100: '#e8ecf7',
          200: '#d1d9f0',
          300: '#abc6e3',
          400: '#7fa8d1',
          500: '#4f8cff',
          600: '#3566e8',
          700: '#2951d4',
          800: '#1f38a6',
          900: '#0c2d6b',
          950: '#081848',
        },

        // Extended color palette
        cyan: {
          50: '#ecf9ff',
          100: '#d1f0ff',
          200: '#a6e5ff',
          300: '#6dd5ff',
          400: '#38bdf8',
          500: '#1ab4e8',
          600: '#0a9cc9',
          700: '#0878a3',
          800: '#0a5f7f',
          900: '#0c3d52',
        },

        // Status/semantic colors
        success: '#34d399',
        warning: '#f5a524',
        error: '#f43f5e',
        info: '#38bdf8',

        // Grayscale (neutral)
        neutral: {
          0: '#ffffff',
          50: '#f9fafb',
          100: '#f3f4f6',
          200: '#e5e7eb',
          300: '#d1d5db',
          400: '#9ca3af',
          500: '#6b7280',
          600: '#4b5563',
          700: '#374151',
          800: '#1f2937',
          900: '#111827',
          950: '#030712',
        },

        // Dark theme backgrounds
        dark: {
          bg: '#080b11',
          surface: '#0f1620',
          light: '#1a2433',
          line: '#1e2a3a',
        },
      },

      // ---- Typography ----
      fontFamily: {
        sans: [
          'Inter',
          '-apple-system',
          'BlinkMacSystemFont',
          'Segoe UI',
          'Roboto',
          'Oxygen',
          'Ubuntu',
          'Cantarell',
          'Fira Sans',
          'Droid Sans',
          'Helvetica Neue',
          'sans-serif',
        ],
        mono: [
          'ui-monospace',
          'SF Mono',
          'Menlo',
          'Consolas',
          'Liberation Mono',
          'Courier New',
          'monospace',
        ],
        display: [
          'system-ui',
          '-apple-system',
          'sans-serif',
        ],
      },

      fontSize: {
        // Extended font sizes for better hierarchy
        xs: ['12px', { lineHeight: '1.5rem', letterSpacing: '0.5px' }],
        sm: ['13.5px', { lineHeight: '1.6rem', letterSpacing: '0.25px' }],
        base: ['14.5px', { lineHeight: '1.65rem' }],
        lg: ['16px', { lineHeight: '1.75rem' }],
        xl: ['18px', { lineHeight: '1.85rem' }],
        '2xl': ['22px', { lineHeight: '1.9rem', letterSpacing: '-0.2px' }],
        '3xl': ['28px', { lineHeight: '2.1rem', letterSpacing: '-0.3px' }],
        '4xl': ['36px', { lineHeight: '2.5rem', letterSpacing: '-0.4px' }],
      },

      fontWeight: {
        thin: '100',
        extralight: '200',
        light: '300',
        normal: '400',
        medium: '500',
        semibold: '600',
        bold: '700',
        extrabold: '800',
        black: '900',
      },

      // ---- Spacing ----
      spacing: {
        0: '0',
        1: '4px',
        2: '8px',
        3: '12px',
        4: '16px',
        5: '20px',
        6: '24px',
        8: '32px',
        10: '40px',
        12: '48px',
        14: '56px',
        16: '64px',
        20: '80px',
        24: '96px',
        28: '112px',
        32: '128px',
        36: '144px',
        40: '160px',
        44: '176px',
        48: '192px',
        52: '208px',
        56: '224px',
        60: '240px',
        64: '256px',
        72: '288px',
        80: '320px',
        96: '384px',
        // Custom additions
        13: '3.25rem',
        15: '3.75rem',
        17: '4.25rem',
      },

      // ---- Border Radius ----
      borderRadius: {
        none: '0',
        sm: '0.375rem',
        DEFAULT: '0.75rem',
        md: '0.75rem',
        lg: '1rem',
        xl: '1.25rem',
        '2xl': '1.5rem',
        '3xl': '1.875rem',
        full: '9999px',
      },

      // ---- Box Shadow ----
      boxShadow: {
        none: 'none',
        xs: '0 1px 2px 0 rgba(0, 0, 0, 0.05)',
        sm: '0 1px 3px 0 rgba(0, 0, 0, 0.1)',
        DEFAULT: '0 4px 12px rgba(0, 0, 0, 0.1)',
        md: '0 4px 20px rgba(0, 0, 0, 0.1)',
        lg: '0 8px 30px rgba(0, 0, 0, 0.15)',
        xl: '0 8px 30px rgba(0, 0, 0, 0.45)',
        '2xl': '0 20px 50px rgba(0, 0, 0, 0.3)',
        inner: 'inset 0 2px 4px 0 rgba(0, 0, 0, 0.05)',
      },

      // ---- Transitions/Animation ----
      transitionDuration: {
        0: '0ms',
        75: '75ms',
        100: '100ms',
        150: '150ms',
        200: '200ms',
        300: '300ms',
        500: '500ms',
        700: '700ms',
        1000: '1000ms',
      },

      animation: {
        'fade-in': 'fadeIn 0.2s ease-in-out',
        'fade-out': 'fadeOut 0.2s ease-in-out',
        'slide-in': 'slideIn 0.3s ease-out',
        'pulse-slow': 'pulse 3s cubic-bezier(0.4, 0, 0.6, 1) infinite',
        'spin-slow': 'spin 3s linear infinite',
      },

      keyframes: {
        fadeIn: {
          from: { opacity: '0' },
          to: { opacity: '1' },
        },
        fadeOut: {
          from: { opacity: '1' },
          to: { opacity: '0' },
        },
        slideIn: {
          from: {
            transform: 'translateY(8px)',
            opacity: '0',
          },
          to: {
            transform: 'translateY(0)',
            opacity: '1',
          },
        },
      },

      // ---- Opacity ----
      opacity: {
        0: '0',
        5: '0.05',
        10: '0.1',
        20: '0.2',
        25: '0.25',
        30: '0.3',
        40: '0.4',
        50: '0.5',
        60: '0.6',
        70: '0.7',
        75: '0.75',
        80: '0.8',
        90: '0.9',
        95: '0.95',
        100: '1',
      },

      // ---- Z-Index ----
      zIndex: {
        0: '0',
        10: '10',
        20: '20',
        30: '30',
        40: '40',
        50: '50',
        auto: 'auto',
      },

      // ---- Backdrop Blur ----
      backdropBlur: {
        xs: '2px',
        sm: '4px',
        DEFAULT: '12px',
        md: '16px',
        lg: '20px',
        xl: '24px',
      },

      // ---- Screen Sizes ----
      screens: {
        xs: '320px',
        sm: '640px',
        md: '768px',
        lg: '1024px',
        xl: '1280px',
        '2xl': '1536px',
      },

      // ---- Width ----
      width: {
        'screen-sm': '640px',
        'screen-md': '768px',
        'screen-lg': '1024px',
        'screen-xl': '1280px',
        'screen-2xl': '1536px',
      },

      // ---- Max Width ----
      maxWidth: {
        'screen-sm': '640px',
        'screen-md': '768px',
        'screen-lg': '1024px',
        'screen-xl': '1280px',
        'screen-2xl': '1536px',
        'screen-3xl': '1920px',
      },

      // ---- Prose (for markdown/rich text) ----
      prose: {
        DEFAULT: {
          css: {
            color: 'var(--fg)',
            a: {
              color: 'var(--primary-500)',
              '&:hover': {
                color: 'var(--primary-600)',
              },
            },
            'code::before': {
              content: '""',
            },
            'code::after': {
              content: '""',
            },
          },
        },
      },
    },
  },

  // ---- Plugins ----
  plugins: [
    // Flowbite plugin (if using npm)
    // require('flowbite/plugin'),

    // Custom plugin for semantic color utilities
    function ({ addUtilities, theme }) {
      const colors = theme('colors');
      const semanticUtilities = {
        '.text-success': { color: colors.success },
        '.text-warning': { color: colors.warning },
        '.text-error': { color: colors.error },
        '.text-info': { color: colors.info },
        '.bg-success': { backgroundColor: colors.success },
        '.bg-warning': { backgroundColor: colors.warning },
        '.bg-error': { backgroundColor: colors.error },
        '.bg-info': { backgroundColor: colors.info },
        '.border-success': { borderColor: colors.success },
        '.border-warning': { borderColor: colors.warning },
        '.border-error': { borderColor: colors.error },
        '.border-info': { borderColor: colors.info },
      };

      addUtilities(semanticUtilities);
    },

    // Custom plugin for CSS variables
    function ({ addUtilities }) {
      addUtilities({
        '.use-css-vars': {
          color: 'var(--fg)',
          backgroundColor: 'var(--bg)',
          borderColor: 'var(--line)',
        },
      });
    },
  ],

  // ---- Additional Config ----
  important: false,
  separator: ':',
  corePlugins: {},
  variantOrder: [
    'first',
    'last',
    'odd',
    'even',
    'visited',
    'checked',
    'empty',
    'read-only',
    'group-hover',
    'group-focus',
    'focus-within',
    'hover',
    'focus',
    'focus-visible',
    'active',
    'disabled',
    'dark',
    'before',
    'after',
  ],
};
