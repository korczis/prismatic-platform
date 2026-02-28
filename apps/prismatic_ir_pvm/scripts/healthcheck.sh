#!/bin/sh
# Health check script for Prismatic IR/PVM service

# Check if the Erlang VM is running
if ! pgrep -f "beam.smp" > /dev/null; then
    echo "ERROR: Erlang VM not running"
    exit 1
fi

# Check if the application is responsive via remote command
if /app/bin/prismatic_ir_pvm rpc "Application.started_applications()" > /dev/null 2>&1; then
    echo "OK: Service is healthy"
    exit 0
else
    echo "ERROR: Service not responding to RPC"
    exit 1
fi
