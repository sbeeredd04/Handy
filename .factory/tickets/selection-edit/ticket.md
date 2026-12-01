---
id: "selection-edit"
title: "Revise selected text by voice"
source: "_bmad-output/initiative-dictation-workflows/tickets/epic-selection-edit/tickets/story-selection-edit.md"
risk: "medium"
kind: "feature"
after: []
---

# Revise selected text by voice

## Problem

Combine the explicitly selected text with the dictated instruction and replace only that selection. Serves I1, I2 and I3.

## Scope

Combine the explicitly selected text with the dictated instruction and replace only that selection.

## Acceptance

1. **Given** In a scratch document, select only “Please kindly let me know when you are free to meet.” between untouched surrounding paragraphs. Choose the selection-edit preset.

**When** Dictate “Make this shorter” and finish.

**Then** Only the selected sentence is replaced with its revision. The spoken directive does not replace the sentence verbatim.

   Example: `examples/accept-replacement.md`

2. **Given** Select a sentence and configure an unavailable post-processing provider.

**When** Dictate a rewrite instruction.

**Then** The original selected sentence survives. An error is distinguishable from a successful rewrite.

   Example: `examples/reject-failure.md`

