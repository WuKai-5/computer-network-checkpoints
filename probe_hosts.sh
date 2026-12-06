#!/bin/bash
for h in 41.186.255.86 www.canterbury.ac.nz 162.105.253.58 8.8.8.8 129.67.151.1; do
  echo "===== $h"
  ping -c 8 -i 0.3 -n -W 2 "$h" 2>&1 | tail -3
done
