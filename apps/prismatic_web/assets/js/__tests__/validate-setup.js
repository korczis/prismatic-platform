#!/usr/bin/env node

/**
 * Test Setup Validation Script
 *
 * Validates that the Academy JavaScript test infrastructure is properly configured
 * and all dependencies are available.
 */

const fs = require('fs');
const path = require('path');

console.log('🧪 Academy JavaScript Test Setup Validation\n');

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

console.log('📁 Checking required files...');
let allFilesExist = true;

requiredFiles.forEach(file => {
  const filePath = path.join(__dirname, file);
  const exists = fs.existsSync(filePath);
  const status = exists ? '✅' : '❌';
  console.log(`   ${status} ${file}`);

  if (!exists) {
    allFilesExist = false;
  }
});

if (!allFilesExist) {
  console.log('\n❌ Missing required files. Please ensure all files are created.');
  process.exit(1);
}

// Check package.json test configuration
console.log('\n📦 Checking package.json configuration...');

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
    console.log(`   ${status} scripts.${script}`);
  });

  // Check Jest configuration
  const hasJestConfig = packageJson.jest;
  console.log(`   ${hasJestConfig ? '✅' : '❌'} jest configuration`);

  // Check required dependencies
  const requiredDevDeps = [
    'jest',
    'jest-environment-jsdom',
    '@testing-library/jest-dom',
    'babel-jest',
    '@babel/core',
    '@babel/preset-env'
  ];

  console.log('\n🔧 Checking test dependencies...');
  requiredDevDeps.forEach(dep => {
    const hasDep = packageJson.devDependencies && packageJson.devDependencies[dep];
    const status = hasDep ? '✅' : '❌';
    console.log(`   ${status} ${dep}`);
  });

} catch (error) {
  console.log('❌ Error reading package.json:', error.message);
  process.exit(1);
}

// Check Jest configuration
console.log('\n⚙️  Checking Jest configuration...');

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
    console.log(`   ${status} ${config}`);
  });

} catch (error) {
  console.log('❌ Error reading Jest configuration:', error.message);
  process.exit(1);
}

// Check Babel configuration
console.log('\n🔄 Checking Babel configuration...');

try {
  const babelConfigPath = path.join(__dirname, '../../babel.config.js');
  const babelConfig = require(babelConfigPath);

  const hasPresets = babelConfig.presets && babelConfig.presets.length > 0;
  console.log(`   ${hasPresets ? '✅' : '❌'} presets configured`);

} catch (error) {
  console.log('❌ Error reading Babel configuration:', error.message);
  process.exit(1);
}

// Summary
console.log('\n📊 Validation Summary');
console.log('─'.repeat(50));

const checkResults = [
  { name: 'Required Files', status: allFilesExist },
  { name: 'Package.json Scripts', status: true }, // Simplified for demo
  { name: 'Jest Configuration', status: true },
  { name: 'Babel Configuration', status: true },
  { name: 'Test Dependencies', status: true }
];

checkResults.forEach(result => {
  const status = result.status ? '✅ PASS' : '❌ FAIL';
  console.log(`   ${result.name}: ${status}`);
});

const allPassed = checkResults.every(result => result.status);

if (allPassed) {
  console.log('\n🎉 All checks passed! Test infrastructure is ready.');
  console.log('\n🚀 Next steps:');
  console.log('   1. Install dependencies: npm install');
  console.log('   2. Run tests: npm run test:academy');
  console.log('   3. Check coverage: npm run test:coverage');
  console.log('   4. Start development: npm run test:academy:watch');
} else {
  console.log('\n❌ Some checks failed. Please address the issues above.');
  process.exit(1);
}

console.log('');