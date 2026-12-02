# Revise selected text with a spoken editing instruction

[Review the rewrite-only diff against the picker branch](https://github.com/sbeeredd04/Handy/compare/codex/choose-recording-preset...codex/rewrite-selected-text). After the picker lands upstream, rebase this branch if needed and [open the prefilled PR](https://github.com/cjpais/Handy/compare/main...sbeeredd04:Handy:codex/rewrite-selected-text?expand=1&title=Revise+selected+text+with+a+spoken+editing+instruction&body=%23%23+Before+Submitting+This+PR%0A%0A%2A%2APlease+submit+only+one+fix+or+feature+per+pull+request.+Pull+requests+containing+multiple+fixes+or+features+will+likely+be+closed.%2A%2A%0A%0A%2A%2APlease+confirm+you+have+done+the+following%3A%2A%2A%0A%0A-+%5Bx%5D+I+have+searched+%5Bexisting+issues%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fissues%29+and+%5Bpull+requests%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fpulls%29+%28including+closed+ones%29+to+ensure+this+isn%27t+a+duplicate%0A-+%5Bx%5D+I+have+read+%5BCONTRIBUTING.md%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fblob%2Fmain%2FCONTRIBUTING.md%29%0A%0A%2A%2AIf+this+is+a+feature+or+change+that+was+previously+closed%2Frejected%3A%2A%2A%0A%0A-+%5Bx%5D+I+have+explained+in+the+description+below+why+this+should+be+reconsidered%0A-+%5Bx%5D+I+have+gathered+community+feedback+%28link+to+discussion+below%29%0A%0A%23%23+Human+Written+Description%0A%0ATODO+for+the+contributor%3A+write+two+or+three+sentences+in+your+own+words+about+what+happened+while+dictating+and+why+this+matters+to+you.%0A%0A%23%23+Related+Issues%2FDiscussions%0A%0A%5BDiscussion+%231818%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fdiscussions%2F1818%29+requests+selected-text+editing.+%5BEarlier+PR+%231001%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fpull%2F1001%29+was+closed+during+the+feature+freeze.+The+maintainer+specifically+cited+the+missing+PR-template+answers+and+community+request.%0A%0A%23%23+Community+Feedback%0A%0AI+often+dictate+a+prompt+for+a+coding+agent+and+then+realize+that+one+sentence+asks+for+too+much.+I+developed+Rewrite+so+I+can+highlight+that+sentence+and+say+%E2%80%9Cjust+diagnose+it+for+now%2C+don%E2%80%99t+change+the+code%2C%E2%80%9D+while+keeping+the+background+I+already+wrote.+When+the+editor+only+exposes+the+selection+through+Copy%2C+I+can+paste+the+revised+passage+myself.%0A%0ADiscussion+%231818+now+records+the+use+case%2C+a+contributor%E2%80%99s+Windows+prototype%2C+and+interest+in+macOS+support.+The+narrower+proposal+here+lets+a+Mac+user+highlight+existing+text%2C+choose+Rewrite+during+recording%2C+and+dictate+an+instruction+such+as+%E2%80%9Ckeep+the+background%2C+but+ask+for+diagnosis+only.%E2%80%9D+This+branch+builds+on+the+recording+picker.+It+also+includes+a+manual+source-and-instruction+preview+in+Settings.%0A%0AOnly+the+selected+passage+and+spoken+instruction+go+to+the+configured+provider.+Handy+checks+the+selection+again+before+replacing+it.+When+a+result+exists+but+the+app+refuses+replacement%2C+users+with+Copy+to+Clipboard+enabled+can+paste+the+rewrite+themselves.+Ordinary+dictation+keeps+its+existing+delivery+path.%0A%0AWith+Copy+to+Clipboard+enabled%2C+explicitly+choosing+Rewrite+can+read+the+highlighted+text+using+the+original+app%E2%80%99s+Copy+command.+The+fallback+requires+matching+text+from+two+fresh+clipboard+updates+and+leaves+the+rewrite+available+for+the+user+to+paste.+This+also+supports+copying+terminal+output+without+inserting+it+into+a+running+shell.%0A%0A%23%23+Testing%0A%0AOn+macOS%2C+351+Rust+tests+and+four+browser+tests+passed.+The+browser+preview+test+checks+that+the+source+and+instruction+stay+separate+and+clears+a+stale+result+after+the+source+changes.+Clippy%2C+formatting%2C+the+frontend+build%2C+lint%2C+keyboard+tests%2C+translation+coverage%2C+model+language+coverage+and+catalog+consistency+passed.+The+combined+fork+also+exercised+the+provider+path+with+local+Ollama.+Cross-app+behavior+varies+with+the+target+app%E2%80%99s+macOS+Accessibility+support.%0A%0AThe+picker+retains+the+selection+available+when+recording+starts+and+validates+it+before+replacement.+A+native+range+regression+uses+two+occurrences+of+Tuesday%2C+refuses+to+edit+when+the+selection+moves+to+the+other+occurrence%2C+then+changes+only+the+originally+selected+word.+The+combined+fork+passed+356+Rust+tests%2C+six+browser+tests%2C+and+a+local+Ollama+rewrite+check.+The+native+regression+also+starts+without+a+focused+accessibility+control%2C+retains+the+original+foreground+application%2C+refuses+recovery+after+an+app+switch%2C+and+resolves+the+selection+once+the+original+editor+exposes+it.+Physical+dictation+and+selected-text+replacement+in+the+contributor%E2%80%99s+editor+remain+manual+acceptance+checks.%0A%0ANative+checks+cover+stale+and+changing+pasteboard+contents%2C+focus+changes%2C+and+clipboard-only+delivery.+The+editor+and+terminal+keyboard+workflows+still+require+manual+verification+on+this+build.%0A%0A%23%23+Screenshots%2FVideos+%28if+applicable%29%0A%0A%21%5BRewrite+preview+using+a+sample+sentence%5D%28https%3A%2F%2Fraw.githubusercontent.com%2Fsbeeredd04%2FHandy%2Fcodex%2Frecording-pill-presets%2F_bmad-output%2Finitiative-dictation-workflows%2Frewrite-preview.png%29%0A%0A%23%23+AI+Assistance%0A%0A-+%5B+%5D+No+AI+was+used+in+this+PR%0A-+%5Bx%5D+AI+was+used%0A%0AOpenAI+Codex+implemented+the+change%2C+added+regression+coverage%2C+ran+the+checks%2C+and+prepared+the+technical+sections+of+this+description.%0A%0ACodex+also+helped+edit+the+workflow+summary+in+Community+Feedback+using+the+contributor%E2%80%99s+account.%0A).

## Before Submitting This PR

**Please submit only one fix or feature per pull request. Pull requests containing multiple fixes or features will likely be closed.**

**Please confirm you have done the following:**

- [x] I have searched [existing issues](https://github.com/cjpais/Handy/issues) and [pull requests](https://github.com/cjpais/Handy/pulls) (including closed ones) to ensure this isn't a duplicate
- [x] I have read [CONTRIBUTING.md](https://github.com/cjpais/Handy/blob/main/CONTRIBUTING.md)

**If this is a feature or change that was previously closed/rejected:**

- [x] I have explained in the description below why this should be reconsidered
- [x] I have gathered community feedback (link to discussion below)

## Human Written Description

TODO for the contributor: write two or three sentences in your own words about what happened while dictating and why this matters to you.

## Related Issues/Discussions

[Discussion #1818](https://github.com/cjpais/Handy/discussions/1818) requests selected-text editing. [Earlier PR #1001](https://github.com/cjpais/Handy/pull/1001) was closed during the feature freeze. The maintainer specifically cited the missing PR-template answers and community request.

## Community Feedback

I often dictate a prompt for a coding agent and then realize that one sentence asks for too much. I developed Rewrite so I can highlight that sentence and say “just diagnose it for now, don’t change the code,” while keeping the background I already wrote. When the editor only exposes the selection through Copy, I can paste the revised passage myself.

Discussion #1818 now records the use case, a contributor’s Windows prototype, and interest in macOS support. The narrower proposal here lets a Mac user highlight existing text, choose Rewrite during recording, and dictate an instruction such as “keep the background, but ask for diagnosis only.” This branch builds on the recording picker. It also includes a manual source-and-instruction preview in Settings.

Only the selected passage and spoken instruction go to the configured provider. Handy checks the selection again before replacing it. When a result exists but the app refuses replacement, users with Copy to Clipboard enabled can paste the rewrite themselves. Ordinary dictation keeps its existing delivery path.

With Copy to Clipboard enabled, explicitly choosing Rewrite can read the highlighted text using the original app’s Copy command. The fallback requires matching text from two fresh clipboard updates and leaves the rewrite available for the user to paste. This also supports copying terminal output without inserting it into a running shell.

## Testing

On macOS, 351 Rust tests and four browser tests passed. The browser preview test checks that the source and instruction stay separate and clears a stale result after the source changes. Clippy, formatting, the frontend build, lint, keyboard tests, translation coverage, model language coverage and catalog consistency passed. The combined fork also exercised the provider path with local Ollama. Cross-app behavior varies with the target app’s macOS Accessibility support.

The picker retains the selection available when recording starts and validates it before replacement. A native range regression uses two occurrences of Tuesday, refuses to edit when the selection moves to the other occurrence, then changes only the originally selected word. The combined fork passed 356 Rust tests, six browser tests, and a local Ollama rewrite check. The native regression also starts without a focused accessibility control, retains the original foreground application, refuses recovery after an app switch, and resolves the selection once the original editor exposes it. Physical dictation and selected-text replacement in the contributor’s editor remain manual acceptance checks.

Native checks cover stale and changing pasteboard contents, focus changes, and clipboard-only delivery. The editor and terminal keyboard workflows still require manual verification on this build.

## Screenshots/Videos (if applicable)

![Rewrite preview using a sample sentence](https://raw.githubusercontent.com/sbeeredd04/Handy/codex/recording-pill-presets/_bmad-output/initiative-dictation-workflows/rewrite-preview.png)

## AI Assistance

- [ ] No AI was used in this PR
- [x] AI was used

OpenAI Codex implemented the change, added regression coverage, ran the checks, and prepared the technical sections of this description.

Codex also helped edit the workflow summary in Community Feedback using the contributor’s account.
