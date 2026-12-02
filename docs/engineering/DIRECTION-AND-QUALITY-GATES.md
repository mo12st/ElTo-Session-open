# ElTo Engineering Direction and Quality Gates

**Status:** Proposed engineering guidance  
**Applies to:** ElTo-Session-open and changes intended for the installed ElTo session  
**Authority:** This document does not approve a feature, change the product direction, or authorize merging unrelated work.

## 1. Product boundary

ElTo is an independent desktop session built with Quickshell and KWin on an Arch-based system. The shell owns the ElTo interaction model; KWin owns window management; standard Linux desktop interfaces should be preferred over private one-off integration wherever they meet the need.

Keep these boundaries explicit:

- **Session/runtime:** startup, shutdown, process supervision, environment and session registration.
- **Shell:** panel, dock, drawers, launcher, notifications and user-facing interaction.
- **System integration:** power, audio, network, Bluetooth, storage, portals, MIME associations and settings backends.
- **Distribution:** packages, defaults, ISO, installer and post-install configuration.
- **Worlds/personalization:** reversible presentation profiles, not a second package manager or a hidden system mutator.

A component being present in the repository does not mean it is packaged, enabled, functional or verified. Every status claim must identify the exact path and evidence.

## 2. Non-negotiable engineering principles

1. **Correctness before novelty.** A smaller working feature is better than a broad mock interface.
2. **One source of truth.** Use XDG, D-Bus, KConfig, portals, MIME and other established interfaces where appropriate. Do not maintain parallel registries that can disagree with the system.
3. **Fail visibly and safely.** Never turn a failed operation into a success-shaped empty result. Return structured errors, log useful diagnostics, and keep the rest of the shell usable.
4. **No false affordances.** Disabled, unavailable and unsupported actions must be labelled honestly. Do not ship buttons that only look interactive.
5. **Reversible changes.** Theme and world application must record what they change, preserve prior values, and provide a tested rollback path.
6. **Least privilege.** User-session components must not gain root privileges for convenience. Privileged actions require narrow, auditable helpers and explicit authorization.
7. **Small reviewable changes.** One user problem per PR. Avoid unrelated file moves, formatting churn, vendored code and giant branch bundles.
8. **Accessibility and localization are product behavior.** Keyboard navigation, focus, readable contrast, scaling, RTL and translated strings must be considered in the feature itself.
9. **Respect upstream.** Prefer supported APIs; record dependency versions and licenses; do not copy proprietary implementation or undocumented private interfaces.
10. **Evidence over confidence.** State what was actually tested and what remains unknown.

## 3. Architecture rules

### 3.1 Shell and system services

- Quickshell should present state and send requests; it should not become the authoritative owner of system state.
- Prefer D-Bus or supported command-line interfaces for system operations. Avoid parsing human-readable command output when a structured interface exists.
- Use asynchronous process execution for operations that can block. Handle start failure, non-zero exit, timeout, malformed output and cancellation.
- Do not block the QML/UI thread with filesystem scans, package operations, network requests or long-running commands.
- Keep command arguments as arrays; never build shell command strings from file names or user input.
- Use stable object identities and explicit lifecycle cleanup for processes, timers and signal connections.

### 3.2 Settings and persistence

- Settings pages must edit real settings through the owning system service or supported configuration interface.
- Clearly distinguish a setting that is applied immediately, one that needs a service/session restart, and one that is only staged.
- Read back the resulting value after writes when possible. Report write failures instead of showing optimistic success.
- Do not create a second default-app, power, network or audio registry if the platform already provides one.

### 3.3 Files and applications

- Treat paths and desktop-entry identifiers as untrusted input.
- Do not invoke a shell to open files. Use desktop-entry-aware launch mechanisms and validate the selected desktop entry.
- Respect XDG precedence and the user's existing MIME defaults. Do not silently overwrite a default when the user asked for a one-time open.
- File operations must handle collisions, permission errors, symlinks, missing mounts and interrupted operations.
- Destructive operations require confirmation and should prefer Trash over permanent deletion.

### 3.4 Worlds and appearance

- A world is a declared, versioned bundle of supported settings and assets, not an arbitrary script with unrestricted access.
- Validate manifests against a schema before applying them.
- Reject path traversal, unsafe archive members, duplicate/conflicting targets and unsupported keys.
- Maintain an apply journal containing original values and changed targets. Rollback must be idempotent.
- Never silently overwrite user data or system files. Explain unsupported elements and partial application.

### 3.5 Packaging and installation

