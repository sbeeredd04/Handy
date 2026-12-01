---
type: "epic"
title: "Choose how each recording is processed"
parent: "initiative-dictation-workflows"
covers: ["R2"]
after: []
risk: "medium"
---

# Choose how each recording is processed

## Outcome

Launch dictation with a preset shortcut or change the current recording’s preset before insertion.

## Requirements

- R1. Launch dictation with a preset shortcut or change the current recording’s preset before insertion.

## Constraints

Use the configured provider and model whenever the workflow requests a completion.

## Done when

- Each recording uses its assigned preset and inserts once at the destination.
- Only the final chosen preset processes the recording. The next recording still uses its own chosen default.
- The scratch document is unchanged and the cancelled choice does not leak into the next session.

## Boundaries

Changes apply to this workflow in the combined fork. Prepare the prompt tester independently for upstream review.

## References

- https://github.com/cjpais/Handy/discussions/1164
