---
type: "epic"
title: "Paste a previous result after a dictation failure"
parent: "initiative-dictation-workflows"
covers: ["R4"]
after: []
risk: "medium"
---

# Paste a previous result after a dictation failure

## Outcome

Paste the latest completed transcription into the focused field with a choice of original or post-processed text.

## Requirements

- R1. Paste the latest completed transcription into the focused field with a choice of original or post-processed text.

## Constraints

Use the configured provider and model whenever the workflow requests a completion.

## Done when

- The first invocation chosen as original inserts the original text; choosing processed inserts its matching rewrite. Neither requires opening history or manually copying from the tray.
- The last completed nonempty transcription can still be pasted. A missing processed version is handled without returning a different entry’s rewrite.
- The field stays intact and no stale clipboard text is pasted.

## Boundaries

Changes apply to this workflow in the combined fork. Prepare the prompt tester independently for upstream review.

## References

- User request, December 1, 2026; Handy tray Copy Last Transcript
