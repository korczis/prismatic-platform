#!/usr/bin/env python3
"""dev-catalog-scan.py — scan ~/dev and emit structured project inventory.

Source inventory -> sites/promo/data/dev_projects.json (+ relations + health).
~/dev is treated as the SOURCE, never published directly. No source code is copied.

Env:
  DEV_ROOT           source root (default: ~/dev)
  DEV_CATALOG_MODE   private | public   (default: public)
  DEV_CATALOG_MAX_DEPTH   git-repo search depth (default: 3)
  DEV_CATALOG_OUT    output dir for json (default: <promo>/data)

Exit non-zero on JSON write failure.
"""
from __future__ import annotations
import os, re, sys, json, subprocess, concurrent.futures
from pathlib import Path
from datetime import datetime, timezone

HOME = Path.home()
DEV_ROOT = Path(os.environ.get("DEV_ROOT", str(HOME / "dev"))).expanduser()
MODE = os.environ.get("DEV_CATALOG_MODE", "public").lower()
MAX_DEPTH = int(os.environ.get("DEV_CATALOG_MAX_DEPTH", "3"))
SELF = Path(__file__).resolve()
PROMO = SELF.parents[1]
OUT = Path(os.environ.get("DEV_CATALOG_OUT", str(PROMO / "data")))

SKIP_DIRS = {".git", "node_modules", "_build", "deps", "target", "dist", "public",
             ".cache", ".venv", "venv", "coverage", "tmp", "archives", ".elixir_ls",
             "gists", "docs", ".claude", ".aiad"}  # gists/docs/.claude: not dev projects

STACK_MARKERS = [
    ("mix.exs", "elixir"), ("Cargo.toml", "rust"), ("package.json", "javascript"),
    ("pyproject.toml", "python"), ("requirements.txt", "python"), ("setup.py", "python"),
    ("go.mod", "go"), ("Gemfile", "ruby"), ("composer.json", "php"),
    ("pom.xml", "java"), ("build.gradle", "java"), ("CMakeLists.txt", "cpp"),
    ("deno.json", "deno"), ("pubspec.yaml", "dart"), ("Package.swift", "swift"),
    ("config.toml", "zola"),  # refined below (needs templates/)
    ("Dockerfile", "docker"), ("docker-compose.yml", "docker"), ("fly.toml", "fly"),
]
SRC_EXT = {".ex", ".exs", ".rs", ".js", ".jsx", ".ts", ".tsx", ".py", ".go", ".rb",
           ".java", ".kt", ".c", ".cc", ".cpp", ".h", ".hpp", ".erl", ".swift",
           ".php", ".html", ".css", ".scss", ".sh", ".lua", ".zig", ".dart", ".vue"}
CONFIG_EXT = {".toml", ".yaml", ".yml", ".json", ".ini", ".cfg", ".conf", ".env"}


def run(args, cwd, timeout=40):
    try:
        return subprocess.run(args, cwd=cwd, capture_output=True, text=True,
                              timeout=timeout).stdout.strip()
    except Exception:
        return ""


def slugify(s: str) -> str:
    s = re.sub(r"[^a-zA-Z0-9]+", "-", s.lower()).strip("-")
    return s or "x"


def redact_remote(url: str) -> str:
    if not url:
        return ""
    # strip embedded credentials/tokens:  https://user:token@host/...  or  oauth2:token@
    url = re.sub(r"://[^/@]*:[^/@]*@", "://", url)
    url = re.sub(r"://[A-Za-z0-9_\-]+@", "://", url)
    # normalize ssh form to web-ish for display
    m = re.match(r"git@([^:]+):(.+?)(?:\.git)?$", url)
    if m:
        return f"https://{m.group(1)}/{m.group(2)}"
    return re.sub(r"\.git$", "", url)


def find_repos(root: Path):
    repos = []
    def walk(d: Path, depth: int):
        try:
            entries = list(os.scandir(d))
        except OSError:
            return
        names = {e.name for e in entries}
        if ".git" in names:
            repos.append(d)
            return  # top-level repo; don't descend into submodules
        if depth >= MAX_DEPTH:
            return
        for e in entries:
            if e.is_dir(follow_symlinks=False) and e.name not in SKIP_DIRS:
                walk(Path(e.path), depth + 1)
    walk(root, 0)
    return repos


