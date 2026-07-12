# Contributing to zcode remote

Thanks for your interest in contributing! This document explains how to get
set up and what we expect from contributions.

Languages: this guide is in English. Feel free to open issues in English,
Russian (Русский), or Chinese (中文).

## Ground rules

- **Unofficial project.** This app is not affiliated with z.ai. It talks to
  zcode's relay using a protocol reconstructed from the public web client.
  Contributions must not include leaked, proprietary, or non-public material.
- **Own-session use only.** Features should support monitoring sessions the
  user owns. Do not add anything that facilitates unauthorized access to
  devices or sessions you don't control.
- **Be respectful.** Assume good intent, keep discussions constructive.

## Getting started

1. Install the Flutter SDK (stable channel, 3.44+).
2. Fork the repo and clone your fork.
3. Install dependencies and verify the project builds:

   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```

## Development workflow

1. Create a branch from `main`:

   ```bash
   git checkout -b feat/short-description
   ```

2. Make your changes. Keep them focused — one logical change per PR.
3. Run the checks locally before pushing:

   ```bash
   flutter analyze   # must report no issues
   flutter test      # all tests must pass
   ```

4. Push and open a Pull Request against `main` with a clear description of
   what changed and why.

## Coding style

- Follow the existing Dart / Flutter conventions in the codebase (see
  `analysis_options.yaml`). `flutter analyze` must be clean.
- Prefer small, private widget classes over `Widget _buildX()` methods.
- Use `const` constructors where possible.
- Manage loading/error state inside Cubit/Bloc states, not in widgets.
- Match the surrounding code's naming, comment density, and idioms.
- Keep comments meaningful: explain *why*, not *what*.

## Commit messages

Use clear, present-tense messages. A conventional prefix is appreciated:

```
feat: add native task detail screen
fix: correct rpc-frame body encoding
docs: translate README to Chinese
test: cover IPC varint edge cases
```

## Tests

- Add or update tests for new features and bug fixes.
- Pure logic (parsers, codecs, the relay protocol) should have unit tests.
- Protocol-level changes: where feasible, verify against a live session and
  note what was verified in the PR description. Never commit real session
  tokens, `hash`/`sid`/`mid` values, or captured personal data.

## Working on the protocol

The relay protocol lives in `lib/relay/`. If you extend it:

- Document the source of any reconstructed detail (which bundle/behavior).
- Add fixtures/tests that pin the wire format (see `test/ipc_codec_test.dart`
  and `test/relay_proof_test.dart`).
- Update [TODO.md](TODO.md) to reflect protocol status.
- Redact secrets from logs and never hardcode credentials.

## Reporting bugs

Open an issue with:

- What you did and what you expected.
- Actual behavior, with logs if possible (**redact** any `hash`/`sid`/`mid`
  and other secrets).
- Platform (Android / iOS), Flutter version (`flutter --version`), and app
  version.

## Feature requests

Check [TODO.md](TODO.md) first — it may already be planned. Otherwise open an
issue describing the use case.

## License

By contributing, you agree that your contributions will be licensed under the
[MIT License](LICENSE).
