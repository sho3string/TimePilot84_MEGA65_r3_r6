Time Pilot '84 for MEGA65
=========================

A port of the MiSTer [Arcade-TimePilot84](https://github.com/MiSTer-devel/Arcade-TimePilot84_MISTer)
core to the [MEGA65](https://mega65.org), built on the
[MiSTer2MEGA65](https://github.com/sy2002/MiSTer2MEGA65) framework (develop branch).

Status: **work in progress (V0.1)**. The core runs in simulation (boot self-test passes, rotated
video correct). It has not yet been tested on real MEGA65 hardware.

Getting the ROMs onto the SD card
---------------------------------

No ROMs are included. You need your own `tp84.zip` (MAME / MiSTer set "tp84", Time Pilot '84 Set 1).

    python3 tp84_rom_installer.py tp84.zip <SD card root>

This writes `/arcade/tp84/tp84.rom` (all 17 ROMs concatenated in MiSTer MRA order, found by CRC32,
so old `tp84_*.bin` names and current MAME names both work) and an empty settings file
`/arcade/tp84/tp84cfg`.

Controls
--------

| MEGA65              | Time Pilot '84          |
|---------------------|-------------------------|
| Joystick 1          | Move, fire = shot       |
| Joystick 2 fire     | Missile (player 1)      |
| Cursor keys         | Move                    |
| Space / Ctrl        | Shot                    |
| Return / Alt        | Missile                 |
| 5 / 6               | Coin A / coin B         |
| 1 / 2               | Start 1P / 2P           |
| 9                   | Service                 |
| Help                | Options menu            |

Options menu
------------

* Rotate screen (on by default): turns the vertical game upright for normal screens. Turn it off
  for a rotated CRT.
* HDMI and VGA modes, CRT emulation, zoom, audio improvements.
* Game settings: lives, bonus life, difficulty, cocktail cabinet, attract mode sound.
* Coinage: coin slots A and B.

Building
--------

Requires Vivado (the M2M develop branch is tested with recent Vivado versions).

    git submodule update --init --recursive
    cd M2M/QNICE/tools && ./make-toolchain.sh      # answer all questions with ENTER
    cd ../../../CORE/m2m-rom && ./make_rom.sh       # builds m2m-rom.rom (the Shell firmware)

Then open `CORE/CORE-R6.xpr` (or R3/R4/R5 for your board) in Vivado and generate the bitstream.
On Windows, build the Shell firmware in WSL or Git Bash first, and disable the pre-synthesis hook
(`synth_pre.tcl` calls `make_rom.sh`) if your Vivado cannot run bash.

What was changed in the MiSTer core (`CORE/TimePilot84_MiSTer/rtl`)
------------------------------------------------------------------

* `ram_rom/dpram_dc.vhd`: vendor neutral true dual-port RAM instead of Altera `altsyncram`.
* `clk_dl`: the ROM download ports run on their own clock (QNICE clock) instead of `clk_49m`.
* `cpu/MC6809/mc6809is.v`: NMI latch powers up inactive. With an all-zero power-up state the
  CPU took a spurious NMI right after reset and the game hung.
* Small HDL fixes for Vivado/Verilator: `entity work.` instantiation in T80/SN76489, a `wire`
  assigned in `always_comb` became `logic`, a register declaration moved out of an `always_ff`,
  a width mismatch in `T80.vhd`.
* Not ported (yet): hiscore saving, the "60 Hz adjust" underclock, screen centering.
