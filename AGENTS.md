# Sersir Postcard

- Use the Sersir commit in `sersir_postcard.nimble` and the Nimony toolchain in its `CONTRIBUTING.md`. Keep the core pin in sync with `.github/workflows/ci.yml`.
- Follow `docs/guide.md`. The wire format is positional and differs from Rust Postcard. Test old and new schemas against the same frame. Cover signedness, field order, and active width when relevant.
- Add independent wire fixtures in `tests/twire.nim` and limit regressions in `tests/tlimits.nim`. Start from `DefaultPostcardLimits` to retain the total item cap. Keep borrowed input stable and separate from output.
- Update the guide and runnable examples for behavior changes. Write in English.

From the adapter root, with the pinned core in `../sersir` and `NIMONY` set to the compiler path, run:

```sh
export SERSIR="$(cd ../sersir && pwd)"
tests/check.sh --check-only
"$SERSIR/tools/ci.sh" test .
```

The full suite runs C and native in debug and release, negative cases, examples, formatting, and benchmark checks. Run `tests/pnak.sh` for packaging changes. Report any skipped checks.
