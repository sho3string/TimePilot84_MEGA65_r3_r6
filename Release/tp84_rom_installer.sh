#!/bin/bash
# Time Pilot '84 for MEGA65 - ROM installer (Linux / macOS / WSL)
#
# Run this script in the folder that contains the unzipped ROMs of the MAME / MiSTer
# "tp84" set (Time Pilot '84, Set 1). Both the current MAME names (388_f04.7j, ...)
# and the older tp84_*.bin names are accepted.
# It creates arcade/tp84/tp84.rom and the settings file arcade/tp84/tp84cfg.
# Copy the arcade folder to the root of your MEGA65 SD card.

WorkingDirectory=$(pwd)
OutDir="$WorkingDirectory/arcade/tp84"
length=66   # must match OPTM_SIZE in CORE/vhdl/config.vhd

clear
echo " .-----------------------------."
echo " |Building Time Pilot '84 ROMs|"
echo " '-----------------------------'"

# ROMs in MiSTer MRA order: "MAME name:alternative name:size in bytes"
roms=(
    "388_f04.7j:tp84_7j.bin:8192"
    "388_05.8j:tp84_8j.bin:8192"
    "388_f06.9j:tp84_9j.bin:8192"
    "388_07.10j:tp84_10j.bin:8192"
    "388_f08.10d:tp84_10d.bin:8192"
    "388j13.6a:tp84s_6a.bin:8192"
    "388_h02.2j:tp84_2j.bin:8192"
    "388_d01.1j:tp84_1j.bin:8192"
    "388_e09.12a:tp84_12a.bin:8192"
    "388_e10.13a:tp84_13a.bin:8192"
    "388_e11.14a:tp84_14a.bin:8192"
    "388_e12.15a:tp84_15a.bin:8192"
    "388d14.2c:tp84_2c.bin:256"
    "388d15.2d:tp84_2d.bin:256"
    "388d16.1e:tp84_1e.bin:256"
    "388d18.1f:tp84_1f.bin:256"
    "388j17.16c:tp84_16c.bin:256"
)

files=()
for entry in "${roms[@]}"; do
    IFS=':' read -r name alt size <<< "$entry"
    if [ -f "$WorkingDirectory/$name" ]; then
        file="$WorkingDirectory/$name"
    elif [ -f "$WorkingDirectory/$alt" ]; then
        file="$WorkingDirectory/$alt"
    else
        echo "ERROR: $name (or $alt) not found in $WorkingDirectory"
        exit 1
    fi
    actual=$(wc -c < "$file" | tr -d ' ')
    if [ "$actual" -ne "$size" ]; then
        echo "ERROR: $file has $actual bytes, expected $size"
        exit 1
    fi
    files+=("$file")
done

mkdir -p "$OutDir"

echo "Concatenating Time Pilot '84 ROMs"
cat "${files[@]}" > "$OutDir/tp84.rom"

echo "Generating blank config file"
dd if=/dev/zero bs=1 count=$length 2>/dev/null | tr '\000' '\377' > "$OutDir/tp84cfg"

echo "All done! Copy the arcade folder to the root of your MEGA65 SD card."
