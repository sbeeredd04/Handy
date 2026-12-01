---
type: "epic"
title: "Revise selected text by voice"
parent: "initiative-dictation-workflows"
covers: ["R3"]
after: []
risk: "medium"
---

# Revise selected text by voice

## Outcome

Combine the explicitly selected text with the dictated instruction and replace only that selection.

## Requirements

- R1. Combine the explicitly selected text with the dictated instruction and replace only that selection.

## Constraints

Use the configured provider and model whenever the workflow requests a completion.

## Done when

- Only the selected sentence is replaced with its revision. The spoken directive does not replace the sentence verbatim.
- The original selected sentence survives. An error is distinguishable from a successful rewrite.

## Boundaries

Changes apply to this workflow in the combined fork. Prepare the prompt tester independently for upstream review.

## References

- https://github.com/cjpais/Handy/pull/1610
