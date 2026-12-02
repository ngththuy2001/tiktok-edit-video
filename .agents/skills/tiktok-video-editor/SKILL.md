---
name: tiktok-video-editor
description: >-
  Edits vertical 9:16 TikTok Shop / affiliate product review videos from raw MC
  and B-roll clips using FFmpeg. Use when the user provides a folder or paths of
  raw product videos (MC hook, price announcement, product details, B-roll
  showcase) and wants an edited TikTok video matching their established style.
---

# TikTok Product Video Editor

Standard workflow for cutting, assembling, and rendering vertical (`1080×1920`, `24 fps`) TikTok product review videos on this machine.

## Environment & Paths

- **FFmpeg / FFprobe**: Check `ffmpeg` in `PATH` first; on this machine it is installed via WinGet at:
  - `C:\Users\MienTrungComputer\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe`
  - `C:\Users\MienTrungComputer\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffprobe.exe`
- **Helper Script**: [build_tiktok.ps1](./scripts/build_tiktok.ps1) automates all `xfade` offset math, `1080×1920` scaling, lip-sync alignment, and BGM ducking/muting using `-Preset superfast` so standard renders finish synchronously in ~6–9 seconds.
- **Final Output Directory**: Always save completed videos to `D:\Video Final\<Product_Name>_TikTok_Edit.mp4` (create `D:\Video Final` if it does not exist).

## Workflow

### 1. Inspect and Review Source Clips
1. List all media files in the user's `Video` folder and probe resolution, fps, and duration with `ffprobe`.
2. Read every clip with `read_file` to identify each clip's role and check speech/visual quality:
   - **Clip A (Hook)**: MC introduces the discount/product.
   - **Clip B (Price Announcement / Phân cảnh báo giá)**: MC anchors the price (*"Không phải Xk đâu..."*).
   - **Clip C (Product Details)**: MC describes features, materials, and accessories.
   - **Clip D (B-roll Showcase)**: Product close-ups, usage shots, text banners, and background music.
3. **Check B-roll audio**: If Clip D has a voiceover (English or cutoff Vietnamese speech) instead of pure instrumental music, pass `-UseBgm $false` so it does not overlap the MC's voice.
4. **Trim mistakes and dead air**: Identify any stumbles (*nói vấp*), repeated/failed takes, or awkward pauses/dead air. If any clip needs internal trimming, build a custom `ffmpeg` filtergraph (or trim the clip first before calling `build_tiktok.ps1`).

### 2. Fast Render (`build_tiktok.ps1`)
For clean source clips, invoke [build_tiktok.ps1](./scripts/build_tiktok.ps1) directly via `-ExecutionPolicy Bypass`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\MienTrungComputer\.gemini\config\skills\tiktok-video-editor\scripts\build_tiktok.ps1" `
  -ClipA "<path>" -ClipB "<path>" -ClipC "<path>" -ClipD1 "<path>" `
  -OutputPath "D:\Video Final\<Product_Name>_TikTok_Edit.mp4"
```

Default timeline built by `build_tiktok.ps1`:
- **Section 1 (Hook + ~3.5s Intro B-roll)**: MC Hook (`0–2.25s`) → `fade` → Intro B-roll 1 (`0–2.0s`) → `smoothleft` → Intro B-roll 2 (`2.0–3.75s`) → `fade` → MC resumes lip-synced through end of Clip A. Soft BGM (`volume=0.07`) fades out before Section 2.
- **Section 2 (Price Announcement)**: `smoothleft` (`0.15s`) + `acrossfade` (`0.15s`) into Clip B. **BGM completely muted** — pure MC voice only.
- **Section 3 (Product Details + B-roll + Closing)**: `smoothleft` (`0.15s`) + `acrossfade` (`0.15s`) into Clip C (`0–1.75s`) → `fade` → Detail B-roll (`3.75–10.0s`, plus optional `-OverlayPng`) → `fade` → MC closing (`7.50s–end`). Soft BGM fades in (`0.4s`) and fades out (`1.5s`) at the end.

### 3. Video & Audio Encoding Rules
- **TikTok Compatibility (MANDATORY)**: Every `ffmpeg` render (including custom filtergraphs, PNG overlays, or pre-trimmed clips) **must** explicitly set `-c:v libx264 -profile:v high -pix_fmt yuv420p -movflags +faststart` (and end custom video filtergraphs with `format=yuv420p`). Never allow `libx264` to auto-negotiate `yuv444p` / `High 4:4:4 Predictive`, which TikTok rejects as unsupported.
- **Voice clarity**: Always use `amix=inputs=3:duration=first:normalize=0` and **never** apply `dynaudnorm` after `amix` (it pumps up background music during speech pauses).
- **B-roll music volume**: `volume=0.07`.
- **No music in Price Announcement**: Mute B-roll music completely during Section 2.

### 4. Verification
- For clean standard runs using `build_tiktok.ps1`, verify the `DONE: ... (duration: ...s)` output matches `durA + durB + durC - 0.30s`.
- Whenever custom trims (cutting stumbles/repeats), custom overlays (`-OverlayPng`), or non-standard edits were applied, read the final `.mp4` with `read_file` to visually and audibly verify lip-sync and cuts before delivering.
