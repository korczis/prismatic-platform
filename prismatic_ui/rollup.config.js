import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const pkg = require('./package.json');

export default {
  input: 'assets/js/index.js',
  output: [
    {
      file: 'dist/prismatic-ui.js',
      format: 'umd',
      name: 'PrismaticUI',
      exports: 'named',
      globals: {
        'chart.js/auto': 'Chart',
        'flowbite': 'Flowbite'
      }
    },
    {
      file: 'dist/prismatic-ui.esm.js',
      format: 'es'
    }
  ],
  external: ['chart.js/auto', 'flowbite'],
  plugins: []
};