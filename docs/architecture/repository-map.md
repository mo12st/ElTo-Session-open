# Repository map

Active code stays at its existing root paths so install scripts, relative imports and test rigs keep working.

- `session/`: session startup and installation.
- `elto-core/`: system identity, defaults and behavior.
- `elto-control/`: settings UI.
- `elto-worlds/`: theme bundles, manager and data application.
- `elto-discovery/`: app discovery and store integration.
- `elto-files/`: Trail file manager work.
- `taskbar/`, `panel-widgets/`, `plugin/`: shell UI and helpers.
- `lock/`, `aurorae/`, `plymouth/`: lock/login, window decoration and boot visuals.
- `iso-clean/`: live ISO profile, build and boot tests.
- `packaging/`, `elto-packages/`: packaging inputs.
- `spike/`: experimental and disposable verification rigs, not installed product code.
- `.github/workflows/`: automation. Changing documentation does not authorize workflow changes.

## Consolidation boundary

No older repository content or history is imported by this documentation change. Any later import needs a source inventory, license and secret review, and an approved destination audience. Keep source repositories intact. Do not move active paths until their build and runtime references have been checked.
