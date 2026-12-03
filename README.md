# Iron Harvest Ultrawide Fix

An unofficial, reversible cinematic fix for **Iron Harvest** on ultrawide Windows displays.

At 32:9, prerecorded cinematics can be zoomed to fill the screen, cropping the top and bottom. This utility adds black sidebars to the original videos so the entire frame remains visible, while leaving gameplay resolution unchanged. It does not remove any letterboxing already present in the source.

## Compatibility

| Display | Status |
| --- | --- |
| 32:9 (e.g. 5120 × 1440) | Padding method confirmed working in-game by the maintainer |
| 3440 × 1440 (43:18, marketed as 21:9) | Experimental |
| 2560 × 1080 (64:27, marketed as 21:9) | Experimental |

The original 32:9 conversion was tested manually with a 1920 × 1080 cinematic padded to 3840 × 1080. The automated installer adds safeguards but has not yet been independently tested in-game. Other game builds, displays and in-engine cutscenes are not verified.

## Installation

1. Close Iron Harvest.
2. Download this repository using **Code → Download ZIP**, then extract it.
3. In Steam, right-click Iron Harvest and choose **Manage → Browse local files**. Locate the folder containing files such as `c01pol.mp4` and `c01pol.srt`. Typically it is `release\IronHarvest_Data\StreamingAssets\Cinematics` under the installation directory.
4. Open PowerShell in the extracted repository folder (type `powershell` in File Explorer's address bar). Run:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
   ```

5. Enter the cinematics folder path and choose your display aspect ratio. If FFmpeg is missing, the installer offers to install the Gyan FFmpeg package via WinGet. Review the script before running it; the execution-policy override applies only to that PowerShell process.
6. Test a single cinematic first when prompted. If it looks correct in-game, close the game and run the installer again for all cinematics.

FFmpeg can also be installed manually with `winget install --id Gyan.FFmpeg -e` or obtained through [ffmpeg.org](https://ffmpeg.org/download.html). If newly installed tools are not detected, open a fresh PowerShell window and retry.

Allow substantial free disk space for backups and re-encoded videos. Encoding time depends on your hardware and the number of cinematics.

## What the installer changes

- Only campaign-style MP4 filenames such as `c01pol.mp4` in the selected folder (not subdirectories).
- Uses FFprobe to inspect video dimensions; pads to the selected aspect ratio without scaling or cropping the source.
- Encodes video as H.264 with CRF 18 and copies all other streams without re-encoding them, including language audio tracks. External SRT subtitles are not touched.
- Validates output dimensions, stream types/codecs, frame counts when available, and duration before replacing a source.
- Retains each original under `Backups\<original filename>`. Existing backups are never intentionally overwritten; previously patched or ambiguous files are skipped.
- Uses temporary files in the backup directory, with replacement attempted only after conversion and validation.

If you already made a manual test patch, move its original `.mp4.bak` file into `Backups` and rename it to the original `.mp4` name before proceeding.

## Restore

Close the game. From the extracted repository folder, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Restore.ps1
```

Select the same cinematics folder. The restore utility copies backed-up originals back into place, retaining the backups. A subsequent install can reprocess files identical to their backups. To change aspect ratios, restore first, then rerun the installer.

Steam file verification or updates may restore or change the game files. If an update changes cinematic files, review and archive any existing backups before patching the updated versions. Do not blindly restore older versions over newer game assets.

## Troubleshooting

- **Still cropped:** Check that the selected aspect ratio matches your monitor, and that the affected scene is a prerecorded MP4 rather than an in-engine sequence.
- **Playback fails:** Restore the original. Report the display resolution, game version, FFmpeg version, affected filename and error in an issue.
- **Already patched:** The installer skips videos that already match the selected aspect ratio. A backup that differs from the current video is treated conservatively as a prior patch or game update.
- **Other resolutions:** The current presets are listed above. A monitor marketed as 21:9 can have different actual pixel ratios.

## Screenshots

See [screenshots/](screenshots/README.md) for planned comparison images.

## License and disclaimer

MIT-licensed scripts only. No game videos, audio, subtitles or other proprietary assets are distributed. Users must provide their own installed game files. This project is not affiliated with the game developers or publishers. Use at your own risk.
