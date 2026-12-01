---
title: "Paste a previous result after a dictation failure"
ticket: 1
status: in-review
---

## Implementation

Two configurable global shortcuts insert either the latest completed dictation with its saved rewrite or the original text. History lookup skips blank recordings and file transcriptions.

## Verification

The native history test covers recovery from the same completed entry, a newer blank result and fallback to an unprocessed entry. The frozen scratch-document examples also cover the insertion step in a focused external application.
