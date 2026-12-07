# The board

What is known about the BM168-MB-V04 unit this was done on. Check each point
against your own board before relying on it.

## Parts

| Part | What |
| --- | --- |
| SoC | Arkmicro ARK1668, on a plug-in compute module (`CM_BM168_V04`); 180 MB of RAM used by Linux |
| Flash | 128 MiB SLC NAND, 2,048-byte pages, 64-byte spare, 128 KiB blocks |
| MCU | GigaDevice GD32F305RBT6: power, CAN to the car, the picture switch, backlight, keys; talks to the SoC on its `ttyS2` at 115200 |
| Display processor | TW8836: switches between the car's picture and the SoC's, draws the "no signal" text |
| Wi-Fi / Bluetooth | RTL8821CS (SDIO) for the access point; Bluetooth is driven by the vendor's `gocsdk` |
| Audio | SoC DAC/ADC with a ROHM BD37033 sound processor |
| Panel | 1280 × 480, capacitive touch (Goodix) |

## Flash layout

| mtd | Name | Start | Size |
| --- | --- | --- | --- |
| 0 | S-Loader | `0x0` | first-stage loader, its own ECC format |
| 1 | U-boot | | |
| 2, 3 | U-boot-Env and its copy | `0xa0000` | |
| 4 | arkdata | `0x140000` | |
| 5 | kernel | `0x160000` | `0x400000` |
| 6 | rootfs | `0x560000` | `0x6d00000` (UBI) |
| 7 | userdata | `0x7260000` | `0x600000` (UBI, UBIFS; about 3 MB usable) |
| 8 | bootlogo | `0x7860000` | `0x80000`: a 1280 × 480 baseline JPEG that U-Boot shows |
| 9… | bootanimation and others | | |

The ECC of the normal partitions is described in
[`tools/nand_ecc.py`](../tools/nand_ecc.py) (BCH over GF(2^14), t = 7, two
1,024-byte steps per page). This firmware writes flash only through its own
bounded writer in the kernel, in the stock format, and only inside a window
fixed at build time (`recovery/bm168_nand_format.h`).

## Console

A four-hole header on the main board, above the compute module, has two
holes marked `RX` and `TX`. 3.3 V logic, 115200 8N1, no flow control; take
ground from a marked `GND`. Connect the adapter's ground, its RX to the
board's TX and its TX to the board's RX; do not connect the adapter's power
pin. Stock prints its boot and gives a root shell there; U-Boot (2012.10)
stops at its prompt if it receives a key during the first second or two
after its banner.

`tools/bench/console.py` is the helper used here (it refuses U-Boot commands
outside a short read-only list and checks a loaded image's size and CRC
before starting it). Set `AUTOTOP_UART` to your adapter's device.

## USB sockets

| Socket | Use |
| --- | --- |
| `CARPLAY` | USB0. **The only socket U-Boot reads.** Stock U-Boot also looks there at every start for vendor update files (`uboot-env.bin`, `update`): never leave files of those names on a stick. Under this firmware's kernel the socket is the phone's (device role); Linux does not see a stick there. |
| `U DISK` | USB1. Linux reads sticks there. U-Boot does not. |

Sticks: FAT32 with an MBR partition table, 8.3 file names in capitals. Not
every stick works in U-Boot; a small plain one did, and reads high up on one
4 GB stick hung U-Boot until power was cycled.

## Power

12 V on the display's harness. On a bench, 0.7 to 0.8 A while running. The
MCU stays powered while the car is off and switches the SoC.

## The picture switch

After a cold start the MCU shows the car's picture. The SoC asks for its own
with the MCU frame `AA 55 00 04 4C 00 00 B0`; the launcher sends it when it
has something to show. With no car connected the panel shows the MCU's own
"BMW / Check Signal" text until then.

## The sound

The MCU has the analog volume and the tone (a TDA7719). The launcher drives
them with these frames, each `AA 55 00 <length> <command> <data> <checksum>`;
the MCU proxy passes only the ones listed in `recovery/plan-a/plana-up.sh`.

