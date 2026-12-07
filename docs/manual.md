# The launcher: user manual

The pictures are the launcher's own screens, drawn by `make ui-snap` with
sample phones and names.

## The idea

The launcher is a detour, not a home. In the car you live in CarPlay or in
the car's own BMW screens; the launcher appears when you ask for it, or when
no phone connects by itself, and steps aside as soon as its job is done.

## Getting in and out

| You want | Do |
| --- | --- |
| The unit's picture, from the BMW picture | Touch the screen: CarPlay if a session is running, otherwise the launcher |
| To switch between the BMW picture and the unit's (CarPlay if a session is up, otherwise the launcher) | Long press MENU on the controller |
| Back to the BMW picture, from the launcher's Home | The controller's Back, or MENU |
| The BMW picture, from CarPlay | CarPlay's car icon, or a short press of MENU |
| Back into CarPlay | Touch the screen, or long press MENU |

Every launcher screen works with the controller's knob (turn to move the
amber ring, push to choose, Back to go up) and by touch.

Inside CarPlay the knob is CarPlay's: turn moves its selection, push
chooses, and Back is CarPlay's own Back. MENU stays the car's. The steering
wheel's up and down are the next and the previous track; which way up goes
is a setting (General, **Steering wheel up**).

## Home

![Home](manual/home.png)

Your paired phones as tiles, four to a page; swipe or keep turning for the
next page. Each phone is in one state:

| State | Meaning |
| --- | --- |
| **Connected** (blue tile) | CarPlay is running with this phone. Push it to go to CarPlay. |
| **Last used** | The phone connected most recently. The ring starts here. |
| **Paired** | Known to the unit. Push it to connect. |
| **Unreachable** (red square) | The last attempt to connect failed. Push to try again; it clears at the next ignition. |

At the top: the phone CarPlay is running with, the Bluetooth mark (there
when Bluetooth is up, with a short line at either side when a phone is
connected), and the clock, which is the car's own time once the car has
said it. The cog under the tiles opens Settings.

**Pair a phone** is always the last tile, so Home is never empty:

![Home with no phones](manual/home-empty.png)

## Connecting and pairing

![Connecting](manual/connecting.png)

Pushing a tile shows one line and a spinner for as long as the unit is
trying: usually 15 to 20 seconds. When CarPlay is up the picture switches to
it by itself. If an attempt has to be repeated the line becomes "Still
trying …". **Cancel**, or the controller's Back, returns to Home.

If the unit gives up, it says so for three seconds and returns to Home with
the tile marked Unreachable:

![Could not connect](manual/failed.png)

Pairing uses the same screen. Push **Pair a phone**, then choose the unit by
its name in the phone's Bluetooth settings and confirm the code on the
phone:

![Pairing](manual/pairing.png)

## Two phones in the car

When CarPlay has just come up and another phone is paired, a banner offers
the other one for eight seconds. Tap it to switch; tap beside it, or wait,
and it goes. "Offer other phone in CarPlay" (General) turns it off.

![The switch banner over CarPlay](manual/banner.png)

A phone that is not the one in CarPlay is kept off the unit's hands-free and
off its Wi-Fi: after a switch the unit's Wi-Fi gets a new passphrase that
only the chosen phone is given (not while Developer access is on: the
passphrase stays then).

## Driver profiles

If the car's driver profile is known to the unit, each profile can have its
phone, and that phone is connected at ignition without the launcher showing
at all. **This needs the optional MCU patch** (`mcu/profile`), which makes
the MCU pass the profile on; without it nothing connects by itself: touch
the screen and push a tile.

The active profile is shown at the top right of every launcher screen,
before the clock: a person and the profile's number, or "Guest".

- A profile without a phone waits on Home. The phone you connect
  or pair there becomes that profile's phone, once CarPlay is up with it:

  ![A profile without a phone](manual/home-profile.png)

- Under the Guest profile nothing is remembered and the switch banner is
  not shown:

  ![Guest](manual/home-guest.png)

- Choosing another phone on Home while the profile has one is for this
  drive only.
- "Connect at ignition" (General) set to Off means the unit never connects
  by itself.

A phone's own list (General → Paired phones → the phone) has a **Driver
profile** row: None, or Profile 1 to 3. Giving a phone a profile that
another phone holds moves the profile to it.

## Settings

![Settings](manual/settings.png)

Lists, as in the car's own settings. A row with a chevron opens a list; a
row with a value steps to its next value when pushed; an amount is changed
by pushing it and turning. Every list ends in **Back**.

Some settings are the unit's and the same for everybody: Name, Steering
side, Offer other phone in CarPlay, Developer access, and the phones. The
others are the driver's: Connect at ignition, Steering wheel up, Resume music, Brightness,
Visual effects and everything in Sound are kept once for each of the car's
driver profiles, and
the profile shown at the top right says whose are on the screen. They change
with the driver. A profile's first drive starts from the settings used when
the car names no profile; a guest starts from those every time, and what a
guest changes lasts for the drive. Without the MCU patch the car's profile
is never known and there is one set. All settings are kept across power-off.

