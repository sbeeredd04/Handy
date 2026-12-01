---
id: "transcript-recovery"
title: "Paste a previous result after a dictation failure"
source: "_bmad-output/initiative-dictation-workflows/tickets/epic-transcript-recovery/tickets/story-transcript-recovery.md"
risk: "medium"
kind: "feature"
after: []
---

# Paste a previous result after a dictation failure

## Problem

Paste the latest completed transcription into the focused field with a choice of original or post-processed text. Serves I1, I2 and I3.

## Scope

Paste the latest completed transcription into the focused field with a choice of original or post-processed text.

## Acceptance

1. **Given** Finish one processed recording that has distinct original and rewritten text. Move to a scratch field.

**When** Invoke the recovery control for each text variant separately.

**Then** The first invocation chosen as original inserts the original text; choosing processed inserts its matching rewrite. Neither requires opening history or manually copying from the tray.

   Example: `examples/accept-both-versions.md`

2. **Given** Complete a raw-only transcription. Follow it with a failed or empty recognition.

**When** Use the recovery control for the original text.

**Then** The last completed nonempty transcription can still be pasted. A missing processed version is handled without returning a different entry’s rewrite.

   Example: `examples/accept-failed-next.md`

3. **Given** Start with no recoverable completed entry.

**When** Request the last transcript.

**Then** The field stays intact and no stale clipboard text is pasted.

   Example: `examples/reject-empty-history.md`

