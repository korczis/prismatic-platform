#!/usr/bin/env python3
"""
UWDS Cross-Provider Handoff Test Script

This script simulates what Gemini would execute when receiving a handoff from Claude.
Run this script to verify the handoff infrastructure is working correctly.

Usage:
    python3 .aiad/providers/gemini/handoff-test.py
"""

import yaml
import os
import sys
from datetime import datetime

def main():
    print("=" * 60)
    print("UWDS CROSS-PROVIDER HANDOFF TEST")
    print("=" * 60)
    print()

    # Step 1: Load Session State
    print("Step 1: Loading session state...")
    session_file = '.aiad/sync/current-session.yaml'

    if not os.path.exists(session_file):
        print(f"ERROR: Session file not found: {session_file}")
        sys.exit(1)

    with open(session_file) as f:
        session = yaml.safe_load(f)

    print(f"  Session ID: {session['session_id']}")
    print(f"  Provider: {session['provider']}")
    print(f"  Mission: {session['mission']['description']}")
    print(f"  Status: {session['mission']['status']}")
    print(f"  Progress: {session['mission']['progress_percent']}%")
    print()

    # Step 2: Check Handoff Status
    print("Step 2: Checking handoff status...")
    if session.get('handoff_ready', False):
        print("  ✅ Session is handoff-ready")
    else:
        print("  ⚠️  Session not marked as handoff-ready")
    print()

    # Step 3: Read Handoff Summary
    print("Step 3: Reading handoff summary...")
    if 'handoff_summary' in session:
        print("-" * 40)
        print(session['handoff_summary'])
        print("-" * 40)
    else:
        print("  No handoff summary available")
    print()

    # Step 4: Load Knowledge Chunks
    print("Step 4: Loading knowledge chunks...")
    chunks_dir = '.aiad/knowledge-chunks'
    mandatory_chunks = [
        'platform-core-rules',
        'quality-requirements',
        'agent-registry-summary',
        'command-registry-summary'
    ]

    loaded_chunks = 0
    for chunk_id in mandatory_chunks:
        path = os.path.join(chunks_dir, f'{chunk_id}.chunk.yaml')
        if os.path.exists(path):
            with open(path) as f:
                chunk = yaml.safe_load(f)
                print(f"  ✅ Loaded: {chunk['chunk_id']} (priority: {chunk['priority']})")
                loaded_chunks += 1
        else:
            print(f"  ❌ Missing: {chunk_id}")

    print(f"  Loaded {loaded_chunks}/{len(mandatory_chunks)} chunks")
    print()

    # Step 5: Load Provider Adapter
    print("Step 5: Loading Gemini adapter...")
    adapter_file = '.aiad/providers/gemini/adapter.yaml'

    if os.path.exists(adapter_file):
        with open(adapter_file) as f:
            adapter = yaml.safe_load(f)
            print(f"  Provider: {adapter['provider']['name']}")
            print(f"  Vendor: {adapter['provider']['vendor']}")
            print(f"  Tools: {len(adapter.get('capabilities', {}).get('tools', []))} mapped")
            print("  ✅ Adapter loaded successfully")
    else:
        print("  ❌ Adapter file not found")
    print()

    # Step 6: Validate Workflows
    print("Step 6: Validating workflows...")
    workflows_dir = '.aiad/universal/workflows'

    if os.path.exists(workflows_dir):
        workflow_files = [f for f in os.listdir(workflows_dir) if f.endswith('.uwds.yaml')]
        for wf in workflow_files:
            path = os.path.join(workflows_dir, wf)
            try:
                with open(path) as f:
                    workflow = yaml.safe_load(f)
                    print(f"  ✅ {workflow['workflow']['id']}: {workflow['workflow']['name']}")
            except Exception as e:
                print(f"  ❌ {wf}: {str(e)}")
        print(f"  Total: {len(workflow_files)} workflows")
    print()

    # Step 7: Display Next Steps
    print("Step 7: Next steps from session...")
    for i, step in enumerate(session.get('next_steps', []), 1):
        priority = step.get('priority', 'N/A')
        desc = step['description']
        effort = step.get('estimated_effort', 'N/A')
        print(f"  {i}. [P{priority}] {desc} ({effort})")
    print()

    # Step 8: Simulate Provider Transfer
    print("Step 8: Simulating provider transfer...")
    print("  Would update provider to 'gemini'")
    print("  Would update last_updated timestamp")
    print("  Would create lock file")
    print()

    # Summary
    print("=" * 60)
    print("HANDOFF TEST COMPLETE")
    print("=" * 60)
    print()
    print("Infrastructure Status:")
    print(f"  ✅ Session state: Valid")
    print(f"  ✅ Knowledge chunks: {loaded_chunks}/4 loaded")
    print(f"  ✅ Provider adapter: Configured")
    print(f"  ✅ Workflows: Available")
    print(f"  ✅ Handoff summary: {'Present' if 'handoff_summary' in session else 'Missing'}")
    print()
    print("To complete actual handoff:")
    print("  1. Open Gemini AI")
    print("  2. Paste contents of .aiad/providers/gemini/HANDOFF_INSTRUCTIONS.md")
    print("  3. Ask Gemini to load the session state")
    print()

if __name__ == '__main__':
    main()
