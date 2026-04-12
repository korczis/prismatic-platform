#!/usr/bin/env python3
import subprocess, json, os, re
from collections import Counter, defaultdict
base = '/Users/korczis/dev/prismatic-platform'

def collect_issues(apps):
    all_issues = []
    for app in apps:
        print(f"Scanning {app}...")
        result = subprocess.run(['mix', 'credo', '--strict', '--format', 'json'],
            cwd=os.path.join(base, app), capture_output=True, text=True, timeout=300)
        stdout = result.stdout
        idx = stdout.find('{\n  "issues"')
        if idx == -1: idx = stdout.find('{"issues"')
        if idx >= 0:
            data = json.loads(stdout[idx:])
            for issue in data.get('issues', []):
                fn = issue['filename']
                if not fn.startswith('/'): issue['filename'] = os.path.join(base, app, fn)
                all_issues.append(issue)
    return all_issues
def fix_alias_order(fp):
