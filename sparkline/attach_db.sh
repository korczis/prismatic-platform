#!/bin/bash
set -e

echo "Attaching sparkline-db to sparkline app..."
echo "y" | flyctl postgres attach sparkline-db --app sparkline --database-name sparkline

echo "Database attached successfully!"
echo "Checking status..."
flyctl status -a sparkline
