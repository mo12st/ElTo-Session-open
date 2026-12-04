# Release process

**Gate:** no publishing of any channel (including enabling `pkg-testing-publish`) before every item in the "Publishing gates" list in VERIFICATION.md is checked.

**Testing** is automatic: push to `main` -> `pkg-ci` passes -> `pkg-testing-publish` (if enabled) signs with the testing key and pushes `testing/` to `mo12st/elto-repo`.

**Stable** is manual and explicit. A release is two commits because a commit cannot contain its own hash:
1. Make sure `main` contains the tested content. Tag it: `git tag -s v2026.12.0 <commit>` and push the tag. This commit `T` is the release content. It must already contain `packaging/arch/common.sh`.
2. In a follow-up commit `R` on `main`, set `_stable_ver='2026.12.0'` and `_stable_commit='<hash of T>'` in `packaging/arch/PKGBUILD`, add the changelog entry to `CHANGELOG.md`, and bump `_basever` if a new base starts.
3. Run `pkg-stable-build` (Actions, workflow_dispatch, input = the version). The `stable-release` environment requires your approval. It checks that the tag, `_stable_commit` and `_stable_ver` agree and that `T` is an ancestor of `R` on `main`, builds from `T`, runs the container tests, and uploads **unsigned** packages.
4. Download the artifact, run `packaging/scripts/sign-and-publish-stable.sh <artifact> <elto-repo checkout> <KEYID>` on your machine, review the commit, `git push`.
5. Test on a clean Arch VM from the published stable repo (install, `-Syu`, remove) before announcing.

Immutable source: `_stable_commit` is a git commit hash; the content cannot change without changing it. Rollback of a bad stable: publish a newer fixed release (pacman has no "unrelease"); users can downgrade with `pacman -U`.