def detect_stack(repo: Path):
    stacks = []
    for marker, label in STACK_MARKERS:
        if (repo / marker).exists():
            if label == "zola" and not (repo / "templates").is_dir():
                continue
            if label not in stacks:
                stacks.append(label)
    # elixir refinements
    if "elixir" in stacks:
        mix = (repo / "mix.exs")
        try:
            txt = mix.read_text(errors="ignore")
            if "phoenix" in txt.lower():
                stacks.append("phoenix")
            if "live_view" in txt.lower() or "phoenix_live_view" in txt.lower():
                stacks.append("liveview")
        except Exception:
            pass
    return stacks


def is_umbrella(repo: Path):
    mix = repo / "mix.exs"
    if not mix.exists():
        return False
    try:
        return "apps_path" in mix.read_text(errors="ignore")
    except Exception:
        return False


def git_info(repo: Path):
    branch = run(["git", "rev-parse", "--abbrev-ref", "HEAD"], repo)
    dirty = bool(run(["git", "status", "--porcelain"], repo))
    last = run(["git", "log", "-1", "--format=%cI"], repo)
    remote = redact_remote(run(["git", "remote", "get-url", "origin"], repo))
    return branch, dirty, last, remote


def classify_path(repo: Path):
    rel = repo.relative_to(DEV_ROOT)
    parts = rel.parts
    if parts and parts[0] == "github":
        return "github", "/".join(parts[:2]) if len(parts) >= 2 else "github"
    if parts and parts[0] == "deepfake-toolkit":
        return "toolkit", "/".join(parts[:2]) if len(parts) >= 2 else "deepfake-toolkit"
    if len(parts) >= 2:
        return "gitlab", parts[0]
    return "local", "(root)"


def guess_domain(name: str, stacks: list[str], path: str) -> str:
    n = (name + " " + path).lower()
    if any(k in n for k in ("osint", "recon", "investigat", "intel", "scrap", "crawl", "scan")):
        return "osint-intelligence"
    if any(k in n for k in ("prismatic", "agent", "cognit", "llm", "ai-", "neural", "mycel", "epistemic")):
        return "ai-systems"
    if any(k in n for k in ("web", "phoenix", "promo", "site", "ui", "frontend", "react", "angular", "ember")):
        return "web-platforms"
    if any(k in n for k in ("infra", "ansible", "docker", "deploy", "server", "k8s", "kube", "nix", "packer", "cluster")):
        return "infrastructure"
    if any(k in n for k in ("trad", "crypto", "bitcoin", "exchange", "market")):
        return "trading-finance"
    if "elixir" in stacks or "phoenix" in stacks:
        return "ai-systems"
    if "rust" in stacks:
        return "systems-tooling"
    return "libraries-tooling"


def guess_type(name: str, stacks: list[str], umbrella: bool) -> str:
    n = name.lower()
    if umbrella:
        return "umbrella-platform"
    if "zola" in stacks:
        return "static-site"
    if "docker" in stacks or "fly" in stacks:
        return "service"
    if any(k in n for k in ("cli", "tool", "-rs", "util")):
        return "cli-tool"
    if any(k in n for k in ("lib", "sdk", "api", "client")):
        return "library"
    if any(k in n for k in ("demo", "example", "test", "sandbox", "playground", "poc")):
        return "experiment"
    return "application"


def read_summary(repo: Path) -> str:
    for fn in ("README.md", "Readme.md", "readme.md", "README.rst", "README"):
        p = repo / fn
        if p.is_file():
            try:
                for line in p.read_text(errors="ignore").splitlines():
                    s = line.strip().lstrip("#").strip()
                    s = re.sub(r"[*_`>\[\]!]", "", s)
                    s = re.sub(r"!?\[[^\]]*\]\([^)]*\)", "", s)
                    if len(s) > 25 and not s.lower().startswith(("http", "![", "[", "|", "=", "-")):
                        return s[:220]
            except Exception:
                return ""
    return ""


