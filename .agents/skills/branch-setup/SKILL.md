---
name: branch-setup
description: Set up, build, launch, troubleshoot or generate workflow examples for Branch, the macOS canvas for Codex and herdr sessions from heyyyyyyi/branch. Use for first-run onboarding, not for Git branch operations.
---

# Branch setup

Work on the Mac that will run Branch. In a remote or non-macOS environment, give the local quick start instead of reporting a successful install. Respond in the user's language.

## Find the project

- When this skill is in a Branch checkout, use that checkout. A standalone installation contains only this skill. Prefer an existing user-designated Branch checkout with `Sources/main.swift`, `Resources/index.html`, and bundle ID `local.branch.workspace` in `Info.plist`.
- For a fresh setup with no checkout, clone `https://github.com/heyyyyyyi/branch.git` using `git clone --depth 1` into a new directory in the user's workspace. Preserve any existing checkout and local edits. For a check-only request, skip the clone.
- Use the helper next to this SKILL.md. Give it the absolute checkout path as the second argument when available. The examples assume the current directory is the checkout.

## Start or diagnose

1. Run `bash .agents/skills/branch-setup/scripts/setup.sh --check "$PWD"`. For a standalone check without a checkout, use the installed helper's absolute path with just `--check`. If the user only wants diagnostics, stop here.
2. Run the same helper with `--start "$PWD"` for first use. It builds if missing, verifies the app, and asks macOS to open it. For a build-only request use `--build`. An existing bundle is reused by `--start`. When the user wants a rebuild, make sure any open Branch editor is saved and the app has quit before using `--build`. Leave the app in `dist/Branch.app` unless the user requests another location.
3. Confirm the window if available. Distinguish an open request from a visible window. If the shell lacks access to the desktop, report the verified app path and how to open it from Finder. The build is ad hoc signed. Do not bypass macOS security controls.

## First use

For an Orbit walkthrough, run the helper with `--demo "$PWD"` and offer the resulting `dist/Orbit.json` for **设置 → 导入画布副本**. If already generated, reuse that file. This builds a separate example with local HTML, VS Code and public documentation links. It does not create a Codex session. The file contains local paths, so generate it on the target Mac and keep the checkout in place.

For Agent evaluation, API latency, or A/B experiment templates, run the helper with `--examples "$PWD"`. It creates three importable boards in `dist/Examples/` and preserves existing files. Keep the checkout and adjacent `views/` directory in place. Offer the relevant JSON for **设置 → 导入画布副本**. Refer to `docs/examples/README.md` for the sample walkthroughs. The reports use fictional local data. Codex and Notion cards are unbound until edited. Do not attach a personal session or page on the user's behalf unless asked.

- If the board is empty, suggest **试用示例脑图** for a local example. On an existing board, leave it intact. For a non-mutating check open the quick input with ⌃⌥ B or ⌘ K in Branch, type `/`, then dismiss with Esc. Don't submit a test session, import a board, or send a prompt just to check the installation.
- For a real named session, explain `/p 会话名` → Return → select a project directory → Tab for GUI or herdr → Return. Shift + Return on the project creates the session and card in the background. The name is not sent to the model. In contrast, `/s` submits a task in herdr.
- If projects are missing, check that the CLI supports the local project API and shares the same Codex home as the GUI. For herdr, check the running service and the terminal selected in Branch settings. Neither integration is required for the basic canvas. Never expose account files or session contents in a setup report.
- Return what worked, any unavailable integration, and the next useful action. Use the checkout's `docs/guide.md` for shortcuts and data locations.