### General

![General](manual/general.png)

- **Name**: the name the unit shows to phones, over Bluetooth and Wi-Fi.
- **Connect at ignition**, **Offer other phone in CarPlay**: see above.
- **Paired phones**: the list of phones; each opens its own list.
- **Steering wheel up**: Next track or Previous track, in CarPlay; down is
  the other.
- **Resume music**: On or Off. On, music that was playing when your phone's
  CarPlay session ended starts again when its next session comes up: after
  the next ignition, or when you come back to the car with the phone. If
  you had paused it, it stays paused.

![Paired phones](manual/phones.png)
![One phone](manual/phone.png)

**Connect** or **Disconnect** act at once. **Forget this phone** asks first,
with the ring on Cancel:

![Forgetting a phone](manual/forget.png)

### The name

Opened with the knob, the name is typed on a dial (turn, push to type; the
functions are along the bottom). Opened by touch, on a keyboard. Either
changes into the other as soon as you use the other hand.

![The dial](manual/name-dial.png)
![The keyboard](manual/name-keys.png)

A phone keeps the name it first saw for its list of cars until the phone is
restarted; the label on the car's tile follows at the next connection.

### Display

![Display](manual/display.png)

- **Brightness**.
- **Steering side**: which end the cog and a part-filled row of tiles stand
  at.

  ![Right-hand drive](manual/home-right.png)

- **Visual effects**: On moves screens in and out and fades into CarPlay;
  Off cuts.
- **Car's screen for parking**: when the unit gives way to the car's own
  screen. "Reverse and sensors", as the unit comes: in reverse, and for as
  long as the car's parking sensors are on. "Reverse only": in reverse, and
  CarPlay is back when the selector leaves it. Choose "Reverse only" if the
  car's screen stays over CarPlay after a start until MENU is pressed: the
  car keeps its sensors on as it pulls away, and the unit does not always
  hear them go off. The row shows what was last chosen here; the choice is
  kept in the unit's MCU.

### Sound

![Sound](manual/sound.png)

- **Media volume**, **Call volume**, **Navigation volume**: 0 to 40, the
  unit's level into the car, under the car's own volume knob: what plays, a
  CarPlay call, and CarPlay speaking a direction. The first start takes them
  from what the unit had under the stock software.
- **Music when reversing**, while the car shows its camera or parking view:
  **Lower** (to the **Reversing volume** below it), **Pause** (and on again
  afterwards, if it was playing) or **No change**. A call is left alone.
- **Equaliser**: a **Preset** (Standard, Popular, Classic, Jazz, or Custom)
  and **Bass**, **Mid**, **Treble**, each 12 steps either side of flat.
  Setting a band by hand makes it Custom; Custom is remembered when you try
  a named one. A change is heard about a second after the hand rests.

  ![Equaliser](manual/equaliser.png)
  ![Presets](manual/preset.png)

- **Launcher sounds**: Off, Actions (everything but the tick of each knob
  step), or All; and **Launcher volume** for them, 1 to 10.

### System

![System](manual/system.png)
![System info](manual/info.png)

- **System info**: what runs (the app's version with its build time and
  commit, the system version, the kernel) and **Software update**.
- **Keep this session's log**: when something has just gone wrong. What the
  unit wrote down since it started is gone when the ignition is switched
  off; this keeps it for whoever looks into the fault. The row then reads
  "Kept". It changes nothing else. (The unit also keeps the log of each of
  the last three drives by itself, when the ignition goes off; this row is
  for the moment itself, and for a car that is awake without ignition.)
- **Developer access**: only in an image built with a developer's key
  ([developer-access.md](developer-access.md)); Off unless switched on.
- **Reboot**: asks first.

## Software update

Do this parked, with the phone in your hand and the update file on it
(a `.bundle` file made with `make app-bundle`).

![Software update](manual/update.png)

1. **Start.** The unit shows a code: point the phone's camera at it and
   join the unit's Wi-Fi. The name and passphrase are beside it for joining
   by hand. The next step follows by itself when the phone has joined;
   **Next** is there if it was on that Wi-Fi already.

   ![Joining the unit's Wi-Fi](manual/update-wifi.png)

2. **Type the address** shown into the phone's browser (a phone opens a
   plain `http://` address only when it is typed), choose the file there and
   send it.

   ![The address](manual/update-address.png)

3. The unit checks the file, says "Updating. Keep the ignition on" and
   restarts into the new software. If the new software does not start
   properly twice, the unit goes back to what it ran before by itself.

The page in the phone's browser also has **Save this session's logs**, for
when someone asks you for them.

Nothing listens before Start or after you leave the screen.
