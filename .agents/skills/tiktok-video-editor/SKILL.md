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
- **Final Output Directory**: Always save completed videos to `D:\Video Final\<Product_Name>_TikTok_Edit.mp4` (create `D:\Video Final` if it does not exist).

## Workflow

### 1. Inspect and Review Source Clips
1. List all media files in the user's `Video` folder and probe resolution, fps, and duration with `ffprobe`.
2. Read every clip with `read_file` to identify each clip's role and check speech/visual quality:
   - **Clip A (Hook)**: MC introduces the discount/product.
   - **Clip B (Price Announcement / Phân cảnh báo giá)**: MC anchors the price (*"Không phải Xk đâu..."*).
   - **Clip C (Product Details)**: MC describes features, materials, and accessories.
   - **Clip D (B-roll Showcase)**: Product close-ups, usage shots, text banners, and background music.
3. **Trim mistakes and dead air**: Identify and cut out any stumbles (*nói vấp*), repeated/failed takes, or awkward pauses/dead air before assembling.

### 2. Timeline Structure & Transitions
Assemble in this order (`1080×1920`, `24 fps`, `libx264 -preset medium -crf 18`, `aac 192k`, `-movflags +faststart`):

1. **Section 1 — Hook + Intro B-roll**:
   - Start with MC Hook (`~2.0–3.0s`).
   - `xfade` (`fade`, `0.25s`) into **~3.5–3.75s of Intro B-roll** (e.g., wide product banner shot + 1 macro/detail shot from Clip D, connected with `smoothleft` `0.25s`).
   - `xfade` (`fade`, `0.25s`) back to MC closing the hook, keeping exact lip-sync.
2. **Section 2 — Price Announcement**:
   - `xfade` (`smoothleft`, `0.15s`) + audio `acrossfade=d=0.15:c1=tri:c2=tri` into Clip B.
   - Keep MC on-screen for the price-anchor delivery (do not cover with B-roll unless requested).
3. **Section 3 — Product Details + B-roll Showcase + Closing**:
   - `xfade` (`smoothleft`, `0.15s`) + audio `acrossfade=d=0.15:c1=tri:c2=tri` into Clip C (`~1.5–1.75s` of MC).
   - `xfade` (`fade`, `0.25s`) into remaining B-roll shots from Clip D (`~6.0s`, including usage/close-up shots and the final product banner).
   - `xfade` (`fade`, `0.25s`) back to MC for the final `~2.0–2.5s` closing smile.

> **Lip-sync rule for `xfade`**: Normalize every video segment with `fps=24,settb=AVTB` before `xfade`. Calculate `offset` values so the total video duration matches the `acrossfade`-joined MC voiceover duration to the millisecond, and resume MC segments at the exact timestamp matching the audio track.

### 3. Audio Mixing Rules
- **Voice clarity**: Use `amix=inputs=3:duration=first:normalize=0` so MC voice stays at 100% without attenuation. Do **not** apply `dynaudnorm` after `amix` (it pumps up background music during speech pauses).
- **B-roll music volume**: Set B-roll BGM very low (`volume=0.07`).
- **No music in Price Announcement**:
  - `[bgm1]`: Plays during Section 1 and fades out (`afade=t=out`, `~0.55s`) right before Section 2 begins.
  - **Section 2 (Price Announcement)**: **Mute B-roll music completely** — MC voice only.
  - `[bgm2]`: Delayed (`adelay`) to the exact start of Section 3, fades in (`~0.40s`), and fades out (`~1.50s`) at the end of the video.

### 4. Verify Before Delivering
- Read the rendered `.mp4` in `D:\Video Final\` with `read_file` to verify:
  - Lip-sync is tight across all MC segments.
  - Transitions (`fade` / `smoothleft`) are smooth with no frozen frames.
  - B-roll music is subtle (`volume=0.07`) in Sections 1 & 3 and completely silent in Section 2.
  - No stumbles or dead air remain.
