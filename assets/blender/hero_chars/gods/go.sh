#!/bin/bash
# go.sh <組の数> <id...>: 形と焼き（Blender）を並べて回す。STOP ファイルを置くと体ごとに止まる
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; R=C:/tmp/hero-chars/gods; n=$1; shift; ids=("$@")
for ((k=0;k<n;k++)); do sub=(); for ((i=k;i<${#ids[@]};i+=n)); do sub+=("${ids[i]}"); done
 [ ${#sub[@]} -gt 0 ] && "$B" -b --factory-startup --python hero_god_geo.py -- $R/kit $R/f "${sub[@]}" > log$k.txt 2>&1 &
done; wait; grep -hE "^HERO|Error|STOPPED" log*.txt
