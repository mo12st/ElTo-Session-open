# Third-party notice: zenith-shell

The optional ElTo i3 session can use zenith-shell, https://github.com/amansxcalibur/zenith-shell,
licensed AGPL-3.0. ElTo does not copy, modify or bundle any of its code. install-zenith.sh clones the
upstream repository at a pinned commit into /opt/zenith-shell and installs its Python requirements in a
venv. Its licence and source stay intact in that directory. ElTo's own files in this folder
(session script, i3 config, picom config, desktop entry) are GPL-3.0-or-later,
Copyright (c) 2026 Mostafa Helal (mo12st).

Zenith is a heavy GLSL/GTK shell and may not run well on old hardware (for example G45 graphics).
