---
id: 1
type: "story"
title: "Try a prompt before dictating"
parent: "epic-prompt-test"
covers: ["R1"]
after: []
refined: true
hitl: false
risk: "medium"
---

# Try a prompt before dictating

## Description

Check a real completion using an editable sample and the selected provider, model and prompt.

## Requirements

1. **Completion** (R1)

**Given** Connect Handy to local Ollama, choose a downloaded text model and select a cleanup preset. Enter “Tuesday, actually Thursday” as the sample.

**When** Run the test from Post Process settings.

**Then** The panel shows the actual model reply. No sample or reply is pasted into another app or added to dictation history.

2. **Provider failure** (R1)

**Given** Use a local endpoint without a listening provider.

**When** Run the same sample.

**Then** The test reports failure without presenting the input transcript as a successful completion.

## References

- Parent — [Try a prompt before dictating](../epic-prompt-test.md)
