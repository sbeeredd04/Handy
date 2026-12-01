---
id: 1
type: "story"
title: "Revise selected text by voice"
parent: "epic-selection-edit"
covers: ["R1"]
after: []
refined: true
hitl: false
risk: "medium"
---

# Revise selected text by voice

## Description

Combine the explicitly selected text with the dictated instruction and replace only that selection.

## Requirements

1. **Replacement** (R1)

**Given** In a scratch document, select only “Please kindly let me know when you are free to meet.” between untouched surrounding paragraphs. Choose the selection-edit preset.

**When** Dictate “Make this shorter” and finish.

**Then** Only the selected sentence is replaced with its revision. The spoken directive does not replace the sentence verbatim.

2. **Failure** (R1)

**Given** Select a sentence and configure an unavailable post-processing provider.

**When** Dictate a rewrite instruction.

**Then** The original selected sentence survives. An error is distinguishable from a successful rewrite.

## References

- Parent — [Revise selected text by voice](../epic-selection-edit.md)
