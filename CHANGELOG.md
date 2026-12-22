# Changelog

All notable changes to this project will be documented in this file.

The format is based on Keep a Changelog and this project uses Semantic Versioning.

## [Unreleased]

### Added

- `-Server` accepts a bare host such as `ntfy.sh` or `localhost:8080` and treats it as HTTPS.
- Sending a token over plain HTTP now triggers a warning.
- Tests for authentication headers, pipeline input, server and topic handling, and HTTP error details.

### Fixed

- `-Topic` is validated against ntfy's topic rules (1 to 64 letters, digits, `-` or `_`), so invalid topics fail before a request is sent.
- `-Server` rejects schemes other than http(s) and URLs that contain credentials, a query string or a fragment, with a clear error.
- The CI workflow had invalid YAML and never ran; it now validates, lints and tests on every push.
- Resolved all PSScriptAnalyzer findings.

## [0.1.0] - 2026-03-29

- Added a public-ready module manifest with project metadata.
- Hardened `Send-NtfyNotification` input validation and URI handling.
- Added support for common `ntfy` headers such as title, tags, priority, click URL, delay, filename, and Markdown mode.
- Returned structured response objects for easier automation.
