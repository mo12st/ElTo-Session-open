#!/bin/bash
# SPDX-FileCopyrightText: 2026 mo12st
# SPDX-License-Identifier: GPL-3.0-or-later
# Kernel-only early boot under old Intel CPU models: expect "VFS: Unable to mount root fs" (kernel got through early boot).
for cpu in Conroe Penryn; do
  echo "--- cpu $cpu"
  timeout 200 qemu-system-x86_64 -accel tcg -cpu $cpu -m 1024 -smp 2 -kernel /mnt/work/vmlinuz-elto -append "console=ttyS0 panic=-1 loglevel=7" -display none -serial stdio -no-reboot 2>&1 | grep -aE "Linux version|Kernel panic|illegal|unsupported|Brought up" | head -8
done
