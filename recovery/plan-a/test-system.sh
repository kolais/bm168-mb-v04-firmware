#!/bin/sh
# The system's two start-up scripts, tried with the unit's own shell (the
# stock ARM busybox under qemu-arm, in the build container):
#   dev-access   with stand-ins for the server and its key tool
#   state-mount  with a stand-in busybox whose flash and mount commands
#                fail on demand
# Nothing is mounted and no flash is touched.
#
#   test-system.sh STOCK_ROOT SCRIPTS_DIR
R=$1; P=$2
SH="qemu-arm -L $R $R/bin/busybox sh"
T=$(mktemp -d)
fails=0; n=0
want() { n=$((n + 1)); if grep -q -- "$1" $T/out; then :; else fails=$((fails + 1)); echo "FAIL $2: wanted '$1', got:"; sed 's/^/    /' $T/out; fi; }
wantrc() { n=$((n + 1)); [ $rc = $1 ] || { fails=$((fails + 1)); echo "FAIL $2: exit $rc, wanted $1"; }; }
ok() { n=$((n + 1)); if eval "$1"; then :; else fails=$((fails + 1)); echo "FAIL $2"; fi; }

# ---- dev-access ----
export DEV_ACCESS_TEST=1 B="qemu-arm -L $R $R/bin/busybox" SYS=$T/sys STATE=$T/state T
mkdir -p $SYS $STATE
cat > $SYS/dropbear <<'STUB'
#!/bin/sh
# stand-in: "runs" as a sleeping process whose pid goes into the -P file
while [ $# -gt 0 ]; do case $1 in -P) pid=$2; shift ;; -r) key=$2; shift ;; -c) forced=$2; shift ;; -p) shift ;; *) exit 1 ;; esac; shift; done
[ -f "$T/server-fails" ] && exit 1
[ -s "$key" ] && [ "$forced" = "$SYS/dev-shell" ] || exit 1
sleep 300 & echo $! > "$pid"
echo "$key" > "$T/served-with"
STUB
cat > $SYS/dropbearkey <<'STUB'
#!/bin/sh
while [ $# -gt 0 ]; do case $1 in -f) f=$2; shift ;; esac; shift; done
head -c 64 /dev/urandom > "$f"
STUB
printf '#!/bin/sh\n' > $SYS/dev-shell
chmod 755 $SYS/dropbear $SYS/dropbearkey $SYS/dev-shell
dev() { $SH $P/dev-access "$@" > $T/out 2>&1; rc=$?; }
alive() { [ -s $T/dropbear.pid ] && kill -0 "$(cat $T/dropbear.pid)" 2> /dev/null; }

dev status;  want 'available no' 'no key in the image'; want 'on no' 'off at first'
dev on;      want 'not available: this image has no key' 'on without a key'; wantrc 1 'on without a key'
dev start;   wantrc 0 'start when off'; ok '! alive' 'nothing runs without a key'
echo 'ssh-ed25519 AAAA test' > $SYS/authorized_keys
dev status;  want 'available yes' 'a key in the image'; want 'running no' 'not running yet'
dev start;   ok '! alive' 'start does nothing while it is off'
dev on;      want 'the server runs$' 'on'; wantrc 0 'on'
ok 'alive' 'the server runs after on'
ok '[ -f $STATE/autotop/dev-access ] && [ -s $STATE/autotop/dev-hostkey ]' 'the choice and the key are kept'
ok '[ "$(cat $T/served-with)" = $STATE/autotop/dev-hostkey ]' 'served with the kept key'
first=$(cat $T/dropbear.pid); key=$(cksum < $STATE/autotop/dev-hostkey)
dev on;      ok '[ "$(cat $T/dropbear.pid)" = "$first" ]' 'on twice: still the one server'
dev status;  want 'on yes' 'status on'; want 'running yes' 'status running'
kill "$first"; rm -f $T/dropbear.pid		# a restart of the unit
dev start;   want 'the server runs$' 'start after a restart'; ok 'alive' 'runs again'
ok '[ "$(cksum < $STATE/autotop/dev-hostkey)" = "$key" ]' 'the same key after a restart'
dev off;     want 'off' 'off'; ok '! alive' 'the server ended'
ok '[ ! -f $STATE/autotop/dev-access ] && [ -s $STATE/autotop/dev-hostkey ]' 'off: the choice is gone, the key stays'
dev start;   ok '! alive' 'start after off does nothing'
touch $T/server-fails
dev on;      want 'the server did not start' 'a server that fails'; wantrc 1 'a server that fails'
rm -f $T/server-fails; dev off
export DEV_ACCESS_NO_STATE=1; rm -rf $STATE/autotop	# a unit whose partition is not there
dev on;      want 'no state partition: on for this session only' 'without the state partition'
want 'with a key for this session only' 'a session key'; ok 'alive' 'runs without the state partition'
ok '[ "$(cat $T/served-with)" = $T/dev-hostkey ] && [ ! -e $STATE/autotop ]' 'the session key is in RAM; nothing written to the partition'
dev off;     ok '! alive' 'off without the state partition'
unset DEV_ACCESS_NO_STATE
dev bogus;   wantrc 1 'an unknown word'

# ---- state-mount ----
C=$T/c; mkdir -p $C; export C
cat > $T/bb <<'STUB'
#!/bin/sh
# stand-in busybox: the real text tools; flash and mount commands counted, failing on demand
a=$1; shift
echo "$a $*" >> $C/log
count() { k=$(cat $C/$1.n 2> /dev/null || echo 0); echo $((k + 1)) > $C/$1.n; f=$(cat $C/$1.fails 2> /dev/null || echo 0); [ $k -ge $f ]; }
# Like the kernel: a partition is attached once, detached only when asked rightly (busybox 1.25:
# "ubidetach -d N CTRL_DEV"), and neither erased nor attached again while it is attached.
case $a in
sed | mkdir | cut) exec $a "$@" ;;
ubiattach) [ ! -f $C/attached ] && count attach && : > $C/attached ;;
ubidetach) [ "$*" = '-d 1 /dev/ubi_ctrl' ] && rm -f $C/attached ;;
mount) case "$*" in *remount*) exit 0 ;; esac; [ -f $C/attached ] && count mount ;;
flash_eraseall) [ ! -f $C/attached ] && count erase ;;
ubimkvol) [ -f $C/attached ] && count mkvol ;;
*) exit 0 ;;
esac
STUB
# sys/ubi-attach's stand-in: the attach that makes anew, with stock's reserve
mkdir -p $T/sm-sys
cat > $T/sm-sys/ubi-attach <<'STUB'
#!/bin/sh
echo "ubi-attach $*" >> $C/log
[ ! -f $C/attached ] && [ "$3" = 2 ] && [ ! -f $C/anew-fails ] && : > $C/attached
STUB
chmod 755 $T/bb $T/sm-sys/ubi-attach
printf 'dev:    size   erasesize  name\nmtd6: 06d00000 00020000 "rootfs"\nmtd7: 00600000 00020000 "userdata"\n' > $T/mtd
sm() {	# sm ATTACH_FAILS MOUNT_FAILS ERASE_FAILS
    rm -rf $C/* $T/st; echo $1 > $C/attach.fails; echo $2 > $C/mount.fails; echo $3 > $C/erase.fails; : > $T/window
    [ -n "${ANEW_FAILS:-}" ] && : > $C/anew-fails
    B=$T/bb SYS=$T/sm-sys STATE=$T/st MTD=$T/mtd STATE_RETRY_S=0 $SH $P/state-mount $T/window > $T/out 2>&1; rc=$?
}
erased() { grep -q '^flash_eraseall' $C/log; }

sm 0 0 0;  want 'userdata attached (ubi1), mounted read-only' 'a good partition'; wantrc 0 'a good partition'
ok '! erased' 'a good partition is not erased'; ok 'grep -q "^arm 7260000 600000$" $T/window' 'the window is armed'
ok 'grep -q "^ubiattach -m 7 -d 1" $C/log' 'the partition is found by its name'
sm 1 0 0;  want 'at the second attempt' 'one failed attach'; wantrc 0 'one failed attach'; ok '! erased' 'one failure erases nothing'
sm 0 1 0;  want 'at the second attempt' 'one failed mount'; ok '! erased' 'one failed mount erases nothing'
sm 2 0 0;  want 'could not be read, twice: making it anew' 'attach fails twice'; want 'userdata made anew, mounted read-only' 'made anew'
wantrc 0 'made anew'; ok 'erased && grep -q "^flash_eraseall /dev/mtd7" $C/log' 'the right partition is erased'
ok 'grep -q "^ubi-attach 7 1 2$" $C/log' "attached anew with stock's reserve for bad blocks (2 in 1,024), not the kernel's 20"
ok 'grep -q "^ubimkvol /dev/ubi1 -N userdata -m" $C/log && [ -s $T/st/autotop/made-anew ]' 'a volume, a filesystem and a note'
ok 'grep -q "^arm" $T/window' 'still armed after making anew'
sm 0 2 0;  want 'userdata made anew' 'mount fails twice'; wantrc 0 'mount fails twice'
ok 'erased && [ "$(grep -c "^ubidetach -d 1 /dev/ubi_ctrl" $C/log)" -ge 2 ]' 'an attached partition is detached before each new attempt and before the erase'
sm 2 0 1;  want 'NOT mounted and could not be made anew' 'the erase fails'; wantrc 1 'the erase fails'
ok 'grep -q "^disarm$" $T/window' 'disarmed when nothing could be done'
sm 9 0 0;  want 'userdata made anew' 'a partition of garbage: the ordinary attach never works, the one after the erase does'; wantrc 0 'garbage'
ANEW_FAILS=1 sm 2 0 0;  want 'could not be made anew' 'the attach after the erase fails too'; wantrc 1 'nothing works'
ok 'grep -q "^disarm$" $T/window' 'disarmed then'
printf 'mtd6: 06d00000 00020000 "rootfs"\n' > $T/mtd
sm 0 0 0;  want 'NOT mounted (no partition or no window)' 'no userdata partition'; wantrc 1 'no userdata partition'
ok '[ ! -s $T/window ] && ! grep -q ubiattach $C/log 2> /dev/null' 'nothing armed or attached without the partition'

# ---- fault-save ----
F=$T/fs; mkdir -p $F/tmp $F/state
i=0; while [ $i -lt 300 ]; do echo "line $i of the launcher"; i=$((i + 1)); done > $F/tmp/launcherd.log
echo 'launcherd ended with 139 at 400 s' > $F/tmp/launcherd-ends.log
fs() { FAULT_SAVE_TEST=1 STATE=$F/state T=$F/tmp $SH $P/fault-save "$@" > $T/out 2>&1; rc=$?; }
fs the launcher ended with 139
want 'kept as fault-0001.txt' 'a first record'; wantrc 0 'a first record'
ok 'head -n 1 $F/state/autotop/faults/fault-0001.txt | grep -q "^fault: the launcher ended with 139$"' 'it says what happened'
ok 'grep -q "line 299 of the launcher" $F/state/autotop/faults/fault-0001.txt && ! grep -q "line 100 of the launcher" $F/state/autotop/faults/fault-0001.txt' 'the last lines of the log, not all of it'
ok 'grep -q "launcherd ended with 139 at 400 s" $F/state/autotop/faults/fault-0001.txt' 'and the list of ends'
fs again
want 'less than a minute ago' 'a second within the minute is not kept'; wantrc 1 'a second within the minute'
ok '[ "$(ls $F/state/autotop/faults | wc -l)" -eq 1 ]' 'still one record'
k=0; while [ $k -lt 7 ]; do FAULT_SAVE_NOW=1 fs "fault number $k"; k=$((k + 1)); done
ok '[ "$(ls $F/state/autotop/faults | wc -l)" -eq 5 ]' 'the newest five are kept'
ok '[ -f $F/state/autotop/faults/fault-0008.txt ] && [ ! -f $F/state/autotop/faults/fault-0003.txt ] && [ -f $F/state/autotop/faults/fault-0004.txt ]' 'numbered on, the oldest gone'
ok 'grep -q "^fault: fault number 6$" $F/state/autotop/faults/fault-0008.txt' 'the newest is the last'
ok '[ -z "$(ls $F/state/autotop/faults | grep -v "^fault-[0-9][0-9][0-9][0-9].txt$")" ]' 'nothing half-written left beside'
# a phone given up on: records of their own
mkdir -p $F/stock/tmp
printf 'udhcpd: started, v1.25.0\nsome other line\nudhcpd: sending ACK to 192.168.43.20\n' > $F/stock/tmp/hostapd.log
cs() { FAULT_SAVE_NOW=$now FAULT_KIND=connect R=$F/stock FAULT_SAVE_TEST=1 STATE=$F/state T=$F/tmp $SH $P/fault-save "$@" > $T/out 2>&1; rc=$?; }
now=
cs phone not found by Bluetooth
want 'kept as connect-0001.txt' 'a given-up phone has records of its own, and the minute of the faults is not theirs'; wantrc 0 'a first connect record'
ok 'head -n 1 $F/state/autotop/faults/connect-0001.txt | grep -q "^connect: phone not found by Bluetooth$"' 'it says what happened'
ok 'grep -q "line 40 of the launcher" $F/state/autotop/faults/connect-0001.txt && ! grep -q "line 39 of the launcher" $F/state/autotop/faults/connect-0001.txt' 'with more of the log: the whole attempt'
ok 'grep -q "sending ACK to 192.168.43.20" $F/state/autotop/faults/connect-0001.txt && ! grep -q "some other line" $F/state/autotop/faults/connect-0001.txt' 'and the addresses given out, nothing else of that log'
cs again
want 'less than a minute ago' 'a second within the minute is not kept'; wantrc 1 'a second connect record within the minute'
now=1; k=0; while [ $k -lt 10 ]; do cs "number $k"; k=$((k + 1)); done
ok '[ "$(ls $F/state/autotop/faults | grep -c "^connect-")" -eq 8 ] && [ "$(ls $F/state/autotop/faults | grep -c "^fault-")" -eq 5 ]' 'the newest eight, and the faults are all still there'
ok '[ -f $F/state/autotop/faults/connect-0011.txt ] && [ ! -f $F/state/autotop/faults/connect-0003.txt ] && [ -f $F/state/autotop/faults/connect-0004.txt ]' 'numbered on, the oldest gone'
# the driver asks for the session's log: the start of it and the end
i=0; while [ $i -lt 900 ]; do echo "entry $i of the drive"; i=$((i + 1)); done > $F/tmp/launcherd.log
ss() { FAULT_SAVE_NOW=$now FAULT_KIND=session R=$F/stock FAULT_SAVE_TEST=1 STATE=$F/state T=$F/tmp $SH $P/fault-save "$@" > $T/out 2>&1; rc=$?; }
now=
ss the driver asked
want 'kept as session-0001.txt' 'a session record'; wantrc 0 'a session record'
S1=$F/state/autotop/faults/session-0001.txt
ok 'head -n 1 $S1 | grep -q "^session: the driver asked$"' 'it says what happened'
ok 'grep -q "^entry 0 of the drive$" $S1 && grep -q "^entry 149 of the drive$" $S1 && ! grep -q "^entry 150 of the drive$" $S1' 'the first 150 lines of the log'
ok 'grep -q "^entry 550 of the drive$" $S1 && grep -q "^entry 899 of the drive$" $S1 && ! grep -q "^entry 549 of the drive$" $S1' 'and the last 350'
ok 'grep -q "(400 lines left out)" $S1' 'with a word on what is not there'
i=0; while [ $i -lt 300 ]; do echo "entry $i of the drive"; i=$((i + 1)); done > $F/tmp/launcherd.log
now=1; ss again; ss again; ss again
ok '[ "$(ls $F/state/autotop/faults | grep -c "^session-")" -eq 3 ] && [ ! -f $S1 ]' 'the newest three'
ok 'grep -c "^entry 0 of the drive$" $F/state/autotop/faults/session-0004.txt | grep -qx 1 && ! grep -q "left out" $F/state/autotop/faults/session-0004.txt' 'a short log goes in whole, once'
ok '[ "$(ls $F/state/autotop/faults | grep -c "^connect-")" -eq 8 ] && [ "$(ls $F/state/autotop/faults | grep -c "^fault-")" -eq 5 ]' 'the other kinds untouched'
# every drive's log, when the ignition goes off
i=0; while [ $i -lt 900 ]; do echo "entry $i of the drive"; i=$((i + 1)); done > $F/tmp/launcherd.log
ds() { FAULT_SAVE_NOW=$now FAULT_KIND=drive R=$F/stock FAULT_SAVE_TEST=1 STATE=$F/state T=$F/tmp $SH $P/fault-save "$@" > $T/out 2>&1; rc=$?; }
now=
ds the ignition went off
want 'kept as drive-0001.txt' 'a drive record'; wantrc 0 'a drive record'
D1=$F/state/autotop/faults/drive-0001.txt
ok 'head -n 1 $D1 | grep -q "^drive: the ignition went off$"' 'it says what happened'
ok 'grep -q "^entry 299 of the drive$" $D1 && ! grep -q "^entry 300 of the drive$" $D1 && grep -q "^entry 650 of the drive$" $D1 && ! grep -q "^entry 649 of the drive$" $D1' 'the first 300 lines and the last 250'
ok '[ "$(wc -c < $D1)" -le 56000 ]' 'within its size'
ds again
want 'less than a minute ago' 'the ignition off and on and off within the minute keeps one'; wantrc 1 'a second drive record within the minute'
now=1; ds again; ds again; ds again
ok '[ "$(ls $F/state/autotop/faults | grep -c "^drive-")" -eq 3 ] && [ ! -f $D1 ]' 'the newest three'
# a log longer than its last part and no longer than both parts together goes in whole
# (the car, 2026-12-07: a drive of some 300 lines lost its first minute)
i=0; while [ $i -lt 400 ]; do echo "line $i of a middling drive"; i=$((i + 1)); done > $F/tmp/launcherd.log
ds a middling drive
D2=$(ls $F/state/autotop/faults/drive-*.txt | tail -n 1)
ok '[ "$(grep -c "^line 0 of a middling drive$" $D2)" = 1 ] && [ "$(grep -c "^line 399 of a middling drive$" $D2)" = 1 ] && [ "$(grep -c "of a middling drive$" $D2)" = 400 ] && ! grep -q "left out" $D2' 'a middling log goes in whole, once'
ok '[ "$(ls $F/state/autotop/faults | grep -c "^session-")" -eq 3 ] && [ "$(ls $F/state/autotop/faults | grep -c "^connect-")" -eq 8 ] && [ "$(ls $F/state/autotop/faults | grep -c "^fault-")" -eq 5 ]' 'the other kinds untouched'

# ---- state-note: a small fact kept across power-off ----
N=$T/note; mkdir -p $N/tmp $N/state
sn() { STATE_NOTE_TEST=1 STATE=$N/state T=$N/tmp $SH $P/state-note "$@" < $N/in > $T/out 2>&1; rc=$?; }
printf 'AA:BB:CC:DD:EE:01\nAA:BB:CC:DD:EE:02\n' > $N/in; sn music-playing
want 'kept (music-playing)' 'a note is kept'; wantrc 0 'a note'
ok 'cmp -s $N/in $N/state/autotop/notes/music-playing' 'as it was given'
sn music-playing
want 'as it was' 'the same again writes nothing'; wantrc 0 'the same again'
: > $N/in; sn music-playing
want 'kept (music-playing)' 'an empty note is a note'; wantrc 0 'an empty note'
ok '[ -f $N/state/autotop/notes/music-playing ] && [ ! -s $N/state/autotop/notes/music-playing ]' 'and reads empty'
head -c 3000 /dev/zero | tr '\0' 'x' > $N/in; sn music-playing
ok '[ "$(wc -c < $N/state/autotop/notes/music-playing)" -eq 1024 ]' 'a kilobyte at most'
echo x > $N/in
sn ../etc/passwd;  wantrc 2 'a name that is a path'
sn;                wantrc 2 'no name'
ok '[ -z "$(ls $N/state/autotop/notes | grep -v "^music-playing$")" ] && [ -z "$(ls $N/tmp)" ]' 'nothing else written, nothing left behind'

# ---- the access point's name before hostapd starts (plana-up.sh) ----
A=$T/ap; mkdir -p $A
conf() { printf 'interface=wlan0\nssid=OLD NAME\nwpa_passphrase=keep&this/one\nchannel=36' > $A/conf; }
an() { B="qemu-arm -L $R $R/bin/busybox" $SH $P/plana-up.sh ap-name $A/conf $A/name > $T/out 2>&1; rc=$?; }
conf; printf 'My Car & 1/2 \\ "x"\r\n' > $A/name; an
want "access point name: the unit's own" 'the stored name goes into the file'; wantrc 0 'the stored name'
ok 'grep -qxF "ssid=My Car & 1/2 \\ \"x\"" $A/conf' 'as data: what a shell or sed would read as its own stays as typed, the line end goes'
ok 'grep -qxF "wpa_passphrase=keep&this/one" $A/conf && grep -qxF "interface=wlan0" $A/conf && grep -qxF "channel=36" $A/conf && [ "$(wc -l < $A/conf)" -eq 4 ]' 'every other line as it was, the last one too'
conf; printf 'No line end' > $A/name; an
ok 'grep -qxF "ssid=No line end" $A/conf' 'a name file without a line end'
conf; printf '123456789012345678901234567890123\n' > $A/name; an
want 'not usable (33 bytes)' 'a name hostapd would refuse is not written'
ok 'grep -qxF "ssid=OLD NAME" $A/conf && [ ! -e $A/conf.new ]' 'the file is left alone'
conf; printf '12345678901234567890123456789012\n' > $A/name; an
ok 'grep -qxF "ssid=12345678901234567890123456789012" $A/conf' '32 bytes is the longest'
conf; printf '\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\303\251\n' > $A/name; an
want 'not usable (34 bytes)' 'counted in bytes, not letters (17 accented letters)'
conf; : > $A/name; an
ok 'grep -qxF "ssid=OLD NAME" $A/conf' 'an empty name file: the name of the configuration stays'; wantrc 0 'an empty name file'
conf; rm -f $A/name; an
ok 'grep -qxF "ssid=OLD NAME" $A/conf' 'no name file: the same'; wantrc 0 'no name file'

kill $(cat $T/dropbear.pid 2> /dev/null) 2> /dev/null
rm -rf $T
[ $fails = 0 ] && echo "system scripts: $n checks passed" || echo "system scripts: $fails of $n FAILED"
[ $fails = 0 ]