def detect_commands(repo: Path, stacks: list[str]):
    cmds = {"setup": None, "run": None, "test": None, "build": None, "deploy": None}
    if (repo / "justfile").exists() or (repo / "Justfile").exists():
        cmds["run"] = "just"
    if "elixir" in stacks:
        cmds["setup"] = cmds["setup"] or "mix setup"
        cmds["test"] = cmds["test"] or "mix test"
        cmds["run"] = "mix phx.server" if "phoenix" in stacks else "iex -S mix"
    if "rust" in stacks:
        cmds["build"] = cmds["build"] or "cargo build --release"
        cmds["run"] = cmds["run"] or "cargo run"
        cmds["test"] = cmds["test"] or "cargo test"
    if "go" in stacks:
        cmds["build"] = cmds["build"] or "go build ./..."
        cmds["test"] = cmds["test"] or "go test ./..."
    if "python" in stacks:
        cmds["setup"] = cmds["setup"] or "uv venv && uv pip install -r requirements.txt"
        cmds["test"] = cmds["test"] or "pytest"
    if "javascript" in stacks:
        try:
            pj = json.loads((repo / "package.json").read_text(errors="ignore"))
            scripts = pj.get("scripts", {})
            if "build" in scripts: cmds["build"] = "npm run build"
            if "test" in scripts: cmds["test"] = "npm test"
            if "start" in scripts: cmds["run"] = "npm start"
            if "dev" in scripts: cmds["run"] = cmds["run"] or "npm run dev"
            cmds["setup"] = cmds["setup"] or "npm install"
        except Exception:
            pass
    if "zola" in stacks:
        cmds["build"] = cmds["build"] or "zola build"
        cmds["run"] = cmds["run"] or "zola serve"
    if (repo / "fly.toml").exists():
        cmds["deploy"] = "fly deploy"
    return cmds


def gather(repo: Path):
    try:
        files = run(["git", "ls-files"], repo, timeout=60).splitlines()
    except Exception:
        files = []
    src = tests = docs = cfg = 0
    has_ci = has_docker = has_license = readme = False
    for f in files:
        low = f.lower()
        ext = os.path.splitext(f)[1].lower()
        base = os.path.basename(low)
        if base.startswith("readme"):
            readme = True
        if base.startswith("license") or base.startswith("licence") or base == "copying":
            has_license = True
        if low.startswith(".github/") or low.startswith(".gitlab-ci") or "/.github/" in low or base == ".gitlab-ci.yml":
            has_ci = True
        if "dockerfile" in base or base == "docker-compose.yml":
            has_docker = True
        is_test = ("/test/" in "/" + low or "/tests/" in "/" + low or
                   base.endswith(("_test.exs", "_test.ex", ".test.js", ".test.ts",
                                  ".spec.js", ".spec.ts", "_test.py", "_test.go", "_spec.rb")))
        is_doc = (low.startswith("docs/") or "/docs/" in low or base.startswith("readme")
                  or base in ("claude.md", "agents.md") or base.startswith("adr")
                  or "runbook" in low)
        if is_test:
            tests += 1
        elif is_doc:
            docs += 1
        elif ext in SRC_EXT:
            src += 1
        elif ext in CONFIG_EXT:
            cfg += 1

    stacks = detect_stack(repo)
    umbrella = is_umbrella(repo)
    branch, dirty, last, remote = git_info(repo)
    host, namespace = classify_path(repo)
    rel = repo.relative_to(DEV_ROOT)
    name = repo.name
    display = f"~/dev/{rel}"

    # status from last commit age
    status = "unknown"; age_days = None
    if last:
        try:
            dt = datetime.fromisoformat(last)
            age_days = (datetime.now(timezone.utc) - dt.astimezone(timezone.utc)).days
            status = ("active" if age_days <= 90 else "maintained" if age_days <= 365
                      else "stale" if age_days <= 730 else "dormant")
        except Exception:
            pass

    maturity = ("core" if umbrella or src > 800 else "established" if src > 150
                else "active" if src > 20 else "seed")
    exposure = "public" if remote and ("github.com" in remote or "gitlab.com" in remote) else "private"

    risk = []
    if not readme: risk.append("missing-readme")
    if tests == 0: risk.append("no-tests")
    if dirty: risk.append("dirty-working-tree")
    if status in ("stale", "dormant"): risk.append(f"stale-{age_days}d" if age_days else "stale")
    if not has_license: risk.append("no-license")
    cmds = detect_commands(repo, stacks)
    if not any(cmds.values()): risk.append("no-run-command")
    if not has_ci: risk.append("no-ci")

    rec = {
        "slug": slugify(str(rel)),
        "name": name,
        "path_display": display,
        "namespace": namespace,
        "host": host,
        "domain": guess_domain(name, stacks, str(rel)),
        "type": guess_type(name, stacks, umbrella),
        "stack": stacks or ["unknown"],
        "status": status,
        "maturity": maturity,
        "exposure": exposure,
        "umbrella": umbrella,
        "git": {"branch": branch or "?", "dirty": dirty,
                "last_commit_at": last or None, "age_days": age_days,
                "remote": remote or None},
        "signals": {"source_files": src, "test_files": tests, "docs_files": docs,
                    "config_files": cfg, "readme": readme, "license": has_license,
                    "ci": has_ci, "docker": has_docker},
        "commands": cmds,
        "risk_flags": risk,
        "summary": read_summary(repo) or f"{name} — {', '.join(stacks) or 'unclassified'} project.",
    }
    if MODE == "private":
        rec["path_private"] = str(repo)
    return rec


