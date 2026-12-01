---
id: 1
type: "story"
title: "Paste a previous result after a dictation failure"
parent: "epic-transcript-recovery"
covers: ["R1"]
after: []
refined: true
hitl: false
risk: "medium"
---

# Paste a previous result after a dictation failure

## Description

Paste the latest completed transcription into the focused field with a choice of original or post-processed text.

## Requirements

1. **Both versions** (R1)

**Given** Finish one processed recording that has distinct original and rewritten text. Move to a scratch field.

**When** Invoke the recovery control for each text variant separately.

**Then** The first invocation chosen as original inserts the original text; choosing processed inserts its matching rewrite. Neither requires opening history or manually copying from the tray.

2. **Failed next** (R1)

**Given** Complete a raw-only transcription. Follow it with a failed or empty recognition.

**When** Use the recovery control for the original text.

**Then** The last completed nonempty transcription can still be pasted. A missing processed version is handled without returning a different entry’s rewrite.

3. **Empty history** (R1)

**Given** Start with no recoverable completed entry.

**When** Request the last transcript.

**Then** The field stays intact and no stale clipboard text is pasted.

## References

- Parent — [Paste a previous result after a dictation failure](../epic-transcript-recovery.md)
