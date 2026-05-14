/** @type {import('tailwindcss').Config} */
const path = require('path');

// Absolute paths: relative paths break when Tailwind is invoked via Mix
// `tailwind` task with `cd: apps/prismatic_web` — content scan misses
// `top-20`, `right-4`, `bg-gray-950`, all `lg:` variants, etc.
const here = (rel) => path.join(__dirname, rel);

module.exports = {
  content: [
    here('js/**/*.js'),
    here('../lib/prismatic_web/**/*.ex'),
    here('../lib/prismatic_web/**/*.heex'),
    here('../priv/static/**/*.html'),
    here('node_modules/flowbite/**/*.js'),
  ],
  // Promo-aligned safelist (mirrors sites/promo/tailwind.config.js:9-15) so dynamic
  // grid widths used by macros aren't tree-shaken from the production bundle.
  safelist: [
    'lg:grid-cols-4',
    'lg:col-span-3',
    'lg:col-span-1',
    'lg:block',
    'lg:sticky',
  ],
  darkMode: 'class',
  theme: {
    extend: {
      fontFamily: {
        // Promo-aligned: Inter is the brand sans-serif (matches sites/promo/tailwind.config.js).
        // System fallbacks remain for offline/font-load-failure cases.
        sans: [
          'Inter',
          'ui-sans-serif',
          'system-ui',
          '-apple-system',
          'BlinkMacSystemFont',
          '"Segoe UI"',
          'Roboto',
          '"Helvetica Neue"',
          'Arial',
          '"Noto Sans"',
          'sans-serif',
          '"Apple Color Emoji"',
          '"Segoe UI Emoji"',
          '"Segoe UI Symbol"',
          '"Noto Color Emoji"',
        ],
        mono: [
          '"JetBrains Mono"',
          '"Fira Code"',
          '"Source Code Pro"',
          'ui-monospace',
          'SFMono-Regular',
          '"SF Mono"',
          'Consolas',
          '"Liberation Mono"',
          'Menlo',
          'monospace',
        ],
      },
      colors: {
        // Promo-aligned: Tailwind default `indigo` palette mapped to `primary`
        // so Flowbite buttons/badges/alerts render in promo's accent indigo
        // (matches sites/promo where dropdowns use `text-indigo-300`,
        // `hover:bg-indigo-500/10`, and active state `bg-indigo-600`).
        // Previous override pointed `primary` at sky-blue (#0ea5e9), which made
        // every Flowbite-themed control diverge from promo's visual identity.
        primary: {
          50: '#eef2ff',
          100: '#e0e7ff',
          200: '#c7d2fe',
          300: '#a5b4fc',
          400: '#818cf8',
          500: '#6366f1',
          600: '#4f46e5',
          700: '#4338ca',
          800: '#3730a3',
          900: '#312e81',
          950: '#1e1b4b',
        },
        // Dashboard palette — mirrors PrismaticWeb.DashboardTheme and
        // assets/css/dashboard-theme.css. Add new tokens in all three places.
        // Usage: bg-dashboard-bg-panel, text-dashboard-neon-cyan,
        // border-dashboard-bg-elevated, etc.
        dashboard: {
          'bg-deep': '#0a0e1a',
          'bg-panel': '#111827',
          'bg-elevated': '#1f2937',
          'neon-cyan': '#00d4ff',
          'neon-purple': '#a855f7',
          'neon-green': '#22c55e',
          'neon-orange': '#fb923c',
          'neon-red': '#ef4444',
          'neon-yellow': '#fbbf24',
          'status-healthy': '#22c55e',
          'status-warning': '#fbbf24',
          'status-critical': '#ef4444',
          'status-info': '#00d4ff',
          'status-neutral': '#6b7280',
        },
      },
      animation: {
        'fade-in': 'fadeIn 0.5s ease-in-out',
        'fade-in-up': 'fadeInUp 0.6s ease-out',
        'fade-in-down': 'fadeInDown 0.3s ease-out',
        'slide-in': 'slideIn 0.3s ease-out',
        'pulse-slow': 'pulse 3s infinite',
        'shimmer': 'shimmer 2s infinite linear',
      },
      keyframes: {
        fadeIn: {
          '0%': { opacity: '0' },
          '100%': { opacity: '1' },
        },
        fadeInUp: {
          '0%': { opacity: '0', transform: 'translateY(20px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        // Promo-aligned (sites/promo/tailwind.config.js:24-28). Used by dropdown menus.
        fadeInDown: {
          '0%': { opacity: '0', transform: 'translateY(-10px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        slideIn: {
          '0%': { transform: 'translateX(-100%)' },
          '100%': { transform: 'translateX(0)' },
        },
        shimmer: {
          '0%': { transform: 'translateX(-100%)' },
          '100%': { transform: 'translateX(100%)' },
        },
      },
      typography: (theme) => ({
        DEFAULT: {
          css: {
            maxWidth: 'none',
            color: theme('colors.gray.300'),
            fontSize: '1rem',
            lineHeight: '1.75',
            a: {
              color: theme('colors.blue.400'),
              textDecoration: 'none',
              fontWeight: '500',
              '&:hover': {
                color: theme('colors.blue.300'),
                textDecoration: 'underline',
              },
            },
            h1: {
              color: theme('colors.white'),
              fontWeight: '800',
              fontSize: '2.25em',
              marginTop: '0',
              marginBottom: '0.8em',
              letterSpacing: '-0.025em',
            },
            h2: {
              color: theme('colors.white'),
              fontWeight: '700',
              fontSize: '1.8em',
              marginTop: '1.6em',
              marginBottom: '0.6em',
              letterSpacing: '-0.025em',
            },
            h3: {
              color: theme('colors.gray.100'),
              fontWeight: '600',
              fontSize: '1.5em',
              marginTop: '1.6em',
              marginBottom: '0.6em',
            },
            h4: {
              color: theme('colors.gray.100'),
              fontWeight: '600',
              marginTop: '1.5em',
              marginBottom: '0.5em',
            },
            'code::before': {
              content: '""',
            },
            'code::after': {
              content: '""',
            },
            code: {
              color: theme('colors.pink.400'),
              fontWeight: '600',
              backgroundColor: 'rgba(255, 255, 255, 0.1)',
              padding: '0.2rem 0.4rem',
              borderRadius: '0.25rem',
            },
            pre: {
              backgroundColor: theme('colors.gray.900'),
              color: theme('colors.gray.200'),
              borderRadius: '0.5rem',
              border: `1px solid ${theme('colors.gray.800')}`,
              overflowX: 'auto',
            },
            'pre code': {
              backgroundColor: 'transparent',
              padding: '0',
              color: 'inherit',
              fontSize: 'inherit',
              fontWeight: 'inherit',
            },
            blockquote: {
              borderLeftColor: theme('colors.blue.500'),
              backgroundColor: 'rgba(59, 130, 246, 0.1)',
              color: theme('colors.gray.200'),
              fontStyle: 'italic',
              borderRadius: '0 0.5rem 0.5rem 0',
              padding: '1rem',
            },
            strong: {
              color: theme('colors.white'),
              fontWeight: '600',
            },
            th: {
              color: theme('colors.white'),
              fontWeight: '600',
            },
            hr: {
              borderColor: theme('colors.gray.800'),
              marginTop: '3em',
              marginBottom: '3em',
            },
            thead: {
              borderBottomColor: theme('colors.gray.700'),
            },
            'tbody tr': {
              borderBottomColor: theme('colors.gray.800'),
            },
          },
        },
        prismatic: {
          css: {
            '--tw-prose-body': theme('colors.gray.300'),
            '--tw-prose-headings': theme('colors.white'),
            '--tw-prose-lead': theme('colors.gray.400'),
            '--tw-prose-links': theme('colors.blue.400'),
            '--tw-prose-bold': theme('colors.white'),
            '--tw-prose-counters': theme('colors.gray.400'),
            '--tw-prose-bullets': theme('colors.gray.400'),
            '--tw-prose-hr': theme('colors.gray.700'),
            '--tw-prose-quotes': theme('colors.gray.100'),
            '--tw-prose-quote-borders': theme('colors.blue.500'),
            '--tw-prose-captions': theme('colors.gray.400'),
            '--tw-prose-code': theme('colors.pink.400'),
            '--tw-prose-pre-code': theme('colors.gray.200'),
            '--tw-prose-pre-bg': theme('colors.gray.900'),
            '--tw-prose-th-borders': theme('colors.gray.600'),
            '--tw-prose-td-borders': theme('colors.gray.700'),
          },
        },
      }),
    },
  },
  plugins: [
    require('@tailwindcss/typography'),
    require('flowbite/plugin')({
      forms: true,
      tooltips: true,
      datatables: true,
    }),
    require('./vendor/heroicons'),
  ],
};
