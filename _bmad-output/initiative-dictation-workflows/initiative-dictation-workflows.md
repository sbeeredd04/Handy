---
type: "initiative"
title: "Dictation workflows"
risk: "medium"
after: []
---

# Dictation workflows

## Outcome

Users can test a prompt, choose how a recording is processed, revise a selection, and recover completed text after a failure.

## Requirements

- R1. Check a real completion using an editable sample and the selected provider, model and prompt.
- R2. Launch dictation with a preset shortcut or change the current recording’s preset before insertion.
- R3. Combine the explicitly selected text with the dictated instruction and replace only that selection.
- R4. Paste the latest completed transcription into the focused field with a choice of original or post-processed text.

## Done when

Each epic passes its acceptance scenarios through Handy on the fork. The prompt tester is independently reviewable. Record evidence and outstanding platform limitations for every workflow.

## Boundaries

Upstream submission follows Handy’s one-feature and human-authorship requirements.

## Verification on macOS

- The combined Rust suite passed 355 tests with 21 ignored. The opt-in local provider test also ran separately against Ollama. Five Chromium tests passed with mocked Tauri IPC. The keyboard assertions, lint checks, and translation-key coverage across 28 non-English locales passed.
- Handy’s headless CLI transcribed a synthetic 4.83-second WAV with Parakeet on Metal and produced “Please investigate why the CSV import is slow. Just diagnose it for now.”
- The live local provider returned “Thursday” for the correction sample and “Meet on Friday.” for the selected-text edit. The settings tests exercised provider failure and retry, previewing an edit, and assigning a preset shortcut.
- The native QA build launched. The external scratch-document checks for global shortcut delivery, switching while recording, replacing selected text, and recovery paste are pending macOS Accessibility authorization. These remain open in Software Factory verification.
- The combined 0.10.2 release was installed in Applications and launched with the existing profile. The installed executable matched the release artifact byte-for-byte, passed code-signature verification, and transcribed the same synthetic WAV. The installed profile retained the selected AI Agent Prompt and contained both recovery bindings. macOS Accessibility approval for this release and cross-app input delivery remain unverified.
- After Accessibility approval, the installed release logged successful Enigo initialization and global registration of both recovery shortcuts, ordinary dictation, and post-processed dictation. Cross-app insertion and selected-text replacement still require a live interaction check.
- The user confirmed that pressing Paste Last Original inserted the prior dictated passage. Its opening and ending matched a retained original. The scratch file was empty on disk, so this is user-observed native paste evidence. Recovery of a distinct saved rewrite still needs a live check.
