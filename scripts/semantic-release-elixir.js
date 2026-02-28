#!/usr/bin/env node

/**
 * Semantic Release Plugin for Elixir Mix Projects
 * Updates version in mix.exs files for Elixir umbrella and app projects
 */

const fs = require('fs');
const path = require('path');
const glob = require('glob');

let logger;

/**
 * Initialize the plugin
 */
function init(pluginConfig, context) {
  logger = context.logger || console;
  logger.log('Initializing Elixir version updater plugin');
}

/**
 * Verify plugin configuration and requirements
 */
async function verifyConditions(pluginConfig, context) {
  const { cwd } = context;
  const files = pluginConfig.files || [];

  if (files.length === 0) {
    throw new Error('No files specified for version updates');
  }

  // Check if mix.exs files exist
  for (const fileConfig of files) {
    if (fileConfig.glob) {
      const matches = glob.sync(fileConfig.path, { cwd });
      if (matches.length === 0) {
        logger.warn(`No files found matching pattern: ${fileConfig.path}`);
      }
    } else {
      const filePath = path.resolve(cwd, fileConfig.path);
      if (!fs.existsSync(filePath)) {
        throw new Error(`Required file does not exist: ${fileConfig.path}`);
      }
    }
  }

  logger.log('✅ Elixir plugin verification passed');
}

/**
 * Prepare release by updating version in mix.exs files
 */
async function prepare(pluginConfig, context) {
  const { nextRelease, cwd } = context;
  const { version } = nextRelease;
  const files = pluginConfig.files || [];

  logger.log(`🔧 Updating Elixir project versions to ${version}`);

  let updatedFiles = [];

  for (const fileConfig of files) {
    const filePaths = fileConfig.glob
      ? glob.sync(fileConfig.path, { cwd })
      : [fileConfig.path];

    for (const filePath of filePaths) {
      const fullPath = path.resolve(cwd, filePath);

      try {
        const content = fs.readFileSync(fullPath, 'utf8');
        const updatedContent = updateMixVersion(content, version, fileConfig.type);

        if (content !== updatedContent) {
          fs.writeFileSync(fullPath, updatedContent, 'utf8');
          updatedFiles.push(filePath);
          logger.log(`✅ Updated version in ${filePath}`);
        }
      } catch (error) {
        logger.error(`❌ Failed to update ${filePath}: ${error.message}`);
        throw error;
      }
    }
  }

  if (updatedFiles.length > 0) {
    logger.log(`🎉 Successfully updated ${updatedFiles.length} files with version ${version}`);
  } else {
    logger.warn('⚠️ No files were updated - versions may already be current');
  }

  return { updatedFiles };
}

/**
 * Update version in mix.exs content
 */
