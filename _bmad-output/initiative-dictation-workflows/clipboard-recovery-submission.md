# Keep the finished dictation on the clipboard when automatic paste fails

[Open the prefilled PR on GitHub](https://github.com/cjpais/Handy/compare/main...sbeeredd04:Handy:codex/keep-dictation-on-paste-failure?expand=1&title=Keep+the+finished+dictation+on+the+clipboard+when+automatic+paste+fails&body=%23%23+Before+Submitting+This+PR%0A%0A%2A%2APlease+submit+only+one+fix+or+feature+per+pull+request.+Pull+requests+containing+multiple+fixes+or+features+will+likely+be+closed.%2A%2A%0A%0A%2A%2APlease+confirm+you+have+done+the+following%3A%2A%2A%0A%0A-+%5B+%5D+I+have+searched+%5Bexisting+issues%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fissues%29+and+%5Bpull+requests%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fpulls%29+%28including+closed+ones%29+to+ensure+this+isn%27t+a+duplicate%0A-+%5B+%5D+I+have+read+%5BCONTRIBUTING.md%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fblob%2Fmain%2FCONTRIBUTING.md%29%0A%0A%2A%2AIf+this+is+a+feature+or+change+that+was+previously+closed%2Frejected%3A%2A%2A%0A%0A-+%5B+%5D+I+have+explained+in+the+description+below+why+this+should+be+reconsidered%0A-+%5B+%5D+I+have+gathered+community+feedback+%28link+to+discussion+below%29%0A%0A%23%23+Human+Written+Description%0A%0ATODO+for+the+contributor%3A+write+two+or+three+sentences+in+your+own+words+about+what+happened+while+dictating+and+why+this+matters+to+you.%0A%0A%23%23+Related+Issues%2FDiscussions%0A%0ARelated+to+%23110%2C+which+describes+pasting+into+an+app+that+cannot+receive+Handy%E2%80%99s+automatic+input.+PR+%232590+also+touches+clipboard+restoration+on+Linux+and+is+relevant+when+merging.%0A%0A%23%23+Community+Feedback%0A%0AThe+Remote+Desktop+example+in+%23110+explains+why+people+enable+%2A%2ACopy+to+Clipboard%2A%2A.+Recovery+matters+most+when+automatic+paste+fails.+Today+the+clipboard+paste+path+can+restore+the+old+contents+before+returning+the+input+error.+The+user+presses+Paste+and+gets+yesterday%E2%80%99s+clipboard+instead+of+the+sentence+they+just+dictated.%0A%0AWith+this+fix%2C+after+a+successful+transcription%2C+the+final+text+stays+available+for+ordinary+Paste+even+when+key+injection+fails.+With+post-processing+enabled+this+is+the+processed+result.+With+plain+dictation+it+is+the+transcript.+The+existing+clipboard+preference+controls+the+behavior.+Normal+dictation+still+inserts+the+finished+text+at+the+cursor.%0A%0A%23%23+Testing%0A%0AOn+macOS+the+standalone+branch+passed+350+Rust+library+tests+%2820+ignored%29%2C+Clippy%2C+formatting%2C+the+frontend+build%2C+lint%2C+both+Playwright+tests%2C+keyboard+tests%2C+translation+checks+and+model+catalog+checks.+Regression+tests+cover+failed+key+injection+and+failed+delivery+with+each+clipboard+preference.%0A%0ATo+check+manually%2C+enable+%2A%2ACopy+to+Clipboard%2A%2A%2C+set+the+paste+method+to+%2A%2AExternal+Script%2A%2A%2C+and+choose+a+test+script+that+exits+with+a+nonzero+status.+Dictate+a+sentence.+After+the+paste+error%2C+press+Command+%2B+V+in+a+text+editor.+Repeat+with+post-processing+enabled+and+verify+that+the+processed+wording+is+pasted.%0A%0A%23%23+Screenshots%2FVideos+%28if+applicable%29%0A%0AThis+fix+changes+clipboard+contents+after+failed+delivery+and+adds+no+UI.%0A%0A%23%23+AI+Assistance%0A%0A-+%5B+%5D+No+AI+was+used+in+this+PR%0A-+%5Bx%5D+AI+was+used%0A%0AOpenAI+Codex+implemented+the+change%2C+added+regression+coverage%2C+ran+the+checks%2C+and+prepared+the+technical+sections+of+this+description.%0A)

## Before Submitting This PR

**Please submit only one fix or feature per pull request. Pull requests containing multiple fixes or features will likely be closed.**

**Please confirm you have done the following:**

- [ ] I have searched [existing issues](https://github.com/cjpais/Handy/issues) and [pull requests](https://github.com/cjpais/Handy/pulls) (including closed ones) to ensure this isn't a duplicate
- [ ] I have read [CONTRIBUTING.md](https://github.com/cjpais/Handy/blob/main/CONTRIBUTING.md)

**If this is a feature or change that was previously closed/rejected:**

- [ ] I have explained in the description below why this should be reconsidered
- [ ] I have gathered community feedback (link to discussion below)

## Human Written Description

TODO for the contributor: write two or three sentences in your own words about what happened while dictating and why this matters to you.

## Related Issues/Discussions

Related to #110, which describes pasting into an app that cannot receive Handy’s automatic input. PR #2590 also touches clipboard restoration on Linux and is relevant when merging.

## Community Feedback

The Remote Desktop example in #110 explains why people enable **Copy to Clipboard**. Recovery matters most when automatic paste fails. Today the clipboard paste path can restore the old contents before returning the input error. The user presses Paste and gets yesterday’s clipboard instead of the sentence they just dictated.

With this fix, after a successful transcription, the final text stays available for ordinary Paste even when key injection fails. With post-processing enabled this is the processed result. With plain dictation it is the transcript. The existing clipboard preference controls the behavior. Normal dictation still inserts the finished text at the cursor.

## Testing

On macOS the standalone branch passed 350 Rust library tests (20 ignored), Clippy, formatting, the frontend build, lint, both Playwright tests, keyboard tests, translation checks and model catalog checks. Regression tests cover failed key injection and failed delivery with each clipboard preference.

To check manually, enable **Copy to Clipboard**, set the paste method to **External Script**, and choose a test script that exits with a nonzero status. Dictate a sentence. After the paste error, press Command + V in a text editor. Repeat with post-processing enabled and verify that the processed wording is pasted.

## Screenshots/Videos (if applicable)

This fix changes clipboard contents after failed delivery and adds no UI.

## AI Assistance

- [ ] No AI was used in this PR
- [x] AI was used

OpenAI Codex implemented the change, added regression coverage, ran the checks, and prepared the technical sections of this description.
