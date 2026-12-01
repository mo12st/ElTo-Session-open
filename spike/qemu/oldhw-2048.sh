#!/bin/bash
export ELTO_MEM=2048
exec bash "$(dirname "$0")/oldhw-boot.sh"
