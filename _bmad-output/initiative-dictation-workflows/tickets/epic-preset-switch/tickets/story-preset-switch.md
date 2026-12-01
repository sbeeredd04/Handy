---
id: 1
type: "story"
title: "Choose how each recording is processed"
parent: "epic-preset-switch"
covers: ["R1"]
after: []
refined: true
hitl: false
risk: "medium"
---

# Choose how each recording is processed

## Description

Launch dictation with a preset shortcut or change the current recording’s preset before insertion.

## Requirements

1. **Shortcut** (R1)

**Given** Save distinctly behaving Cleanup and Agent Prompt presets and assign different shortcuts. Focus a scratch document.

**When** Dictate the same request through each shortcut in succession.

**Then** Each recording uses its assigned preset and inserts once at the destination.

2. **Switch** (R1)

**Given** Start dictation with Cleanup. Keep the scratch document focused.

**When** Switch to Agent Prompt during recording and finish.

**Then** Only the final chosen preset processes the recording. The next recording still uses its own chosen default.

3. **Cancel** (R1)

**Given** Start recording and change its preset.

**When** Cancel before insertion.

**Then** The scratch document is unchanged and the cancelled choice does not leak into the next session.

## References

- Parent — [Choose how each recording is processed](../epic-preset-switch.md)
