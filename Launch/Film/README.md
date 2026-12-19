# Apex launch assets

- `Apex-Launch-v2.mp4` — 29-second English launch cut, 1080p60, H.264/AAC stereo.
- `Apex-Bento-4K.png` — standalone 3840×2160 feature board. `Apex-Bento.jpg` is the lightweight 1920×1080 version.
- `Apex.mp4` — original cut, retained for reference.

On-screen readings are simulated. Apex is an independent iPhone app, not affiliated with Tesla. Bluetooth telemetry is experimental and requires a compatible vehicle. The electric-drive soundtrack is synthesized, not a recording of a Tesla or a simulation of a particular model's drivetrain. Artwork notices are in `ThirdPartyNotices.txt`.

## Rebuild v2 on macOS

From the repository root, with FFmpeg on PATH and Python dependencies `pillow numpy opencv-python-headless scipy` installed:

```sh
export APEX_RENDER_DIR="${TMPDIR:-/tmp}/apex-v2"
python Launch/Film/grid.py
python Launch/Film/release.py
python Launch/Film/drive_score.py
ffmpeg -i "$APEX_RENDER_DIR/v2-picture.mp4" -i "$APEX_RENDER_DIR/v2-score.wav" \
  -c:v copy -c:a aac -b:a 256k -movflags +faststart Launch/Film/Apex-Launch-v2.mp4
```

`cues.py` holds shared audio/picture timing for the quick cuts, tile reveals and end card. No downloaded soundtrack or effects are required.

## v3 — music-led cut

`Apex-Launch-v3.mp4` uses one continuous generated instrumental, with two original synthetic EV motor textures mixed underneath. No third-party track or sample is reused. The main scene boundaries follow landmarks measured in the actual score; the film is not fed back into the music generator. See `Score/` for the prompt, selected conditioning and lossless score. Generated locally using ACE-Step 1.5 via acestep.cpp (Metal, 1.7B LM, Turbo Q4_K_M). The score is intentionally not cut or tempo-warped.

```sh
python Launch/Film/grid.py
python Launch/Film/music_cut.py
ffmpeg -i /tmp/apexfilm/v3-picture.mp4 -i /tmp/apexfilm/v3-mix.wav \
  -c:v copy -c:a aac -b:a 256k -movflags +faststart Launch/Film/Apex-Launch-v3.mp4
```
