# Prompt tester upstream submission

Compare [the standalone branch against Handy main](https://github.com/cjpais/Handy/compare/main...sbeeredd04:Handy:codex/test-post-processing-prompt?expand=1). Suggested title: **Test saved post-processing prompts from Settings**.

## Before submitting

Review the changes and the upstream checklist. Submit through the GitHub website as requested by the maintainers.

## Human Written Description

TODO for the contributor: write two or three sentences about the problem you encountered and why a sample completion matters to you.

## Related Issues/Discussions

[Discussion 1699](https://github.com/cjpais/Handy/discussions/1699) describes the difference between listing models and completing a real prompt.

## Community Feedback

The maintainer welcomed the proposal in discussion 1699. Its author also mentioned an implementation. Credit that discussion when describing the motivation.

## Testing

The standalone settings test exercises blank input, a provider error, and a successful retry with mocked desktop IPC. Frontend build, lint and translation checks passed. The combined fork additionally exercised the shared backend inference path against a locally running Ollama model with a synthetic transcript.

## Screenshots/Videos

The tester is under Post Process settings. Use a synthetic transcript for a demonstration.

## AI Assistance

- [x] AI was used. Codex implemented the settings panel and Tauri command, wrote the regression test, prepared translations, and ran verification.