function updateMixVersion(content, newVersion, fileType) {
  let patterns;

  switch (fileType) {
    case 'elixir-umbrella':
      // For umbrella projects, update both version and release version
      patterns = [
        {
          // Main version: version: "x.y.z"
          regex: /(\s+version:\s+")([^"]+)(")/g,
          replacement: `$1${newVersion}$3`
        },
        {
          // Release version in releases config: version: "x.y.z"
          regex: /(\s+version:\s+")([^"]+)(",\s*(?:(?:\n|\r\n).*)*?steps:)/g,
          replacement: `$1${newVersion}$3`
        },
        {
          // Config provider paths: "/releases/x.y.z/runtime.exs"
          regex: /(releases\/)[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?(\/runtime\.exs)/g,
          replacement: `$1${newVersion}$3`
        }
      ];
      break;

    case 'elixir-app':
      // For individual apps, update version and ensure it matches umbrella
      patterns = [
        {
          // App version: version: "x.y.z"
          regex: /(\s+version:\s+")([^"]+)(")/g,
          replacement: `$1${newVersion}$3`
        }
      ];
      break;

    default:
      // Generic version update
      patterns = [
        {
          regex: /(\s+version:\s+")([^"]+)(")/g,
          replacement: `$1${newVersion}$3`
        }
      ];
  }

  let updatedContent = content;

  for (const pattern of patterns) {
    updatedContent = updatedContent.replace(pattern.regex, pattern.replacement);
  }

  return updatedContent;
}

/**
 * Generate release notes specific to Elixir projects
 */
async function generateNotes(pluginConfig, context) {
  const { nextRelease } = context;
  const { version } = nextRelease;

  // Add Elixir-specific release notes
  const elixirNotes = `

### 📦 Elixir Release Information

- **Elixir Version**: ${getElixirVersion()}
- **OTP Version**: ${getOTPVersion()}
- **Mix Environment**: Production
- **Build**: Mix release with hot code upgrade support

#### Installation

\`\`\`bash
# Download and extract release
wget https://gitlab.com/korczis/prismatic-platform/-/releases/${version}/downloads/prismatic-${version}.tar.gz
tar -xzf prismatic-${version}.tar.gz

# Start the release
./prismatic/bin/prismatic start

# Or upgrade from previous version (hot code upgrade)
./prismatic/bin/prismatic upgrade ${version}
\`\`\`

#### Health Check

\`\`\`bash
# Check application health
./prismatic/bin/prismatic rpc "Prismatic.Release.health_check()"

# Check version
./prismatic/bin/prismatic rpc "Prismatic.Release.current_version()"
\`\`\`

#### Docker

\`\`\`bash
# Run with Docker
docker run -p 4000:4000 \\
  -e DATABASE_URL=\$DATABASE_URL \\
  -e SECRET_KEY_BASE=\$SECRET_KEY_BASE \\
  registry.gitlab.com/korczis/prismatic-platform:${version}
\`\`\`
`;

  return elixirNotes;
}

/**
 * Get Elixir version from system (secure version using execFileSync)
 */
function getElixirVersion() {
  try {
    const { execFileSync } = require('child_process');
    const output = execFileSync('elixir', ['--version'], { encoding: 'utf8' });
    const match = output.match(/Elixir (\S+)/);
    return match ? match[1] : 'Unknown';
  } catch (e) {
    return 'Unknown';
  }
}

/**
 * Get OTP version from system (secure version using execFileSync)
 */
function getOTPVersion() {
  try {
    const { execFileSync } = require('child_process');
    const output = execFileSync('elixir', ['--version'], { encoding: 'utf8' });
    const match = output.match(/Erlang\/OTP (\S+)/);
    return match ? match[1] : 'Unknown';
  } catch (e) {
    return 'Unknown';
  }
}

/**
 * Success notification
 */
async function success(pluginConfig, context) {
  const { nextRelease } = context;
  logger.log(`🎉 Elixir release ${nextRelease.version} completed successfully!`);
}

/**
 * Error handling
 */
async function fail(pluginConfig, context) {
  const { errors } = context;
  logger.error('❌ Elixir release failed:', errors);
}

module.exports = {
  verifyConditions,
  prepare,
  generateNotes,
  success,
  fail
};

// Make executable as standalone script
if (require.main === module) {
  const [,, command, ...args] = process.argv;

  if (command === 'update-version') {
    const [filePath, version, fileType = 'elixir-app'] = args;
    if (!filePath || !version) {
      console.error('Usage: semantic-release-elixir.js update-version <file> <version> [type]');
      process.exit(1);
    }

    try {
      const content = fs.readFileSync(filePath, 'utf8');
      const updated = updateMixVersion(content, version, fileType);
      fs.writeFileSync(filePath, updated, 'utf8');
      console.log(`✅ Updated ${filePath} to version ${version}`);
    } catch (error) {
      console.error(`❌ Failed to update ${filePath}:`, error.message);
      process.exit(1);
    }
  } else {
    console.log('Elixir Semantic Release Plugin');
    console.log('Available commands:');
    console.log('  update-version <file> <version> [type] - Update version in mix.exs file');
  }
}