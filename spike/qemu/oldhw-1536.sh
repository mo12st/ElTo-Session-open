#!/bin/bash
export ELTO_MEM=1536
exec bash "$(dirname "$0")/oldhw-boot.sh"
