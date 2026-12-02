# Signing and trust

| Key | Used for | Where the private key lives |
|---|---|---|
| Stable key | stable packages and the stable repository database | the maintainer's own machine (ideally a hardware token). **Never in GitHub, never in an ISO.** |
| Testing key | testing packages and database | a GitHub Actions secret in the `testing-signing` environment. Low trust by design. |

Rules (enforced by the workflows, not by convention):
- `pkg-ci` (every PR/push) has no secrets and signs nothing.
- `pkg-stable-build` has no secrets and signs nothing. It outputs unsigned packages plus `SHA256SUMS`. The maintainer runs `packaging/scripts/sign-and-publish-stable.sh` locally; it verifies the checksums, asks for the key fingerprint tail, signs, builds a signed db and commits. Pushing is a separate manual command.
- `pkg-testing-publish` imports the testing key from stdin into a throwaway keyring, signs, deletes the key from the keyring, and never echoes it. It does not run for pull requests or forks, and is off until `ELTO_TESTING_PUBLISH=true` is set.
- Users keep `SigLevel = Required DatabaseRequired`. Package signatures and database signatures are both checked. HTTPS comes from GitHub Pages.

Key setup (maintainer, once): generate the stable key on your machine (`gpg --full-generate-key`, ed25519), back up the revocation certificate offline, publish the public key and fingerprint in the elto-repo README and the project page (two independent places). Generate a separate testing key the same way and store only its private key as `ELTO_TESTING_GPG_KEY` (no passphrase, since CI cannot type one; that is why it is low trust). Rotation: publish a new key, announce, users `pacman-key --lsign-key` it; revoke the old one.

This work created no real keys. Nothing in the repository contains a private key; `ci.yml` already runs a secrets scan.