| Command | What |
| --- | --- |
| `07 00 <0-40>` | the level of what plays: one decibel a step up to 31, full above it; 0 is very quiet, not silence. The MCU answers `86 00 <level>` |
| `06 <channel>` | ask a level; the answer is `86 <channel> <level>` |
| `1B 00 <v>` | 0: the MCU drops the level to 0 by itself while the car reverses (as it starts); anything else: it leaves the level alone |
| `0B 00 <band> <0-24>` | bass (0), middle (1), treble (2); 12 is flat. **Each one makes the MCU write its settings to its flash** |
| `0B 01 06` | ask the tone; the answers are `9C 06 <preset>`, `9C 00`, `9C 01`, `9C 02 <value>` |

The MCU reports `8B 01` when the car shows its camera or parking view and
`8B 00` when it no longer does. While that view lasts it does not give the
unit's picture, whoever asks. Its view has been seen to outlast the car's
(a quick start, the selector through reverse on the way to drive): a short
press of MENU or BACK ends it, and "Car's screen for parking: Reverse only"
in Display prevents it (the MCU's stored setting 156 off, `4C 21 00 9C 00 00`;
the proxy passes that setting and no other). To find out why, the launcher asks the MCU
for its gear at each of these reports (`40 43 44`; the answer is
`D0 43 54 <g>`, `'1'` neutral, `'2'` reverse, `'3'` drive, `'4'` park) and
logs it with what the parking sensors' distances say (`D0 4C 41` and eight
bytes, sent while the view lasts). The steering wheel's up and down arrive as
keys `15` and `16` (`D0 4B 81 00 15`) while the car is on the unit's sound.

The MCU has two more volume channels (telephone, navigation) that it turns
to for its own Bluetooth calls and for a navigation that is not CarPlay's.
With CarPlay as the source it never does, so the launcher moves the one
level itself: for a call, for a spoken direction, for reversing.

The MCU keeps the unit's sound shut off from its own power-on until the SoC
asks to be heard: `04 02`. It acts on that only while the picture is the
unit's and the car shows no camera or parking view, and does not remember
a request it passed over. When the picture goes to the car it also stops
passing the wheel's two keys until it is asked again. So the launcher
sends `04 02` a second after the unit's picture has come, whoever brought
it, and again when a parking view is over (app version 14; before that
the launcher's own sounds were silent until the first CarPlay session of a
drive). An MCU setting decides what else `04 02` does: on some cars the
MCU then walks the head unit's menu to its AUX entry with made-up presses
of the controller; on the car this was made on, nothing of the kind.

When the ignition goes off the MCU says so (`D0 43 51 30`, then `8A 00`)
and cuts the SoC's supply about five seconds later: time enough to write
down a small thing, which the launcher does for "Resume music" (app
version 18) and for the log of the drive that is ending (19). A car that falls asleep with the ignition never on gives no
such notice.

While the car's ignition is off the MCU drops a request for a picture
(`4C 00 n`) and forgets it, and `04 02` likewise; the unit is up from the
moment the car wakes, so a phone can be in CarPlay before that. The MCU
says `8A 01` when the ignition comes on and then reports the picture it
shows every 3 s (`DE 00 n`): the launcher makes a request again that was
never answered with its picture (app version 15).

The frames are from reading the MCU's firmware and the stock launcher.
Seen on the road since: the reversing report, the wheel's keys, `04 02`.
Not yet: CarPlay's status for a spoken direction.

## MCU

SWD on a four-hole header marked `GND`, `CLK`, `DIO`, `3V3` (the boards have
more than one such header: read the part's ID before anything else, and do
not erase or unlock anything). The flash is
128 KiB: a boot loader in the first 8 KiB, the application after it, two
settings pages at the end. `mcu/` holds two optional patches (the car's
driver profile reported to the SoC; the "Check Signal" text the right way
round) and the tool that writes them: it has the MCU write a page from its
own RAM, so no debugger transfer happens while a page is incomplete.
They apply only to an MCU dump with the same hash as the one they were made
on; the tool checks.
