# Binna launch assets

The linked originals retain the former Apex branding. The commands below produce new Binna artwork and video using the original score.

- [Apex launch MV](Apex-Launch-v3.mp4) — 30 seconds, 1080p60, H.264 with stereo AAC.
- [Feature poster](Apex-Bento-4K.png) — 3840 × 2160.

The on-screen readings are simulated. Binna is an independent iPhone app, not affiliated with Tesla. Bluetooth telemetry is experimental and requires a compatible vehicle. The soundtrack is synthesized, not a vehicle recording. See [Third-party notices](../../ThirdPartyNotices.txt) for artwork credits.

## Rebuild on macOS

Use the captures under [Preview](../../Preview/) as source footage. From the repository root, with FFmpeg on PATH and `pillow numpy opencv-python-headless scipy` installed:

`Apex-Launch-v3.mp4` uses one continuous generated instrumental, with two original synthetic EV motor textures mixed underneath. No third-party track or sample is reused. The main scene boundaries follow landmarks measured in the actual score; the film is not fed back into the music generator. See `Score/` for the prompt, selected conditioning and lossless score. Generated locally using ACE-Step 1.5 via acestep.cpp (Metal, 1.7B LM, Turbo Q4_K_M). The score is intentionally not cut or tempo-warped.

```sh
python Launch/Film/grid.py
python Launch/Film/music_cut.py
ffmpeg -i /tmp/apexfilm/v3-picture.mp4 -i /tmp/apexfilm/v3-mix.wav \
  -c:v copy -c:a aac -b:a 256k -movflags +faststart Launch/Film/Binna-Launch-v3.mp4
```
