// Tailwind 3.4.13 (pinned in package.json) for app_ide, with the Flowbite plugin.
// Replaces the Play CDN and its inline config that root.html.heex used to load at runtime.
module.exports = {
  darkMode: 'class',
  content: {
    relative: true,
    files: ['../lib/**/*.{ex,heex}', './node_modules/flowbite/**/*.js'],
  },
  theme: {
    extend: {
      fontFamily: {
        sans: ['Inter', 'ui-sans-serif', 'system-ui', '-apple-system', 'sans-serif'],
        mono: ['JetBrains Mono', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', 'monospace'],
      },
      colors: {
        ide: {
          bg: '#0f172a',
          surface: '#1e293b',
          panel: '#0f172a',
          border: '#1e293b',
          'border-focus': '#334155',
          hover: '#1e293b',
          active: '#334155',
          accent: '#6366f1',
          'accent-hover': '#818cf8',
          text: '#e2e8f0',
          'text-secondary': '#94a3b8',
          'text-muted': '#64748b',
          'text-dim': '#475569',
        },
      },
      fontSize: {
        '2xs': ['0.625rem', { lineHeight: '0.875rem' }],
      },
    },
  },
  plugins: [require('flowbite/plugin')],
};