- Keep build-time, live-session and installed-system behavior distinct and test each separately.
- A package being listed is not proof it is built, installed, enabled or working.
- Installer changes must be tested on disposable virtual disks. Never use a personal workstation disk as a test target.
- Verify both successful installation and cleanup of live-only users, services, privileges and configuration.
- Document firmware mode, disk layout, filesystem, encryption and swap assumptions. Do not infer UEFI support from BIOS tests.

## 4. Required behavior contract for user-facing features

Every visible control must have:

- A clear action and an accurate enabled/disabled state.
- A defined loading, success and failure state.
- Keyboard access and visible focus.
- A sensible empty state.
- A timeout or cancellation strategy for asynchronous work.
- A diagnostic path that does not expose passwords, tokens or private user data.

If a backend is absent, show an explicit unavailable state and a useful reason. Do not substitute demo data in a production screen unless it is unmistakably labelled as demo content.

## 5. Quality gates before a PR is reviewable

A PR description must include all of the following:

1. **Problem:** the user-visible problem being fixed.
2. **Scope:** exact components and files changed; explicit non-goals.
3. **Architecture:** data source, API/interface, process boundary and persistence behavior.
4. **Dependencies:** new runtime/build dependencies, versions and licenses.
5. **Safety:** privilege, filesystem, network, privacy and destructive-operation implications.
6. **Tests:** exact commands run and their actual output/result.
7. **Evidence level:** L0, L1, L2 or L3, per behavior—not one label for the whole system.
8. **Limitations:** known gaps, unsupported paths and follow-up work.
9. **Rollback:** how to revert the change or restore previous settings where applicable.

### Verification levels

| Level | Meaning | What it does not prove |
| --- | --- | --- |
| L0 | Concept, mockup or design proposal | Runtime behavior |
| L1 | Static checks, unit tests or local sandbox test | Full desktop integration |
| L2 | Reproducible VM test with configuration and evidence | Physical hardware compatibility |
| L3 | Physical hardware test with model and configuration recorded | Compatibility with all hardware |

A green CI job is evidence only for the assertions that job actually performs. Tests must fail closed: missing tools, skipped assertions or unavailable services must not be reported as successful feature verification.

## 6. PR and branch discipline

- Branch from the current target branch unless a stacked PR is intentional and clearly documented.
- If stacked, state the parent PR and the exact dependency; do not describe the diff against the target as a small isolated feature when it includes the stack.
- Keep PRs narrow enough that a reviewer can understand the full diff.
- Do not cherry-pick a feature bundle and then present the entire bundle as a one-feature change.
- Do not merge drafts, unverified runtime changes or PRs with unresolved security questions.
- Before review, compare the PR against its actual base and inspect changed-file count, generated files, workflow changes and dependency changes.
- Never force-push a shared branch or rewrite another contributor's work without explicit coordination.

## 7. Test strategy

Use layered tests:

- **Unit:** pure parsing, validation, path handling, state transitions and error mapping.
- **Contract:** helper JSON schemas, D-Bus/API expectations, desktop-entry parsing and manifest compatibility.
- **Integration:** real user-session services and configuration in a controlled environment.
- **VM:** clean boot, feature interaction, logout/login, installed-system behavior and upgrade/recovery paths.
- **Hardware:** graphics, audio, network, suspend/resume, multi-monitor, input and firmware-specific behavior.

For helper programs, test both success and failure paths: missing executable, non-zero exit, timeout, invalid JSON, empty output, permission denial and missing files. Tests must not require the developer's home directory or modify real system settings.

## 8. Immediate priorities

Do not add more surface area until these foundations are dependable:

1. **Boot and session lifecycle:** reliable start, restart, logout, shutdown and useful failure logs.
2. **Core shell controls:** launcher, taskbar/window list, power menu, quick settings and notifications; each must be connected to a real backend.
3. **Settings integrity:** every displayed setting either works or is clearly unavailable.
4. **Store and package lifecycle:** browse, install, update, remove, progress, errors and recovery; never report success before package-manager confirmation.
5. **File manager reliability:** navigation, open-with, MIME defaults, archives, removable media and safe file operations.
6. **Worlds safety:** schema validation, apply journal, rollback and compatibility rules.
7. **Installer and update path:** BIOS/UEFI scope stated accurately, clean install, post-install boot and update/recovery tests.

## 9. Definition of done

A feature is done only when its implementation, packaging, default configuration, error handling, accessibility, documentation and relevant tests agree. If any of these are missing, label the feature partial or experimental and keep it out of stable-release claims.

**Default decision rule:** when a design choice makes the interface look more complete but makes system behavior less truthful, choose truthful behavior.
