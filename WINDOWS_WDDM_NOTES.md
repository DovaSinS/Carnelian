# Windows WDDM Stall Fixes & Debug Notes (AMD GPUs)

Why small-active MoE models (like **Qwen4-35B-A3B**) often run much slower on Windows than Linux — and the exact fixes used in this fork to close that gap on a single **RX 7900 XTX (`gfx1100`)**.

> **Untested on other AMD GPUs:** The kernel binaries/flags here are tuned for `gfx1100`, **but the WDDM techniques below may be adaptable to other AMD / RDNA cards** (`RX 7800 XT`, `7900 XT`, `9070 XT`, or other engines). Community tests and forks are welcome.

---

## Why Windows WDDM Hurts MoE Decode Speed

1. **Per-launch scheduling overhead:** Each generated token executes dozens of tiny GPU kernels (norms, RoPE, router, quantization, experts, shared down). Under Windows WDDM, submitting many small separate launches leaves the GPU idle waiting on the driver.
2. **~2 ms queue-flush stalls:** If queued HIP work isn't flushed promptly, WDDM can stall between batches instead of overlapping CPU dispatch and GPU execution.
3. **Silent VRAM paging by the display driver:** If Windows desktop apps + model weights approach full VRAM, WDDM silently pages allocations to system RAM, turning a ~38 s long-prompt read into several minutes.

---

## The 4 Fixes Used in This Fork

*(Core RDNA3 fused decode kernels come from routhjim's [`xtx-qwen4`](https://github.com/routhjim/Strata/tree/xtx-qwen4) branch, audited bit-for-bit on Windows.)*

| Fix | Switch / Value | What It Does |
| :--- | :--- | :--- |
| **1. Fused decode launches** | `STRATA_XTX_FUSE=169225346` *(+`512` for MTP 5)* | Merges small decode steps (`q/k/v` + indexer, norm + RoPE, SwiGLU + `q8_1`, QSA gate + quant, expert + shared down) into far fewer WDDM launches. |
| **2. GPU-side hit checks** | `STRATA_VERIFY_DEVICE_HITS=1` | Checks which MoE experts are already resident on the GPU instead of round-tripping to the CPU every step. |
| **3. Timely queue flush** | `STRATA_VERIFY_FLUSH_US=100` | Flushes queued decode work every `100 µs` to prevent WDDM ~2 ms polling stalls. |
| **4. Windows VRAM reserve** | `--vram-reserve-mib 512` *(auto-raised to `1,280 MiB`)* | Keeps `1,280 MiB` of VRAM free for Windows DWM/desktop apps so WDDM never pages VRAM to RAM. |

---

## Debug & Isolation Toggles (Testing on Other Cards)

If you are debugging stalls or adapting these ideas to another RDNA GPU, test one knob at a time:

- **Test flush timing alone (no custom fused kernels):**
  - Remove `STRATA_XTX_FUSE` and `STRATA_VERIFY_DEVICE_HITS`, keeping only `STRATA_VERIFY_FLUSH_US=100`.
- **Disable RDNA3 exact defaults:**
  - Set `"STRATA_GFX11_DEFAULTS": "0"` in `"env"` to compare against stock behavior without rebuilding.
- **Disable Windows WDDM budget tracking (diagnostic only):**
  - Set `"STRATA_WDDM_BUDGET": "0"` if Windows misreports available VRAM on a multi-GPU or iGPU system.
- **Disable a single `rdna_mmvq` path (`STRATA_RDNA_OFF`):**
  - Bitmask in `engine/src/kernels/cuda/rdna_mmvq.cu`: `1024` (`Q5_K` 4+ col path, enabled by default in template), `1` (`q6k`), `2` (`kq`), `4` (`q80 wmma`), `8` (`q80 dpp`), `16` (`q80 seg`), `32` (`seg mix`), `64` (`route + shared`), `128` (`mtp fc`), `256` (`q40 head`).
- **Pre-flight hardware & tool check:**
  - Double-click [`check-windows-setup.bat`](check-windows-setup.bat) to check space-free paths, VS 2022 C++ tools, Python, RAM, free disk space, and AMD GPU device ordering (`0` vs `1` if a Ryzen iGPU is active).

---

## What to Look for in the Engine Log

When starting the server, check the `"log"` file configured in `config-template-256k-bf16.json`:

- `exact speed switches on by default` — confirms RDNA3 exact optimizations are active.
- `Windows budgets ... of this card's ... MiB` and `1280 MiB reserved` — confirms WDDM headroom is active.
- `expert cache ... slots` and `STRATA_EXPERT_SLOTS_MAX` — confirms how many of the `10,240` experts sit in VRAM.
- `two-pass QSA select` — confirms the two-pass RDNA3 sparse-attention scorer ran on prompts >48K tokens.
