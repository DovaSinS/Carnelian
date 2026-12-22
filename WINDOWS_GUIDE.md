# Windows guide: build and run Carnelian on an RX 7900 XTX

This guide uses example paths. Change them to yours, but keep them **free of spaces**:

| Example path | What goes there |
|---|---|
| `C:\AI\Carnelian` | The Carnelian code (the `windows-7900xtx` branch) |
| `C:\AI\models` | The model files (about 40 GB free space needed) |

## 1. What you need

- **System:** Windows 10 or 11, 64-bit.
- **GPU:** AMD Radeon RX 7900 XTX (24 GB) with the normal AMD Adrenalin driver. No HIP SDK is needed, because the
  build brings its own ROCm.
- **RAM:** 64 GB.
  - The 256K setting uses elastic host KV: starts at `0.64 GiB`, grows up to `2.58 GiB` in pinned RAM.
  - The 512K setting uses elastic host KV: starts at `0.64 GiB`, grows up to `5.16 GiB`.
  - The 1M setting uses elastic host KV with `STRATA_KV_HOST_ELASTIC=1` + `STRATA_KV_HOST_ELASTIC_SHRINK=1`: it starts at `0.64 GiB` in pinned RAM, grows up to `10.31 GiB` at a full 1M prompt, and frees `9.67 GiB` of slabs (`~7.5 GB` free RAM back to Windows) on chat reset (and uses `STRATA_EXPERT_SLOTS_MAX=8000` in exact mode).
- **Visual Studio 2022 Build Tools:** with the **Desktop development with C++** workload. Keep its **C++ CMake tools
  for Windows** part, which brings CMake and Ninja.
- **Python 3.10 or newer** (3.12 works) and **Git**.
- **Disk space:**
  - about 10 GB for the code, ROCm and the build,
  - about 40 GB for the model files.

No admin rights are needed for the build.

## 2. Get the code

```powershell
git clone -b windows-7900xtx https://github.com/DovaSinS/Carnelian.git C:\AI\Carnelian
cd C:\AI\Carnelian
```

