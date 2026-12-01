---
id: "prompt-test"
title: "Try a prompt before dictating"
source: "_bmad-output/initiative-dictation-workflows/tickets/epic-prompt-test/tickets/story-prompt-test.md"
risk: "medium"
kind: "feature"
after: []
---

# Try a prompt before dictating

## Problem

Check a real completion using an editable sample and the selected provider, model and prompt. Serves I1, I2 and I3.

## Scope

Check a real completion using an editable sample and the selected provider, model and prompt.

## Acceptance

1. **Given** Connect Handy to local Ollama, choose a downloaded text model and select a cleanup preset. Enter “Tuesday, actually Thursday” as the sample.

**When** Run the test from Post Process settings.

**Then** The panel shows the actual model reply. No sample or reply is pasted into another app or added to dictation history.

   Example: `examples/accept-completion.md`

2. **Given** Use a local endpoint without a listening provider.

**When** Run the same sample.

**Then** The test reports failure without presenting the input transcript as a successful completion.

   Example: `examples/reject-provider-failure.md`

