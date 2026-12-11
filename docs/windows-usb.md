# Windows USB kit

On x64 Windows 10 or 11, the recipient opens **Install Rewired.cmd**, selects
a supported Twilight Princess disc image, then uses **Twilight Princess -
Rewired** on the desktop. Setup copies the game and kit into the user's local
app data. It checks each archive before extraction and moves the finished
installation into place. A repeat installation restores the shortcut. Connect
the controller before launch so its SDL name and vendor/product IDs can select
the correct mapping file. The launcher seeds only a missing controller file.

To assemble a private kit, use the windows-mods workflow for the native
production components. Download its windows-modules artifact to a local
directory. Use the official v2.0.3 Windows x86_64 runtime archive and the
installed revision 33 Rewired Playtest profile as sources. Run:

```sh
python3 tools/build_windows_usb.py --runtime PATH/TO/Dusklight-v2.0.3-win32-x86_64.zip \
  --modules PATH/TO/windows-modules --profile 'PATH/TO/Rewired Playtest/profile' \
  --out 'PATH/TO/EMPTY/Rewired for Windows'
```

The private output includes the locally provisioned HUD and texture assets.
Keep it off the public repo. Archive splitting keeps individual files below
900 MiB. Copy the whole output folder to USB. The game picker supplies the
recipient's disc image. Player saves and account data are excluded.

The Windows runner exercised setup integrity rejection, first install, local
disc copy, desktop shortcut creation, repeat install and SDL initialization.
The completed kit's 16 archives passed hash and CRC checks. A cold start with
the native Windows modules under Wine on the Radeon 610M reached the opening
sequence and reported ten active mods. A prior Wine run on the RX 9070 XT lost
its Vulkan device with an earlier build. Physical DualSense input, gameplay on
the recipient's hardware, and the escort mission remain unverified. The runtime
is stock Windows 2.0.3 and lacks the private Linux renderer capacity changes.
Upstream logged two unavailable optional Collection hooks for item tags and
shadows. The inventory overlay still requires a Windows gameplay check.
