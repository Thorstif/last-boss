---
name: verify
description: Run the Last Boss Simulator quality gate (parse check, unit tests, smoke scenario, visual scenarios) and report the results. Use before saying any task is done, or when asked to verify or check the game.
argument-hint: "[scenario names, comma-separated]"
allowed-tools: Bash(tools/check.sh *) Bash(tools/test.sh *) Bash(tools/scenario.sh *)
---

Run the gates in order. If one fails, fix the cause and re-run that gate before moving on, unless the user only asked for a report.

1. `tools/check.sh`
2. `tools/test.sh`
3. `tools/scenario.sh smoke_all_scenes`
4. Visual scenarios: run `$ARGUMENTS` if given. Otherwise, if the change touched `scenes/`, UI, camera or input, run the scenarios that cover those flows (`ls tests/scenarios/`). If none covers the change, write one with the `scenario` skill first.

For every scenario run:

- Read `.test_traces/<name>/summary.md` first.
- Open the PNG of every failed step and say what is wrong in it.
- For UI/layout changes, open **every** step's PNG, not only failures. Check for clipped or overlapping text, elements off-screen, wrong z-order, and anything that would be hard to tap on a phone. A scenario that passes but looks wrong is a failure.
- If screenshots are OFF in the summary, say so: the run was headless and nothing visual was verified.

Report as a short table: gate, result, one-line note. List anything you could not run and why. Do not call the task done if any gate failed or was skipped without a reason the user accepted.
