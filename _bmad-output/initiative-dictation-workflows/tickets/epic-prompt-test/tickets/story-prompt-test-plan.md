---
title: "Try a prompt before dictating"
ticket: 1
status: in-review
---

## Implementation

Post Process settings accepts a sample for the saved prompt. The command runs a real provider completion and displays its output or failure without dispatching dictation insertion.

## Verification

The Chromium settings test covers disabled blank input, a provider error, retry, and returned text using a mocked Tauri bridge. A separate Rust test sent a synthetic correction through the Handy provider path to local Ollama and received “Thursday”.
