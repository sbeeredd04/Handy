# Choose the writing preset before a recording ends

[Open the prefilled PR on GitHub](https://github.com/cjpais/Handy/compare/main...sbeeredd04:Handy:codex/choose-recording-preset?expand=1&title=Choose+the+writing+preset+before+a+recording+ends&body=%23%23+Before+Submitting+This+PR%0A%0A%2A%2APlease+submit+only+one+fix+or+feature+per+pull+request.+Pull+requests+containing+multiple+fixes+or+features+will+likely+be+closed.%2A%2A%0A%0A%2A%2APlease+confirm+you+have+done+the+following%3A%2A%2A%0A%0A-+%5Bx%5D+I+have+searched+%5Bexisting+issues%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fissues%29+and+%5Bpull+requests%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fpulls%29+%28including+closed+ones%29+to+ensure+this+isn%27t+a+duplicate%0A-+%5Bx%5D+I+have+read+%5BCONTRIBUTING.md%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fblob%2Fmain%2FCONTRIBUTING.md%29%0A%0A%2A%2AIf+this+is+a+feature+or+change+that+was+previously+closed%2Frejected%3A%2A%2A%0A%0A-+%5B+%5D+I+have+explained+in+the+description+below+why+this+should+be+reconsidered%0A-+%5B+%5D+I+have+gathered+community+feedback+%28link+to+discussion+below%29%0A%0ANot+applicable+to+this+submission.%0A%0A%23%23+Human+Written+Description%0A%0ATODO+for+the+contributor%3A+write+two+or+three+sentences+in+your+own+words+about+what+happened+while+dictating+and+why+this+matters+to+you.%0A%0A%23%23+Related+Issues%2FDiscussions%0A%0ARelated+to+discussion+%231164%2C+where+users+describe+switching+between+writing+tasks+that+need+different+prompts.%0A%0A%23%23+Community+Feedback%0A%0AI+use+Handy+for+everyday+writing+and+for+giving+instructions+to+AI+tools.+Sometimes+I%E2%80%99m+halfway+through+speaking+before+I+know+whether+I+want+light+cleanup+or+a+structured+prompt+for+a+coding+agent.+I+developed+the+recording+picker+so+I+can+make+that+choice+in+the+same+take+and+keep+my+cursor+in+the+app+where+I%E2%80%99m+writing.%0A%0AA+Slack+message+and+a+request+to+a+coding+agent+need+different+wording.+Today%2C+if+you+notice+the+wrong+preset+after+starting+to+speak%2C+changing+it+means+interrupting+dictation+or+recording+again.%0A%0AWith+post-processing+enabled%2C+the+recording+pill+shows+the+active+preset.+Click+its+name%2C+choose+another+saved+prompt+or+%2A%2APlain+Dictation%2A%2A%2C+and+finish+the+same+recording.+On+macOS%2C+the+list+opens+inside+the+recording+panel+so+choosing+a+preset+does+not+require+switching+to+Handy+Settings.+The+waveform+and+live+transcript+stay+visible+beside+the+list.+The+choice+lasts+for+this+recording+only.+Turning+post-processing+off+restores+the+standard+waveform+and+cancel+button.%0A%0A%23%23+Testing%0A%0AOn+macOS+the+standalone+branch+passed+the+production+frontend+build%2C+lint%2C+translation+checks%2C+formatting%2C+Clippy%2C+three+Playwright+tests+and+349+Rust+tests+%2820+ignored%29.+Browser+coverage+exercises+both+recording+layouts%2C+a+preset+change%2C+and+disabling+post-processing+between+recordings.+The+picker+test+opens+the+list%2C+chooses+an+item%2C+and+checks+that+the+overlay+returns+to+recording.+A+native+AppKit+check+with+a+real+WKWebView+and+an+open+Settings+test+window+verified+that+showing%2C+resizing%2C+clicking+inside%2C+hiding+and+reopening+the+recording+panel+preserved+the+foreground+app.+The+reproducible+AppKit+check+and+its+command+are+in+%60src-tauri%2Ftests%2Fmacos%2Foverlay_focus.m%60.+An+actual+mouse+click+in+the+contributor%E2%80%99s+editor+is+still+a+manual+check.+Model+language+coverage%2C+catalog+consistency+and+keyboard+tests+also+passed.%0A%0AI+reproduced+the+macOS+abort+on+the+first+overlay+show.+With+the+fix%2C+an+isolated+Handy+build+completed+three+compact%2Flive%2Fhide+cycles.+With+Handy+Settings+visible+and+Cursor+in+front%2C+native+mouse+events+delivered+to+the+actual+pill+and+Rewrite+row+selected+the+action+while+the+foreground+process+stayed+Cursor.%0A%0A%23%23+Screenshots%2FVideos+%28if+applicable%29%0A%0A%21%5BPreset+picker+at+native+width%5D%28https%3A%2F%2Fraw.githubusercontent.com%2Fsbeeredd04%2FHandy%2Fa001ee5%2F_bmad-output%2Finitiative-dictation-workflows%2Frecording-preset-control.png%29%0A%0A%21%5BOpen+recording+preset+list+on+macOS+%28browser+rendering%29%5D%28https%3A%2F%2Fraw.githubusercontent.com%2Fsbeeredd04%2FHandy%2Fcodex%2Frecording-pill-presets%2F_bmad-output%2Finitiative-dictation-workflows%2Frecording-preset-list.png%29%0A%0A%23%23+AI+Assistance%0A%0A-+%5B+%5D+No+AI+was+used+in+this+PR%0A-+%5Bx%5D+AI+was+used%0A%0AOpenAI+Codex+implemented+the+change%2C+added+regression+coverage%2C+ran+the+checks%2C+and+prepared+the+technical+sections+of+this+description.%0A%0ACodex+also+helped+edit+the+workflow+summary+in+Community+Feedback+using+the+contributor%E2%80%99s+account.%0A)

## Before Submitting This PR

**Please submit only one fix or feature per pull request. Pull requests containing multiple fixes or features will likely be closed.**

**Please confirm you have done the following:**

- [x] I have searched [existing issues](https://github.com/cjpais/Handy/issues) and [pull requests](https://github.com/cjpais/Handy/pulls) (including closed ones) to ensure this isn't a duplicate
- [x] I have read [CONTRIBUTING.md](https://github.com/cjpais/Handy/blob/main/CONTRIBUTING.md)

**If this is a feature or change that was previously closed/rejected:**

- [ ] I have explained in the description below why this should be reconsidered
- [ ] I have gathered community feedback (link to discussion below)

Not applicable to this submission.

## Human Written Description

TODO for the contributor: write two or three sentences in your own words about what happened while dictating and why this matters to you.

## Related Issues/Discussions

Related to discussion #1164, where users describe switching between writing tasks that need different prompts.

## Community Feedback

I use Handy for everyday writing and for giving instructions to AI tools. Sometimes I’m halfway through speaking before I know whether I want light cleanup or a structured prompt for a coding agent. I developed the recording picker so I can make that choice in the same take and keep my cursor in the app where I’m writing.

A Slack message and a request to a coding agent need different wording. Today, if you notice the wrong preset after starting to speak, changing it means interrupting dictation or recording again.

With post-processing enabled, the recording pill shows the active preset. Click its name, choose another saved prompt or **Plain Dictation**, and finish the same recording. On macOS, the list opens inside the recording panel so choosing a preset does not require switching to Handy Settings. The waveform and live transcript stay visible beside the list. The choice lasts for this recording only. Turning post-processing off restores the standard waveform and cancel button.

## Testing

On macOS the standalone branch passed the production frontend build, lint, translation checks, formatting, Clippy, three Playwright tests and 349 Rust tests (20 ignored). Browser coverage exercises both recording layouts, a preset change, and disabling post-processing between recordings. The picker test opens the list, chooses an item, and checks that the overlay returns to recording. A native AppKit check with a real WKWebView and an open Settings test window verified that showing, resizing, clicking inside, hiding and reopening the recording panel preserved the foreground app. The reproducible AppKit check and its command are in `src-tauri/tests/macos/overlay_focus.m`. An actual mouse click in the contributor’s editor is still a manual check. Model language coverage, catalog consistency and keyboard tests also passed.

I reproduced the macOS abort on the first overlay show. With the fix, an isolated Handy build completed three compact/live/hide cycles. With Handy Settings visible and Cursor in front, native mouse events delivered to the actual pill and Rewrite row selected the action while the foreground process stayed Cursor.

## Screenshots/Videos (if applicable)

![Preset picker at native width](https://raw.githubusercontent.com/sbeeredd04/Handy/a001ee5/_bmad-output/initiative-dictation-workflows/recording-preset-control.png)

![Open recording preset list on macOS (browser rendering)](https://raw.githubusercontent.com/sbeeredd04/Handy/codex/recording-pill-presets/_bmad-output/initiative-dictation-workflows/recording-preset-list.png)

## AI Assistance

- [ ] No AI was used in this PR
- [x] AI was used

OpenAI Codex implemented the change, added regression coverage, ran the checks, and prepared the technical sections of this description.

Codex also helped edit the workflow summary in Community Feedback using the contributor’s account.
