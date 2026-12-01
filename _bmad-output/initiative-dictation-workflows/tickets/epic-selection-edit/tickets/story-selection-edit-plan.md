---
title: "Revise selected text by voice"
ticket: 1
status: in-review
---

## Implementation

On macOS the explicit selection workflow captures the selection and verifies its identity before applying the model output. The Rewrite text panel also accepts source and editing instruction separately.

## Verification

The Chromium settings test exercises an edit preview and stale-result handling with a mocked bridge. The Rust verifier exercised a real local provider and received “Meet on Friday.” Applying a revision to a selected sentence in a separate app requires macOS Accessibility permission.
