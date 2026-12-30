# Sersir Postcard

This Nimony adapter encodes Sersir models as compact binary records.
Field order is part of the schema. Start in `src/sersir_postcard.nim` for
the API. Under `src/sersir_postcard/`, `reader.nim` decodes stable input,
`writer.nim` emits records and `boundary.nim` guards nesting and options.

- Use the core SHA in `sersir_postcard.nimble` and its pinned Nimony toolchain. Follow [CONTRIBUTING.md](CONTRIBUTING.md) for setup.
- Follow `docs/guide.md`. The wire format is positional and differs from Rust Postcard. Test old and new schemas against the same frame. Cover signedness, field order, and active width when relevant.
- Add independent wire fixtures in `tests/twire.nim` and limit regressions in `tests/tlimits.nim`. Start from `DefaultPostcardLimits` to retain the total item cap. Keep borrowed input stable and separate from output.
- Update the guide and runnable examples for behavior changes. Write in English.

## Verify

Run from the adapter root with the pinned core in `../sersir` and `NIMONY` set to the compiler path.

```sh
export SERSIR="$(cd ../sersir && pwd)"
tests/check.sh --check-only  # Quick check
"$SERSIR/tools/ci.sh" test .  # Full suite
```

The full suite runs C and native in debug and release, negative cases, examples, formatting, and benchmark checks. For packaging changes, commit locally before running `tests/pnak.sh`. Report any skipped checks.

## Release

1. Bump `version` in `sersir_postcard.nimble`. Update `README.md` and `CHANGELOG.md`. Pin the same frozen Sersir SHA in the manifest, `.github/workflows/ci.yml` and any pinned documentation links.
2. Run `tests/pnak.sh` on the committed adapter with the pinned core checked out locally and available on GitHub. Follow **Release verification** in the core repository’s `CONTRIBUTING.md`. Confirm that `SERSIR_POSTCARD_SHA` in the verified candidate manifest matches this adapter commit.
3. Create a new `v<version>` tag on the verified commit, push it and publish a GitHub Release from that tag. Publish all four Sersir packages together with their changelogs. Mark release candidates as prereleases.
