**Given** Complete a raw-only transcription. Follow it with a failed or empty recognition.

**When** Use the recovery control for the original text.

**Then** The last completed nonempty transcription can still be pasted. A missing processed version is handled without returning a different entry’s rewrite.
