# Claude Code setup kit: Last Boss Simulator

Copy everything into the Godot project root (next to `project.godot`), then follow the battleplan doc.

```
CLAUDE.md                         Rules, commands, architecture, authority for Claude
.godot-version                    Pinned engine version, checked by every tools/ script
project.godot.snippet             Settings to merge into project.godot (autoloads, typing-as-error, renderer)
.gutconfig.json                   GUT config (install GUT into addons/gut separately)
gdlintrc                          gdlint config (line length 120)
.gitignore                        Ignores .godot/, traces, bridge files; keeps *.uid
.mcp.json                         Optional godot-mcp server (project scope)

tools/check.sh                    Headless parse check (+ gdlint) — all, --changed, or files
tools/test.sh                     GUT unit tests, headless
tools/scenario.sh                 Step scenarios with screenshots (xvfb-run when no display)
tools/export_web.sh               Headless Web export to build/web
tools/bridge.py                   CLI for driving a running game through DevBridge
tools/_common.sh                  Shared setup for the scripts
tools/ci/load_resource.gd         Loads a .tscn/.tres headlessly (used by the edit hook)
tools/dev/dev_bridge.gd           Autoload: file-polling command bridge (debug + --dev-bridge only)
tools/dev/debug_grid_overlay.gd   Autoload: labelled A1–L8 screen grid (F3 / --grid)
tools/dev/dev_input.gd            Synthetic tap/action input shared by scenarios and the bridge

tests/runner/                     Scenario runner scene, Scenario base, ScenarioContext API, TraceLogger
tests/scenarios/                  smoke_all_scenes (loads every scene) + boss_turn_example (template)
tests/unit/                       Example GUT test
scripts/core/action_point_pool.gd Example pure-logic core class the test covers

.claude/settings.json             Permissions + PostToolUse (check edited file) + Stop (check & test) hooks
.claude/hooks/                    The two hook scripts (need jq)
.claude/skills/verify/            /verify — full quality gate
.claude/skills/scenario/          /scenario <name> — write, run, diagnose a scenario
.devcontainer/                    Sandbox image: Godot 4.7.2, Xvfb + Mesa, export templates, gdtoolkit, Node,
                                  and init-firewall.sh (outbound allow-list: Anthropic, GitHub, npm, PyPI)
```

Requires Godot 4.5 or newer (the runner uses the `Logger` API); pinned to 4.7.2.

## Running Claude unattended

Use `claude --dangerously-skip-permissions` only inside the devcontainer, never on the host. The
container starts `init-firewall.sh` on every start; it blocks all outbound traffic except the hosts
in `ALLOWED_DOMAINS` and GitHub's published ranges, and refuses to finish unless a listed host is
reachable and `example.com` is not. To allow another host, add it to that list and rebuild.