def build_relations(projects):
    by_ns, by_stack, by_token = {}, {}, {}
    for p in projects:
        by_ns.setdefault(p["namespace"], []).append(p["slug"])
        for s in p["stack"]:
            by_stack.setdefault(s, []).append(p["slug"])
        tok = re.split(r"[-_]", p["name"].lower())[0]
        if len(tok) >= 4:
            by_token.setdefault(tok, []).append(p["slug"])
    clusters = []
    for ns, m in sorted(by_ns.items()):
        if len(m) > 1:
            clusters.append({"key": ns, "type": "namespace", "members": m})
    for tok, m in sorted(by_token.items()):
        if len(m) > 2:
            clusters.append({"key": tok + "-*", "type": "name-family", "members": sorted(m)})
    return {"generated_at": ts(), "clusters": clusters,
            "stack_index": {k: sorted(v) for k, v in sorted(by_stack.items())}}


def build_health(projects):
    n = len(projects)
    def count(pred): return sum(1 for p in projects if pred(p))
    stacks = {}
    for p in projects:
        for s in p["stack"]:
            stacks[s] = stacks.get(s, 0) + 1
    domains = {}
    for p in projects:
        domains[p["domain"]] = domains.get(p["domain"], 0) + 1
    return {
        "generated_at": ts(),
        "total": n,
        "active": count(lambda p: p["status"] == "active"),
        "maintained": count(lambda p: p["status"] == "maintained"),
        "stale": count(lambda p: p["status"] in ("stale", "dormant")),
        "dirty": count(lambda p: p["git"]["dirty"]),
        "undocumented": count(lambda p: not p["signals"]["readme"]),
        "untested": count(lambda p: p["signals"]["test_files"] == 0),
        "unlicensed": count(lambda p: not p["signals"]["license"]),
        "stacks": dict(sorted(stacks.items(), key=lambda x: -x[1])),
        "domains": dict(sorted(domains.items(), key=lambda x: -x[1])),
        "attention": {
            "missing_readme": [p["slug"] for p in projects if not p["signals"]["readme"]][:200],
            "no_tests": [p["slug"] for p in projects if p["signals"]["test_files"] == 0][:200],
            "dirty": [p["slug"] for p in projects if p["git"]["dirty"]][:200],
            "stale": [p["slug"] for p in projects if p["status"] in ("stale", "dormant")][:200],
            "no_license": [p["slug"] for p in projects if not p["signals"]["license"]][:200],
        },
    }


def ts():
    # deterministic-ish; allow override for reproducible builds
    return os.environ.get("DEV_CATALOG_TS") or datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def main():
    if not DEV_ROOT.is_dir():
        print(f"DEV_ROOT not found: {DEV_ROOT}", file=sys.stderr); sys.exit(2)
    repos = find_repos(DEV_ROOT)
    print(f"scanning {len(repos)} repos under {DEV_ROOT} (mode={MODE})", file=sys.stderr)
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as ex:
        projects = [p for p in ex.map(gather, repos) if p]
    # dedupe slugs deterministically
    seen = set()
    for p in sorted(projects, key=lambda x: x["path_display"]):
        base = p["slug"]; i = 1
        while p["slug"] in seen:
            i += 1
            p["slug"] = f"{base}-{i}"
        seen.add(p["slug"])
    projects.sort(key=lambda p: (p["namespace"], p["name"].lower()))
    OUT.mkdir(parents=True, exist_ok=True)
    payload = {"generated_at": ts(), "source_root": "~/dev", "mode": MODE,
               "count": len(projects), "projects": projects}
    try:
        (OUT / "dev_projects.json").write_text(json.dumps(payload, indent=2))
        (OUT / "dev_relations.json").write_text(json.dumps(build_relations(projects), indent=2))
        (OUT / "dev_health.json").write_text(json.dumps(build_health(projects), indent=2))
    except OSError as e:
        print(f"JSON write failed: {e}", file=sys.stderr); sys.exit(1)
    print(f"wrote {len(projects)} projects -> {OUT}/dev_projects.json", file=sys.stderr)


if __name__ == "__main__":
    main()
