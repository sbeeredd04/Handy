**Given** Finish one processed recording that has distinct original and rewritten text. Move to a scratch field.

**When** Invoke the recovery control for each text variant separately.

**Then** The first invocation chosen as original inserts the original text; choosing processed inserts its matching rewrite. Neither requires opening history or manually copying from the tray.