`DovaSinS` is the fork that holds the `windows-7900xtx` branch.
[android-imdad/Carnelian](https://github.com/android-imdad/Carnelian) is the base it builds on.

## 3. Python for the server and the packing tools

```powershell
py -3 -m venv C:\AI\Carnelian\.venv
C:\AI\Carnelian\.venv\Scripts\python.exe -m pip install --upgrade pip numpy
```

## 4. Build the engine

1. Open `build-windows-template.bat` (in `C:\AI\Carnelian`) in a text editor and check that `REPO` matches your Carnelian folder.
2. Double-click it, or run it from a Command Prompt.
3. Wait for `Build OK`.
   - **First build:** it installs ROCm from AMD's Python wheel index into `C:\AI\Carnelian\.rocm-win` (about 7 GB),
     then compiles. Plan for a long first run.
   - **Later builds:** they only compile what changed.
   - **Output:** the engine lands in `C:\AI\Carnelian\dist\strata-windows-x64-hip\`.

The template uses the exact settings of the tested build:

- `STRATA_HIP_ARCHS=gfx1100`
- `STRATA_HIP_EXTRA_FLAGS=-DSTRATA_HIP_EXP_LAYOUTS -DSTRATA_HIP_MMVQ_IL`
- `STRATA_CMAKE_EXTRA=-DSTRATA_GEOMETRY=q4_lite -DSTRATA_KV_FP8=OFF`
- `STRATA_NO_SPLIT=1`
- `STRATA_NO_VISION=1`

These settings are read only when `build-hip-win` is created. To change one later, delete
`C:\AI\Carnelian\build-hip-win` first.

## 5. Put the engine where the config looks for it

The config template runs `C:\AI\Carnelian\dist\eng\strata.exe`. Copy the **contents** of
`C:\AI\Carnelian\dist\strata-windows-x64-hip\` into `C:\AI\Carnelian\dist\eng\`. That means `strata.exe`, the DLLs,
the `rocm` folder and the `tuning` folder. Do this again after every rebuild.

Stop the server before you copy: Windows locks a running `strata.exe`.

## 6. Prepare the model files

Follow Carnelian's own guide, `docs/AGENT_SETUP.md`, sections 3 and 4:

1. Download the model.
2. Cut out the 40-layer trunk (`terminal/tools/qwen4_split_gguf.py`).
3. Build the pack and tokenizer (`terminal/tools/iq_pack.py --compat-bf16`).
4. Nothing to make for the expert ranking: it comes with the code (`terminal\data\qwen4_strp_ranks.bin`).
5. Make the MTP drafter from Unsloth's `mtp-Qwen4-35B-A3B-Q8_0.gguf` (https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/main/MTP, 2.0 GB; the tested file is the 2026-12-07 update, SHA-256 `09ee7bbed8eb6e8108c4d5eadbfb34f24e899a74ebae65a6675e7b0d660d7cf6`):
   `terminal/tools/mtp_qwen4_rt.py --gguf mtp-Qwen4-35B-A3B-Q8_0.gguf --out C:\AI\models\qwen4-35b-a3b\mtp-rt`
   (an `mtp-rt` folder of about 923 MB; see `docs/QWEN4_35B.md`, section 9). For DFlash2 instead, see
   "Optional: Using DFlash2 instead of MTP" below.

On Windows, run each tool with `C:\AI\Carnelian\.venv\Scripts\python.exe`.

The speeds in this kit were measured with the **UD-IQ4_XS** trunk. Its n-gram table is the second file of the
UD-Q4_K_XL download. The config template expects these names; change them if yours differ:

| Config setting | Example file |
|---|---|
| `--pack` | `C:\AI\models\packs\qwen4-35b-a3b-ud-iq4_xs` |
| `tokenizer` | `C:\AI\models\packs\qwen4-35b-a3b-ud-iq4_xs\tokenizer` |
| `--native`, `--native-dense-gguf` | `C:\AI\models\qwen4-35b-a3b\trunk40-UD-IQ4_XS.gguf` |
| `--ple-gguf` | `C:\AI\models\qwen4-35b-a3b\Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf` |
| `--expert-profile` | `C:\AI\Carnelian\terminal\data\qwen4_strp_ranks.bin` (part of the code) |
| `--mtp` | `C:\AI\models\qwen4-35b-a3b\mtp-rt` |
| `--mtp-draft-vocab` | `C:\AI\Carnelian\terminal\data\draft_vocab_en.bin` (part of the code) |

## 7. Fill in the config

1. Copy `config-template-256k-bf16.json` to `C:\AI\Carnelian\terminal\config-256k-bf16.json`.
2. Change every `C:\AI\...` path to your real paths. In JSON, each `\` is written `\\`.
3. Set `"gpu"` to the number of your RX 7900 XTX. With one AMD GPU that is `0` (or `1` if your CPU has an enabled AMD iGPU, such as Ryzen 7000/9000).
4. Leave `"host": "127.0.0.1"` as it is: the server is then reachable from this PC only.

Settings in the template you should know:

| Setting | Value | Why |
|---|---|---|
| `--max-context` | `262144` | 256K-token chats (`0.64 → 2.58 GiB` elastic RAM). Use `524288` for 512K (`0.64 → 5.16 GiB`) or `1048576` for 1M (`0.64 → 10.31 GiB` peak, frees `9.67 GiB` of slabs / `~7.5 GB` free RAM back to Windows on reset when `STRATA_KV_HOST_ELASTIC=1` + `STRATA_KV_HOST_ELASTIC_SHRINK=1` are set). Both 512K and 1M require changing `STRATA_EXPERT_SLOTS_MAX` from `9000` to `8000` in exact mode. |
| `--kv-resident` | `32768` | Part of the KV cache stays in VRAM. Lower values hold a few more experts but decode slower. |
| `--kv` | `int8` | 8-bit KV cache. Keep it: 4-bit KV loses accuracy. |
| `--vram-reserve-mib` | `512` | On Windows the server raises it to 1,280 MiB by itself. |
| `STRATA_HC_Q8` | `0` | The full-precision BF16 hyper-connection link (the exact setup). |
| `STRATA_XTX_FUSE` | `169225858` | The fused 7900 XTX decode launches that passed the bit-exact gate, plus `512` for the fused MTP draft step. |
| `STRATA_VERIFY_FLUSH_US`, `STRATA_VERIFY_DEVICE_HITS`, `STRATA_FUSE_CONVAB`, `STRATA_GU_NT512_IQ4` | as in the template | The rest of the tested exact set. |
| `--pcie-frac`, `--adapt-swaps` | `0`, `0` | Exact mode: disables dynamic PCIe splitting and runtime expert swapping. |
| `STRATA_EXPERT_SLOTS_MAX` | `9000` | Exact mode: locks VRAM expert slots across restarts (above 256K max context use `8000`, or `8500` for 0–4% faster writing if ~0.8 GiB more VRAM is free at start). |
| `STRATA_IQ_MT_MIN`, `STRATA_SPEC_FIXED` | `1`, `1` | Exact mode: fixed quant threading and fixed draft step sizing. |
| `STRATA_PREFILL_CPU_SHARE`, `STRATA_PREFILL_HOST_PLAN` | `0`, `0` | Exact mode: keeps the CPU out of prompt reading and host-side planning. |
| `STRATA_RDNA_OFF` | `1024` | Fixes DFlash2 on-vs-off rounding differences (`20/20` match) at 0% speed cost. MTP on vs no drafter is not word-for-word equal (`143 / 160` short replies match); with MTP on, replies still repeat exactly, run after run and after a restart (temperature 0, same requests in the same order). |

The three new long-chat speedups need no setting. They are on by default for a discrete RDNA3 card:
`STRATA_SELECT_TWO_PASS`, `STRATA_TOPK_SAMPLE` and `STRATA_SELECT_LONG`.

### Optional: Switching to Fast Mode

Exact Mode is enabled by default in `config-template-256k-bf16.json` so replies match word-for-word between runs and across restarts (even at `1M` context), as long as you use temperature 0 and send the same requests in the same order. For daily chat or coding where identical wording across restarts isn't needed:

1. Remove the 7 repeatability settings from `"args"` (`--pcie-frac 0`, `--adapt-swaps 0`) and `"env"` (`STRATA_EXPERT_SLOTS_MAX`, `STRATA_IQ_MT_MIN`, `STRATA_SPEC_FIXED`, `STRATA_PREFILL_CPU_SHARE`, `STRATA_PREFILL_HOST_PLAN`), keeping `STRATA_RDNA_OFF=1024`.
2. Restart the server (no rebuild needed). With MTP, Fast Mode is probably not worth using now: it is no faster in short chats (`275` vs `274 tok/s`) and slower at 1M (tested 2026-12-22). With DFlash2, Fast Mode is about 4% faster in short chats (`298` vs `286 tok/s`, tested 2026-12-23, 1 run each). Model quality is the same, but near-tie words may vary between runs.

### Optional: Using DFlash2 instead of MTP

MTP is the default because it was faster in real coding work on this PC: replaying the same recorded Claude Code
sessions (prompt cache on), MTP wrote **9–17% faster** than DFlash2 Q8 at every length from 20K to 256K. DFlash2 is
still about 4–8% faster on short plain chats (tested 2026-12-23), and MTP reads prompts slower (2–3% in a same-build test, 6–14% across builds).

To switch `config-template-256k-bf16.json` from MTP to DFlash2:

1. **Pack the DFlash2 drafter** (`terminal/tools/dflash2_pack.py`, see `docs/AGENT_SETUP.md` sections 3b for the download and 4 for the pack).
2. **In `"args"`**, remove `--mtp` and `--mtp-q4`, and replace `--spec 5` / `--spec-min-p 0.5` with:
   - `"--draft", "dflash2"`
   - `"--draft-model", "C:\\AI\\models\\dflash2\\dflash2-qwen4-q8.pack"`
   - `"--draft-tap", "block-input"`, `"--draft-fallback", "none"`
   - `"--spec", "6"`, `"--draft-cap", "6"`
   - `"--spec-min-p", "0"`, `"--draft-conf", "0.2"`
   - Keep `"--lookup-chain", "3"` and `"--mtp-draft-vocab", "C:\\AI\\Carnelian\\terminal\\data\\draft_vocab_en.bin"`
3. **In `"env"`**, change `"STRATA_XTX_FUSE"` from `"169225858"` to `"169225346"`.

## 8. Start the server

```powershell
cd C:\AI\Carnelian\terminal
C:\AI\Carnelian\.venv\Scripts\python.exe serve\server.py --engine strata --config C:\AI\Carnelian\terminal\config-256k-bf16.json --host 127.0.0.1 --port 8080
```

Then open `http://127.0.0.1:8080` in your browser.

## 9. Check that it works

```powershell
curl.exe -fsS http://127.0.0.1:8080/health
```

In the engine log (the `"log"` path in the config), look for these lines:

- `exact speed switches on by default`: the card's exact defaults are on.
- `1280 MiB reserved`: the Windows VRAM reserve.
- `expert cache ... slots`: how many of the 10,240 experts are in VRAM.
- `two-pass QSA select`: shows up after a prompt longer than about 48K tokens.

Then try a quick test:

1. Paste a long text with one hidden fact in it (a "needle").
2. Ask for that fact. The model should find it.
3. On the test PC, a 250K-token prompt took about 38 s to read.

## 10. Turning things off and rolling back

- **Switch to Fast Mode (about the same speed with MTP, slight run-to-run variation):** remove the 7 exact-mode repeatability settings (`--pcie-frac 0`, `--adapt-swaps 0`, `STRATA_EXPERT_SLOTS_MAX`, `STRATA_IQ_MT_MIN`, `STRATA_SPEC_FIXED`, `STRATA_PREFILL_CPU_SHARE`, `STRATA_PREFILL_HOST_PLAN`) from your config and restart the server. No rebuild is needed.
- **One new speedup:** add it to the config's `"env"` with the value `"0"`, for example
  `"STRATA_SELECT_TWO_PASS": "0"`, and restart the server. No rebuild is needed.
- **All of the card's exact defaults:** `"STRATA_GFX11_DEFAULTS": "0"`.
- **The whole fork:** `git checkout b6f15be` (plain Carnelian), then rebuild (step 4) and copy (step 5).
  `git checkout windows-7900xtx` brings it back.
- **Your old setup:** keep a copy of your working config and of `dist\eng` before you update. To go back, copy them
  back.

## Common problems

| Problem | Fix |
|---|---|
| `The path ... has a space in it` | Move the code to a path with no spaces, like `C:\AI\Carnelian`. |
| `Visual Studio Build Tools with the C++ workload are needed` | Install the workload, or set `STRATA_VS` in the build template. |
| The 250K prompt takes minutes instead of about 40 s | Close other apps that use a lot of VRAM. The display driver pages VRAM when it runs out. |
| Copying into `dist\eng` fails | The server is still running. Stop it first. |
