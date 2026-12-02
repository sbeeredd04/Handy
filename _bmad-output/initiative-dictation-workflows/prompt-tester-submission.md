# Test saved post-processing prompts from Settings

[Open the prefilled PR on GitHub](https://github.com/cjpais/Handy/compare/main...sbeeredd04:Handy:codex/test-post-processing-prompt?expand=1&title=Test+saved+post-processing+prompts+from+Settings&body=%23%23+Before+Submitting+This+PR%0A%0A%2A%2APlease+submit+only+one+fix+or+feature+per+pull+request.+Pull+requests+containing+multiple+fixes+or+features+will+likely+be+closed.%2A%2A%0A%0A%2A%2APlease+confirm+you+have+done+the+following%3A%2A%2A%0A%0A-+%5Bx%5D+I+have+searched+%5Bexisting+issues%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fissues%29+and+%5Bpull+requests%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fpulls%29+%28including+closed+ones%29+to+ensure+this+isn%27t+a+duplicate%0A-+%5Bx%5D+I+have+read+%5BCONTRIBUTING.md%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fblob%2Fmain%2FCONTRIBUTING.md%29%0A%0A%2A%2AIf+this+is+a+feature+or+change+that+was+previously+closed%2Frejected%3A%2A%2A%0A%0A-+%5B+%5D+I+have+explained+in+the+description+below+why+this+should+be+reconsidered%0A-+%5B+%5D+I+have+gathered+community+feedback+%28link+to+discussion+below%29%0A%0ANot+applicable+to+this+submission.%0A%0A%23%23+Human+Written+Description%0A%0ATODO+for+the+contributor%3A+write+two+or+three+sentences+about+the+problem+you+encountered+and+why+a+sample+completion+matters+to+you.%0A%0A%23%23+Related+Issues%2FDiscussions%0A%0A%5BDiscussion+1699%5D%28https%3A%2F%2Fgithub.com%2Fcjpais%2FHandy%2Fdiscussions%2F1699%29+describes+the+difference+between+listing+models+and+completing+a+real+prompt.%0A%0A%23%23+Community+Feedback%0A%0AI+use+Handy+to+turn+spoken+ideas+into+prompts+for+coding+agents+and+other+AI+tools.+When+I+say+%E2%80%9Cjust+diagnose+it+for+now%2C+don%E2%80%99t+change+the+code%2C%E2%80%9D+those+words+need+to+survive+cleanup.+I+developed+this+tester+so+I+can+try+that+exact+sentence+in+Settings+and+see+what+my+chosen+model+will+actually+send+back.%0A%0AThe+maintainer+welcomed+the+proposal+in+discussion+1699.+Its+author+also+mentioned+an+implementation.+This+PR+builds+on+that+discussion.%0A%0A%23%23+Testing%0A%0AThe+standalone+settings+test+exercises+blank+input%2C+a+provider+error%2C+and+a+successful+retry+with+mocked+desktop+IPC.+Frontend+build%2C+lint+and+translation+checks+passed.+The+combined+fork+additionally+exercised+the+shared+backend+inference+path+against+a+locally+running+Ollama+model+with+a+synthetic+transcript.%0A%0A%23%23+Screenshots%2FVideos+%28if+applicable%29%0A%0AThe+tester+is+under+Post+Process+settings.+Use+a+synthetic+transcript+for+a+demonstration.%0A%0A%23%23+AI+Assistance%0A%0A-+%5B+%5D+No+AI+was+used+in+this+PR%0A-+%5Bx%5D+AI+was+used%0A%0A%2A%2AIf+AI+was+used%3A%2A%2A%0A%0A-+Tools+used%3A+OpenAI+Codex%0A-+How+extensively%3A+Codex+implemented+the+settings+panel+and+Tauri+command%2C+wrote+the+regression+test%2C+prepared+translations%2C+and+ran+verification.%0A%0ACodex+also+helped+edit+the+workflow+summary+in+Community+Feedback+using+the+contributor%E2%80%99s+account.%0A)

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

TODO for the contributor: write two or three sentences about the problem you encountered and why a sample completion matters to you.

## Related Issues/Discussions

[Discussion 1699](https://github.com/cjpais/Handy/discussions/1699) describes the difference between listing models and completing a real prompt.

## Community Feedback

I use Handy to turn spoken ideas into prompts for coding agents and other AI tools. When I say “just diagnose it for now, don’t change the code,” those words need to survive cleanup. I developed this tester so I can try that exact sentence in Settings and see what my chosen model will actually send back.

The maintainer welcomed the proposal in discussion 1699. Its author also mentioned an implementation. This PR builds on that discussion.

## Testing

The standalone settings test exercises blank input, a provider error, and a successful retry with mocked desktop IPC. Frontend build, lint and translation checks passed. The combined fork additionally exercised the shared backend inference path against a locally running Ollama model with a synthetic transcript.

## Screenshots/Videos (if applicable)

The tester is under Post Process settings. Use a synthetic transcript for a demonstration.

## AI Assistance

- [ ] No AI was used in this PR
- [x] AI was used

**If AI was used:**

- Tools used: OpenAI Codex
- How extensively: Codex implemented the settings panel and Tauri command, wrote the regression test, prepared translations, and ran verification.

Codex also helped edit the workflow summary in Community Feedback using the contributor’s account.
