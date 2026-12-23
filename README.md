# Vole Simulator

A cross-platform **Brookshear (Vole) Machine Simulator** built with C++17 and Qt 6.12 (QML / Qt Quick).

## Features
- Full 12-opcode Brookshear instruction set (`0x1` – `0xC`)
- Two's complement integer & 8-bit Brookshear floating-point ALU
- Interactive 256-byte Memory Grid & R0–RF Registers (tap to edit)
- Memory-mapped Screen Output (`0xFF` & `0x00`) with ASCII & Hex display
- Built-in Program Editor with 4 sample programs & `.txt` file loading (supports Android `content://` URIs)
- Auto-detection of `; pc:` and `; start:` header comments
- Step, Timed Run (20–1000 ms speed slider), Run to Halt, Reset, and Execution Trace log
- Responsive UI: mobile tabbed layout on Android, 3-column studio layout on Windows

## GitHub Release & Download Page Setup

1. **Create a GitHub repository** (e.g., `YOUR_USERNAME/Vole-Simulator`).
2. **Update the repo link** in [`docs/index.html`](docs/index.html) by changing:
   ```js
   const GITHUB_REPO = "YOUR_USERNAME/Vole-Simulator";
   ```
3. **Push the project** to GitHub (`signing/`, `build/`, and `release/` are ignored by `.gitignore`).
4. **Create a Release** on GitHub (e.g. tag `v2.0`) and upload:
   - `release/Vole-Simulator.apk` (signed Android `arm64-v8a` release APK)
   - `release/Vole-Simulator-Windows.zip` (standalone Windows 64-bit release)
5. **Enable GitHub Pages**:
   - Go to **Settings → Pages → Build and deployment**
   - Source: **Deploy from a branch**
   - Branch: `main`, Folder: `/docs`
   - Your download page will go live at `https://YOUR_USERNAME.github.io/Vole-Simulator/`.

> **Important:** Never commit `signing/vole-simulator.keystore` to GitHub — back it up safely so future app updates can be signed with the same key.
