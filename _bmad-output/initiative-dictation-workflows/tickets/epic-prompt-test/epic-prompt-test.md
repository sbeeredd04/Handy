---
type: "epic"
title: "Try a prompt before dictating"
parent: "initiative-dictation-workflows"
covers: ["R1"]
after: []
risk: "medium"
---

# Try a prompt before dictating

## Outcome

Check a real completion using an editable sample and the selected provider, model and prompt.

## Requirements

- R1. Check a real completion using an editable sample and the selected provider, model and prompt.

## Constraints

Use the configured provider and model whenever the workflow requests a completion.

## Done when

- The panel shows the actual model reply. No sample or reply is pasted into another app or added to dictation history.
- The test reports failure without presenting the input transcript as a successful completion.

## Boundaries

Changes apply to this workflow in the combined fork. Prepare the prompt tester independently for upstream review.

## References

- https://github.com/cjpais/Handy/discussions/1699
