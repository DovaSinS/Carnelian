# AI Agent Setup Guide — Carnelian Windows RX 7900 XTX

Runbook for **Claude Code**, **Antigravity**, **Codex**, or any coding agent setting up this `windows-7900xtx` fork on a Windows 10/11 PC with a single **AMD Radeon RX 7900 XTX (24 GB, `gfx1100`)**.

For manual human instructions (and optional DFlash2 setup), see [`WINDOWS_GUIDE.md`](WINDOWS_GUIDE.md). For upstream Linux/general model prep details, see [`docs/AGENT_SETUP.md`](docs/AGENT_SETUP.md).

---

## Prompt to Give Your Agent

```text
Follow WINDOWS_AGENT_SETUP.md in this repo to preflight, build, and configure Carnelian on my RX 7900 XTX (Windows, space-free paths, no admin, local 127.0.0.1:8080 only). Ask me before downloading large model weights or changing any paths outside C:\AI\.
```

---

## 0. Agent Guardrails

- **No admin rights / no global installs:** Do not install a standalone AMD HIP SDK, system drivers, or tools requiring Administrator elevation. `build-windows-template.bat` downloads ROCm wheels locally into `<REPO>\.rocm-win`.
- **Space-free paths only:** Every repo, venv, build, and model path MUST have zero spaces (e.g., `C:\AI\Carnelian` and `C:\AI\models`). Abort and ask the user if the chosen target path contains spaces.
- **Localhost only by default:** Keep `"host": "127.0.0.1"` and `"open_browser": false` in the runtime config unless the user explicitly asks for LAN access with authentication.
- **Stop server before copying rebuilds:** Windows locks a running `strata.exe`. Always check/stop any running test instance on the target port before copying `dist\strata-windows-x64-hip\*` into `dist\eng\`.
- **Never commit user configs or logs:** Personal paths and local `*.log` files stay out of git.

---

## 1. Preflight Checks

Verify all of the following before starting a build:

1. **OS & RAM:** Windows 10 or 11 (64-bit) with **64 GB system RAM** (`256K` holds `2.58 GiB` pinned RAM, `512K` holds `5.16 GiB`, `1M` holds `10.31 GiB`).
2. **GPU index (`0` vs `1`):** Check whether an AMD CPU iGPU (e.g., Ryzen 7000/9000) is enabled alongside the RX 7900 XTX. If an AMD iGPU is device `0`, set `"gpu": 1` in the config instead of `0`.
3. **Tools installed:**
   - **Visual Studio 2022 Build Tools** with **Desktop development with C++** and **C++ CMake tools for Windows** (`cmake`, `ninja`).
   - **Python 3.10+** (3.12 tested) and **Git**.
4. **Free disk space:** ~10 GB for repo + `.rocm-win` + build artifacts, plus ~40 GB for model files.

---

## 2. Clone & Python Environment

```powershell
git clone -b windows-7900xtx https://github.com/DovaSinS/Carnelian.git C:\AI\Carnelian
cd C:\AI\Carnelian
py -3 -m venv C:\AI\Carnelian\.venv
C:\AI\Carnelian\.venv\Scripts\python.exe -m pip install --upgrade pip numpy
```

---

## 3. Build the Windows Engine (`gfx1100`)

1. Inspect `C:\AI\Carnelian\build-windows-template.bat` and verify `REPO=C:\AI\Carnelian` (or the user's space-free repo path).
2. Run `build-windows-template.bat` from a normal Command Prompt (no admin).
   - First run downloads ROCm wheels (~7 GB) into `.rocm-win` and builds `dist\strata-windows-x64-hip\strata.exe`.
   - If you ever change CMake/build flags later, delete `build-hip-win` before rebuilding.
3. Copy all contents of `C:\AI\Carnelian\dist\strata-windows-x64-hip\` (`strata.exe`, DLLs, `rocm\`, `tuning\`) into `C:\AI\Carnelian\dist\eng\`:

```powershell
robocopy C:\AI\Carnelian\dist\strata-windows-x64-hip C:\AI\Carnelian\dist\eng /E
```

*(Note: `robocopy` exits `0–7` on success; anything `>= 8` is an error.)*

---

## 4. Download & Pack Model Files

Follow [`docs/AGENT_SETUP.md`](docs/AGENT_SETUP.md) sections **3 & 4** using `C:\AI\Carnelian\.venv\Scripts\python.exe` for every Python script:

1. Download **Qwen4-35B-A3B `UD-IQ4_XS`** trunk + shard 2 n-gram table (`Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf`) + Unsloth's **MTP sidecar** (`MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf` from https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/main/MTP, 2.0 GB; tested: SHA-256 `09ee7bbed8eb6e8108c4d5eadbfb34f24e899a74ebae65a6675e7b0d660d7cf6`, the 2026-12-07 update; see `docs/QWEN4_35B.md` section 9) — ask user confirmation before downloading large weights.
2. Run in order:
   - `terminal\tools\qwen4_split_gguf.py`
   - `terminal\tools\iq_pack.py --compat-bf16`
   - `terminal\tools\qwen4_neutral_profile.py`
   - `terminal\tools\mtp_qwen4_rt.py --gguf <sidecar> --out C:\AI\models\qwen4-35b-a3b\mtp-rt` (the template's `--mtp` folder)
   - DFlash2 instead of MTP (optional): `terminal\tools\dflash2_pack.py` and the DFlash2 steps in `WINDOWS_GUIDE.md`

---

## 5. Configure Runtime (`Exact Mode` Default vs. Optional `Fast Mode`)

1. Copy `config-template-256k-bf16.json` to `C:\AI\Carnelian\terminal\config-256k-bf16.json`.
2. Replace `C:\\AI\\...` placeholder paths with the user's real space-free paths (escaped `\\` in JSON), set `"gpu"` (`0` or `1`), and keep `"host": "127.0.0.1"`.
3. **Exact Mode (default in template):** Keeps `--pcie-frac 0`, `--adapt-swaps 0`, `STRATA_EXPERT_SLOTS_MAX=9000` (change to **`8000`** if `--max-context` is `524288` or `1048576`), `STRATA_IQ_MT_MIN=1`, `STRATA_SPEC_FIXED=1`, `STRATA_PREFILL_CPU_SHARE=0`, `STRATA_PREFILL_HOST_PLAN=0`, and `STRATA_RDNA_OFF=1024`.
4. **Optional Fast Mode (~26% faster writing):** Only if the user requests maximum daily speed instead of identical post-restart wording, remove those 7 repeatability switches (keep `STRATA_RDNA_OFF=1024`).

---

## 6. Start & Verify

```powershell
cd C:\AI\Carnelian\terminal
C:\AI\Carnelian\.venv\Scripts\python.exe serve\server.py --engine strata --config C:\AI\Carnelian\terminal\config-256k-bf16.json --host 127.0.0.1 --port 8080
```

Verify both the HTTP endpoint and engine log before reporting success:

```powershell
curl.exe -fsS http://127.0.0.1:8080/health
```

Confirm these lines appear in `strata-qwen4-35b-a3b-ud-iq4_xs.log`:
- `exact speed switches on by default`
- `1280 MiB reserved`
- `expert cache`
- `STRATA_EXPERT_SLOTS_MAX` (when Exact Mode is active)
- `two-pass QSA select` (appears once a prompt exceeds ~48K tokens)
