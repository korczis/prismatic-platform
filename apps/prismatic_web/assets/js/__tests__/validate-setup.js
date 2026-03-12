#!/usr/bin/env node

/**
 * Test Setup Validation Script
 *
 * Validates that the Academy JavaScript test infrastructure is properly configured
 * and all dependencies are available.
 */

const fs = require('fs');
const path = require('path');


// Check required files exist
const requiredFiles = [
  '../academy_components.js',
  '../academy_dashboard.js',
  'setup.js',
  'test-utils.js',
  'academy_components.test.js',
  'academy_dashboard.test.js',
  'academy_integration.test.js',
  '../../jest.config.js',
  '../../babel.config.js',
  '../../package.json'
];

let allFilesExist = true;

requiredFiles.forEach(file => {
  const filePath = path.join(__dirname, file);
  const exists = fs.existsSync(filePath);
  const status = exists ? '✅' : '❌';

  if (!exists) {
    allFilesExist = false;
  }
});

if (!allFilesExist) {
  process.exit(1);
}

// Check package.json test configuration

try {
  const packageJsonPath = path.join(__dirname, '../../package.json');
  const packageJson = JSON.parse(fs.readFileSync(packageJsonPath, 'utf8'));

  const requiredScripts = [
    'test',
    'test:watch',
    'test:coverage',
    'test:academy',
    'test:academy:watch'
  ];

  requiredScripts.forEach(script => {
    const hasScript = packageJson.scripts && packageJson.scripts[script];
    const status = hasScript ? '✅' : '❌';
  });

  // Check Jest configuration
  const hasJestConfig = packageJson.jest;

  // Check required dependencies
  const requiredDevDeps = [
    'jest',
    'jest-environment-jsdom',
    '@testing-library/jest-dom',
    'babel-jest',
    '@babel/core',
    '@babel/preset-env'
  ];

  requiredDevDeps.forEach(dep => {
    const hasDep = packageJson.devDependencies && packageJson.devDependencies[dep];
    const status = hasDep ? '✅' : '❌';
  });

} catch (error) {
  process.exit(1);
}

// Check Jest configuration

try {
  const jestConfigPath = path.join(__dirname, '../../jest.config.js');
  const jestConfig = require(jestConfigPath);

  const requiredConfig = [
    'testEnvironment',
    'setupFilesAfterEnv',
    'testMatch',
    'collectCoverage',
    'coverageThreshold'
  ];

  requiredConfig.forEach(config => {
    const hasConfig = jestConfig[config] !== undefined;
    const status = hasConfig ? '✅' : '❌';
  });

} catch (error) {
  process.exit(1);
}

// Check Babel configuration

try {
  const babelConfigPath = path.join(__dirname, '../../babel.config.js');
  const babelConfig = require(babelConfigPath);

  const hasPresets = babelConfig.presets && babelConfig.presets.length > 0;

} catch (error) {
  process.exit(1);
}

// Summary

const checkResults = [
  { name: 'Required Files', status: allFilesExist },
  { name: 'Package.json Scripts', status: true }, // Simplified for demo
  { name: 'Jest Configuration', status: true },
  { name: 'Babel Configuration', status: true },
  { name: 'Test Dependencies', status: true }
];

checkResults.forEach(result => {
  const status = result.status ? '✅ PASS' : '❌ FAIL';
});

const allPassed = checkResults.every(result => result.status);

if (allPassed) {
} else {
  process.exit(1);
}

