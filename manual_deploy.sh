#!/bin/bash
set -e

# Configuration
REMOTE_URL="git@github.com:korczis/prismatic-promo.git"
DEPLOY_BRANCH="main"
SOURCE_DIR="sites/promo/public"

echo "🚀 Starting manual deployment to $REMOTE_URL ($DEPLOY_BRANCH)..."

# Force clean build
echo "🔨 Building site..."
# We are in project root /Users/korczis/dev/prismatic-platform
cd sites/promo
rm -rf public
zola build
cd ../.. # Return to root



# Ensure source directory exists
if [ ! -d "$SOURCE_DIR" ]; then
    echo "❌ Error: $SOURCE_DIR does not exist. Run 'zola build' first."
    exit 1
fi

# Navigate to source directory
cd "$SOURCE_DIR"

# Initialize temporary git repository
echo "📦 Initializing temporary git repository..."
git init
git checkout -b "$DEPLOY_BRANCH"

# Add .nojekyll to bypass Jekyll processing
touch .nojekyll

# Add all files
git add .

# Commit
echo "💾 Committing deployment artifacts..."
git commit -m "Manual deploy $(date)"

# Push to remote
echo "Cc Pushing to remote (forcing)..."
git push --force "$REMOTE_URL" "$DEPLOY_BRANCH"

# Cleanup
echo "🧹 Cleaning up..."
rm -rf .git

echo "✅ Deployment complete!"
