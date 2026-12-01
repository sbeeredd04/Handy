---
id: "preset-switch"
title: "Choose how each recording is processed"
source: "_bmad-output/initiative-dictation-workflows/tickets/epic-preset-switch/tickets/story-preset-switch.md"
risk: "medium"
kind: "feature"
after: []
---

# Choose how each recording is processed

## Problem

Launch dictation with a preset shortcut or change the current recording’s preset before insertion. Serves I1, I2 and I3.

## Scope

Launch dictation with a preset shortcut or change the current recording’s preset before insertion.

## Acceptance

1. **Given** Save distinctly behaving Cleanup and Agent Prompt presets and assign different shortcuts. Focus a scratch document.

**When** Dictate the same request through each shortcut in succession.

**Then** Each recording uses its assigned preset and inserts once at the destination.

   Example: `examples/accept-shortcut.md`

2. **Given** Start dictation with Cleanup. Keep the scratch document focused.

**When** Switch to Agent Prompt during recording and finish.

**Then** Only the final chosen preset processes the recording. The next recording still uses its own chosen default.

   Example: `examples/accept-switch.md`

3. **Given** Start recording and change its preset.

**When** Cancel before insertion.

**Then** The scratch document is unchanged and the cancelled choice does not leak into the next session.

   Example: `examples/reject-cancel.md`

