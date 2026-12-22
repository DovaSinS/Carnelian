# Kernels and changes

This fork builds on Carnelian `b6f15be` (branch `windows-7900xtx`). The changes hold the 11 parts
below.

**The rule for every change:** the output must be bit-for-bit the same as without it. A change that was faster but
not exact was dropped, even when the error was tiny.

## The 11 parts of this fork

### 1. Windows build options: KV_FP8, STRATA_HIP_EXTRA_FLAGS and STRATA_VS

Build options only. Nothing changes at run time.

- **`STRATA_KV_FP8`:** now a CMake option (default ON, as before). The 7900 XTX build sets it OFF, which leaves out the
  `--kv fp8` kernels it never uses.
- **`STRATA_HIP_EXTRA_FLAGS`:** `build_windows.bat` adds these flags to the HIP compiler. This build uses
  `-DSTRATA_HIP_MMVQ_IL`.
- **`STRATA_VS`:** picks the Visual Studio folder (default: the newest one found).

### 2. RX 7900 XTX decode kernels behind STRATA_XTX_FUSE (bit-exact)

Each reply token goes through a "decode window" of many small GPU launches. On Windows every launch has a fixed cost,
so this part merges launches and trims kernels. All of it is opt-in, through `STRATA_XTX_FUSE` and the switches below.

**Source:** routhjim's [`xtx-qwen4` branch](https://github.com/routhjim/Strata/tree/xtx-qwen4) (MIT), merged into
Carnelian. `iq_xtx_fused.cuh` is his file unchanged, and `rdna_mmvq.cu` is his file plus the `STRATA_RDNA_OFF` mask; the other files merge his changes with
Carnelian's.

- **Fused launches:**
  - q together with k and v;
  - the indexer's key and query together with q, k and v;
  - the experts' launch combined with the shared expert's down projection;
  - norm with rope;
  - swiglu with the q8_1 quantize;
  - the QSA gate with the quantize of its rows.
- **Device-side resident plan and hits** (`STRATA_VERIFY_DEVICE_HITS=1`): the GPU, not the CPU, finds which experts
  are already in VRAM.
- **`STRATA_VERIFY_FLUSH_US=100`:** flushes the queued work on time.
- **Expert kernels:** `native_expert_grouped` was compiled for at most 120 registers, so more waves fit on each SIMD.
  IQ4_XS gets the 512-thread gate/up kernel (`STRATA_GU_NT512_IQ4=1`).
- **Q8_0 matrix-vector kernels:** new DPP, WMMA and segmented versions.
- **KV resolve block:** 256 threads (was 1,024, a whole WGP).

**Gate:** KL 0 at 25K and 89K, greedy replies identical, facts 8 of 8, needles found.

The bits in the tested value `STRATA_XTX_FUSE=169225346`, as the code comments describe them:

| Bit | What it fuses |
|---|---|
| 2 | The shared expert's fused launch on the Q8 FFN path (windows of up to 8 tokens) |
| 128 | The plan's launch also publishes the expert ids and rings the doorbell |
| 1024 | Up to two small BF16 matrices and up to three Q8_0 matrices in one launch |
| 2048 | The indexer's key and query projected with q, k and v |
| 8192 | Gate/up and down kernels compiled for 12 waves a SIMD (at most 120 registers) |
| 131072 | k, q and the indexer's query normed and rotated in one launch |
| 262144 | The QSA gate and the q8_1 quantize of its rows in one launch |
| 1048576 | The experts' launch combined with the shared down |
| 33554432 | The draft layer's input norms and quantize in one launch |
| 134217728 | The indexer tail's snapshot in the same launch |

Bits 1 and 64 were dropped: they were not bit-exact. Bit 4194304 needs the dropped `HC_REQ8` path. Bit 512 fuses the MTP draft step: the template
adds it (`169225858`) now that MTP is the default drafter. Use `169225346` with DFlash2.

### 3. Hyper-connection read with the weights in flight (bit-exact)

This part works on the hyper-connection (HC) read in `rdna_gr.cu`. It builds on routhjim's `rdna_gr_down_x` and
`rdna_gr_up_x` kernels from the same `xtx-qwen4` branch. The BF16 kernels, the in-flight loads and the gate spread are new here.

- **All tokens at once:** each window reads every token's inputs in one go.
- **BF16 path** (used with `STRATA_HC_Q8=0`, on by default there; `STRATA_HC_BFX=0` turns it off): new kernels give
  bit-for-bit the values of the old ones.
- **Loads in flight:** the small loads go first, and the loops run chunk-outer and token-inner. A barrier that fences
  only shared memory lets the weight loads stay in flight through it (`__syncthreads` would wait for them).
- **Gate spread:** after the shuffles, all 4 lanes hold the same sums. Each lane now gates its own tokens, instead of
  lane 0 gating them all.

**Result:** the HC time per window for 1 / 4 / 8 tokens went from 1.39 / 1.69 / 2.43 ms to 1.32 / 1.62 / 2.21 ms.
Outputs were bit-identical: 24 of 24 checksums, KL 0 at 25K and 89K, facts 8 of 8, needles found.

### 4. QSA decode top-k: the split kernels on HIP, in the long-context window graphs

Each reply token picks the most relevant blocks of the chat history (QSA "top-k"). Past about 135K cells, that pick
ran each query on one GPU compute unit.

- **How it works:** the split top-k from the CUDA backend now runs on HIP. It uses six launches over 2,048-block chunks
  and gives the same ids by construction.
- **When it runs:** only in the long-context window graphs, past 65,536 cells. Short chats keep the old one-launch
  path, where six launches would cost about 0.1 ms.
- **Switch:** `STRATA_SELECT_LONG`, on by default on discrete RDNA3 cards.
- **Result:** decode at a 250K prompt, per window: 1 token 9.93 to 9.40 ms, 4 tokens 13.93 to 12.99 ms, 6 tokens 15.99
  to 15.39 ms (4.8% faster). Short decode unchanged.

### 5. QSA prompt top-k: the one-read sample kernel on HIP

When reading a long prompt, the same pick runs for every prompt token.

- **How it works:** `block_topk_sample_kernel` reads the scores once. It hands the few queries it cannot settle to the
  old full kernel, and gives the same ids. It was CUDA-only and now runs on HIP.
- **When it runs:** prompt calls past 28,672 blocks.
- **Switch:** `STRATA_TOPK_SAMPLE`, on by default on discrete RDNA3 cards.
- **Result:** at a 250K prompt, select 6.93 to 6.23 s, prompt reading 39.0 to 38.3 s.

### 6. QSA prompt select: the exact two-pass block scorer on HIP gfx11

The block scorer computes six BF16 matrix products per head. At 250K it was the largest single part of prompt reading
(about 21%).

- **Pass 1** computes three of the six products: hi·hi, plus hi·mid and mid·hi in their own chain.
- **A bound per block** encloses the full score: Cauchy-Schwarz on the BF16 pieces, a model of the matrix unit's
  rounding, and the adds.
- **The band kernel** (ported from CUDA) lists the blocks whose range reaches each query's cut-off.
- **Pass 2** scores only those blocks again, with the full six-product chain at the same positions, bit for bit. A
  tile that overflows is scored in full.
- **The final pick** is therefore the same set of cells as before.
- **Switch:** `STRATA_SELECT_TWO_PASS`, on by default on discrete RDNA3 cards from 12,288 blocks (48K cells).
  `STRATA_SELECT_TWO_PASS_MIN` moves the start.
- **Checks:**
  - The parity test passes from 2K to 512K cells.
  - On a real 250K prompt, 0 of 2.33 million queries picked other blocks.
- **Result:** select 8.33 to 6.94 s, prompt reading 40.4 to 39.0 s at 250K.

Parts 4, 5 and 6 together: 250K prompt reading 40.2 s to 38.1 s (5.3% faster), and replies with no drafter 127 to
134 tok/s (6% faster).

### 7. Test fix: gfx11_extra_test expects the lists' real sizes

This is a test fix only. The unit test still expected old list sizes from before this work. It now checks the real
sizes, and it passes both with and without `STRATA_Q4_OPT`.

### 8. Repeatability fix: STRATA_RDNA_OFF=1024 and exact-mode defaults

- **`STRATA_RDNA_OFF=1024` (`rdna_mmvq.cu`):** turns off the 4+ column `Q5_K` `rdna_kq_mmvq2` rounding-order difference so
  DFlash2 on gives the exact same replies as DFlash2 off (`20 / 20`) at 0% speed cost. MTP on vs no drafter is not word-for-word equal (`143 / 160` short replies match); with MTP on, replies still repeat exactly, run after run and after a restart (temperature 0, same requests in the same order).
- **Exact-mode repeatability defaults (`config-template-256k-bf16.json`):** `--pcie-frac 0`, `--adapt-swaps 0`,
  `STRATA_EXPERT_SLOTS_MAX=9000` (`8000` above 256K max context), `STRATA_IQ_MT_MIN=1`, `STRATA_SPEC_FIXED=1`,
  `STRATA_PREFILL_CPU_SHARE=0`, and `STRATA_PREFILL_HOST_PLAN=0` keep floating-point reduction order fixed across
  runs and restarts (`160 / 160` short replies and identical replies after restarts at `250K`, `500K`, and `1M` / `987K`;
  with DFlash2 on 2026-12-14 and again with MTP on 2026-12-19).
- **Real expert ranking (template, 2026-12-22):** `--expert-profile` now points to `terminal\data\qwen4_strp_ranks.bin`
  (made by Strata, commit `67f7ff81`) instead of a neutral placeholder. Exact Mode writing (3 prompts, 2 passes): `238.7 -> 273.2 tok/s` at `8000` slots and
  `285.0 tok/s` at `8500`, but only about `+1%` at the template's `9000` (1 run). Fast Mode: no gain. **`8000` or `8500` slots at 1M:**
  `8500` writes 0–4% faster but needs ~0.8 GiB more free VRAM at start; with too little free, the engine takes fewer slots and
  replies change, so `8000` is the safe pick (two starts at `8500` got only `8386` and `8392`). Replies differ from the old template's. After a restart at 1M, all `37 / 37` requests
  (up to `987K`) were identical at each of the two settings.

### 9. Prompt reading: STRATA_KV_STAGE_FIT=1 and STRATA_KV_HOST_DMA=1 (2026-12-17, re-checked 2026-12-19)

- **`STRATA_KV_STAGE_FIT=1` (`prefill.cpp`, `generate.cpp`, new):** with the KV streamed from RAM (`--kv-resident` below
  `--max-context`), the prompt path sized its KV staging pool (in lent expert slots) for the whole context, even for
  a 300-token prompt. The switch sizes it for the request's own prompt (+4096 cells). Off by default.
  Measured at `--max-context 1048576`: prompt reading `300` tokens +23%, `1.2K` +29%, `5K` +4%, `25K` and longer +0-2%.
  At the template's 256K the pool is smaller, so the gain should be smaller too (not measured).
- **`STRATA_KV_HOST_DMA=1` (upstream switch):** KV copies on the DMA engine. Prompt reading +2.8% at 25K and +2.5% at
  89K. An earlier test listed it as not exact (one small change at 89K / 512K); a re-test at 256K, 512K and 1M max
  context (7-8 prompts each) did not show that.
- **Exactness:** `STRATA_KV_STAGE_FIT` on vs off gave byte-identical replies and first-token logits for 8 prompts from
  300 tokens to 500K (`1M` max context). `STRATA_KV_HOST_DMA` on vs off: the same at 256K, 512K and 1M. Both on vs both off on this build
  (2026-12-19, `1M` max context): 14/14 replies and 15/15 first-token logit dumps byte-identical for prompts from 300
  tokens to ~1M, and 6/6 replies and 7/7 dumps with the prompt cache on (three-turn chat and a shared 24K prefix).

### 10. 1M decode QSA scorer: STRATA_QSA_ROWS_HIP=1 (2026-12-21, bit-exact)

RDNA3 Wave32 DPP port of upstream Strata's `STRATA_QSA_ROWS` single-pass scorer (`qsa_select.cu`) for
`qsa_block_scores_long` on HIP (`!defined(STRATA_HIP_GFX906)`). Handles 1–8 queries in a single pass using
`permlanex16` + `update_dpp` + `readlane` with zero LDS and zero register spills (old kernel spilled 48 bytes).

- **When it runs:** long-context decode past 65,536 cells (`STRATA_SELECT_LONG=1`).
- **Exactness:** Exact Mode 1M (`987K`) gave identical 64 tokens and first-token scores across all 4 A/B/A/B runs.
  Combined exact check with Part 11 passed **32/32** short-to-89K replies and **33/33** first-token logit dumps byte-identical vs OFF.
- **Result:**
  - Exact Mode 1M (`987K`, repeat A/B/A/B, identical tokens & expert source): `19.00 / 19.28` -> `17.19 / 17.39 ms/window` (mean **`19.14 -> 17.29 ms`**, **`+10.7%`** faster).
  - Fast Mode 1M (`long1m`, 1 run per arm, full RAM expert arena): `15.13 -> 13.27 ms/window` (**`+14.0%`**, `128 -> 156 tok/s`).
  - Fast Mode `~960K` real coding replay (`mtp6b`, 8 requests, 1 run per arm, full RAM expert arena): `17.61 -> 15.43 ms/window` (**`-12.4%`** step time / **`+14.1%`** faster; `190.4 -> 239.6 tok/s`, all 8 requests faster per window; part of the tok/s jump comes from Fast Mode acceptance variance).
  - Short chats and 500K: ~0% change (targets near-1M scoring).

### 11. Elastic 1M host KV, Windows RAM fixes & upstream prefill flags (2026-12-21, bit-exact)

- **`STRATA_KV_HOST_ELASTIC=1` (`kv_stream.hpp`, `layer.hpp`, `layer.cpp`, `kv_stream.cu`, `kv_q8.cu`, `kv_q4.cu`, `qsa.cu`, `prefill/kernels.cu`, `tree_verify_kernels.cu`, `conversation_snapshot.cpp`, `generate.cpp`):**
  splits the 10.31 GiB 1M host KV into 65,536-cell slabs (`66.0 MiB/layer`, **`0.64 GiB`** across 10 QSA layers at startup)
  with a fixed-address VRAM slab pointer table (`d_table`) so captured HIP graphs stay valid. Saves **5–10 GiB** RAM below 1M;
  a full 1M prompt still allocates all 16 slabs (10.31 GiB peak).
- **Elastic startup RAM headroom (`qsa_host_kv_unallocated_bytes()`, `generate.cpp`):**
  reserves unallocated future slab growth (`9.67 GiB` at 1M; `0` when elastic is off) inside `arena_src.ram_keep_bytes`,
  `arena_src.hard_limit_headroom_bytes`, and the fallback `o.resident_headroom`. Kept free RAM safely above the 8 GiB floor
  (`8.23–13.6 GiB` min free at full 1M). *Caveat: the low-RAM fallback path (`o.resident_headroom`) is compiled and code-checked,
  but was not triggered on this 64 GB PC because enough RAM was free at startup.*
- **`STRATA_KV_HOST_ELASTIC_SHRINK=1` (`layer.hpp`, `layer.cpp`, `generate.cpp`):**
  on chat reset (after `kv_quiesce()`), zeroes `d_table` entries above `max(n + 256, conversations.longest_tokens() + 256)`
  and frees pinned slabs back to Windows (always keeping slab 0). It skips the GPU wait when no slab is past that size
  (2026-12-21: before, every request waited), and waits twice per GPU (before and after the clear), not twice per layer. Logged `150` slabs (`9.67 GiB`) freed after 1M
  (Windows free RAM rose `8.41 -> 15.94 GiB` in `rw05` and `13.6 -> 21.1 GB` in the Fast Mode run).
- **`STRATA_PLE_ADMIT_KV=1` (`generate.cpp`, `layer.cpp`):** counts full host KV (`10.31 GiB` at 1M) in `ple_resident_admit`.
- **`STRATA_UNLOCK_TRIM=1` (`engine/src/platform/memory.cpp`):** lowers `SetProcessWorkingSetSizeEx` before the second
  Windows `VirtualUnlock` trim so unlocked RAM is released back to the OS.
- **`STRATA_KV_STAGE_ROUND=1` (`generate.cpp`):** rounds `STRATA_KV_STAGE_FIT` staging pool sizes up to 4,096-cell buckets
  to avoid redundant `Prefill::relayout()` syncs on consecutive prompts differing by a few tokens.
- **Upstream Strata prefill flags enabled (not new fork code):**
  `STRATA_KV_PREFETCH=1`, `STRATA_PF_HC_REGION=1`, and `STRATA_EMB_REUSE_ACCOUNT=1` are existing upstream Strata switches
  turned on in the template. Passed **32/32** short replies, **33/33** logit dumps, and **1M** exact checks byte-identical vs OFF.
  Cut prompt-read VRAM borrow by **1.80 GiB** (`8.37 -> 6.57 GiB`); 1M prefill speed (+3.6% Fast / +0.6% Exact) is within run-to-run noise.

## Switches kept (the tested setup)

These are set in `config-template-256k-bf16.json`:

| Switch | Value |
|---|---|
| `STRATA_HC_Q8` | `0` (full-precision BF16 hyper-connection link) |
| `STRATA_XTX_FUSE` | `169225858` with MTP (the template's default drafter), `169225346` with DFlash2 |
| `STRATA_VERIFY_FLUSH_US` | `100` |
| `STRATA_VERIFY_DEVICE_HITS` | `1` |
| `STRATA_FUSE_CONVAB` | `1` |
| `STRATA_GU_NT512_IQ4` | `1` |
| `--max-context` | `262144` |
| `--kv-resident` | `32768` |
| `--kv` | `int8` |
| `--pcie-frac` | `0` (exact mode: no dynamic PCIe split) |
| `--adapt-swaps` | `0` (exact mode: no dynamic expert swapping while running) |
| `STRATA_EXPERT_SLOTS_MAX` | `9000` (`8000` above 256K max context; fixed VRAM expert slots across restarts) |
| `STRATA_IQ_MT_MIN` | `1` (exact mode) |
| `STRATA_SPEC_FIXED` | `1` (exact mode: fixed draft step sizing) |
| `STRATA_PREFILL_CPU_SHARE` | `0` (exact mode: keep CPU out of prompt reading) |
| `STRATA_PREFILL_HOST_PLAN` | `0` (exact mode) |
| `STRATA_RDNA_OFF` | `1024` (fixes DFlash2 on-vs-off rounding differences at 0% speed cost; MTP on vs no drafter still differs on some replies) |
| `STRATA_KV_STAGE_FIT` | `1` (KV staging pool sized to the prompt: short prompts read faster; exact in tests at 1M) |
| `STRATA_KV_HOST_DMA` | `1` (KV copies on the DMA engine: prompt reading +2.5-2.8%; exact in tests at 256K-1M) |
| `STRATA_KV_STAGE_ROUND` | `1` (rounds `STRATA_KV_STAGE_FIT` to 4,096-cell buckets; set `"0"` to revert) |
| `STRATA_QSA_ROWS_HIP` | `1` (Wave32 DPP 1M block scorer, +10.7% Exact / +14% Fast at 1M; set `"0"` to revert) |
| `STRATA_KV_HOST_ELASTIC` | `1` (64K slabbed host KV, starts at 0.64 GiB; set `"0"` to revert) |
| `STRATA_KV_HOST_ELASTIC_SHRINK` | `1` (frees slabs above current/parked length on reset; set `"0"` to revert) |
| `STRATA_PLE_ADMIT_KV` | `1` (counts full host KV in startup PLE RAM guard; set `"0"` to revert) |
| `STRATA_UNLOCK_TRIM` | `1` (lowers Windows working set floor before second `VirtualUnlock`; set `"0"` to revert) |
| `STRATA_KV_PREFETCH` | `1` (existing upstream Strata flag: async KV prefetch; set `"0"` to revert) |
| `STRATA_PF_HC_REGION` | `1` (existing upstream Strata flag: shares HC scratch with attn/MoE union, -1.55 GiB borrow; set `"0"` to revert) |
| `STRATA_EMB_REUSE_ACCOUNT` | `1` (existing upstream Strata flag: stops double-counting aliased `bo`, -256 MiB borrow; set `"0"` to revert) |

These are on by default for a discrete RDNA3 card, with no setting needed: `STRATA_SELECT_TWO_PASS`,
`STRATA_TOPK_SAMPLE` and `STRATA_SELECT_LONG`. The engine log line `exact speed switches on by default` shows them.

## Switches and ideas dropped

| Tried | Speed | Why dropped |
|---|---|---|
| hipBLASLt GEMM table tuned for this model | 250K prompt 8.3% faster | Not bit-exact: KL up to 0.089, some long replies changed. No tuned kernel gives the same bits as the default. |
| rocBLAS alternative kernels | - | Only one faster bit-identical kernel, for one small shape. No real gain. |
| All BF16 GEMMs on WMMA (`STRATA_WMMA_GEMM=1`) | Prompt reading about 7% faster | KL 0.080 at 25K. |
| Router on WMMA (`STRATA_ROUTER_WMMA=1`) | 1.0-1.3% faster | KL 0.0078 at 25K. |
| Half-work QSA scorer (3 of 6 products, no bound) | Faster select | KL 0.033 at 25K. Replaced by the exact two-pass scorer (part 6). |
| Lower `--kv-resident` (16384, 8192) | About 150 more experts in VRAM | Decode slower (1-token window 9.4 to 9.8-11.2 ms). Prompt reading unchanged. |
| A cheaper first pass for the scorer | At best 2.6% (250K), 4.7% (500K) | Measured before building. Under the 5% bar, not built. |
| Top-k on the band's short list | Under 1% | Not built. |
| `STRATA_XTX_FUSE` bits 1 and 64, the `HC_REQ8` group | Small | Not bit-exact. |
| One-launch HC kernel | None | Bit-exact but not faster. |
| `STRATA_RDNA_ROWS2` (two rows/wave in `rdna_mmvq.cu`, `stew675` / `llama-cpp-rdna-boosts` idea) | ~0% | Bit-exact, no gain on matched runs; removed. |
| `STRATA_HGL_PERSIST` / `STRATA_VERIFY_HGL_FLUSH` (persistent launch thread + post-launch stream query from Strata `#9144`, `rituos` / `ric20527`) | ~0% (`17.13 → 17.07 ms`) | Bit-exact, negligible gain on this fork (`STRATA_VERIFY_FLUSH_US=100` already covers the WDDM stall); removed. |
| MTP 5-step burst (queue all draft steps at once, trim at the first stop afterwards) | Loss | Measured before building (`STRATA_DRAFT_TIMING=1`, short chat, coding replay, 1M): host gaps between draft steps are only `0.19-0.20 ms` a round, and a burst would spend `0.75-1.07 ms` of GPU on steps the stop rule throws away. Not built. |
| MTP draft-0 wait / `STRATA_MTP_HIP_PRIO` 0 vs 1 | ~0% | The `~0.55 ms` wait before the first draft step is `~0.25 ms` of normal overlap with the async commit plus a `~0.28 ms` fixed first-launch latency (seen on an idle GPU too). `HIP_PRIO` 0 vs 1: `11.35-11.47 ms/window` either way; a sync commit only moves the time (`11.44` vs `11.49`). No code change. |
| INT8 two-pass 1M decode scorer (`STRATA_QSA_I8`, an INT8 copy of the index keys + exact rescore of the blocks near the cut-off) | 6% slower | Bit-exact (32/32 replies, 33/33 logits, 1M reply identical, 0 ids differ over 3,960 checked rows), but Exact Mode 1M A/B/A/B `16.60 / 16.47 -> 17.55 / 17.64 ms/window` (`+1.1 ms`) and `338 MiB` of VRAM (~209 expert slots). The old scorer is only ~1-1.5 ms of a 1M window, so the ceiling was ~1 ms. Removed. |

## How to roll back

- **Switch from Exact Mode to Fast Mode (about the same speed with MTP, slight run-to-run variation):** remove the 7 exact-mode
  repeatability settings (`--pcie-frac 0`, `--adapt-swaps 0`, `STRATA_EXPERT_SLOTS_MAX`, `STRATA_IQ_MT_MIN`,
  `STRATA_SPEC_FIXED`, `STRATA_PREFILL_CPU_SHARE`, `STRATA_PREFILL_HOST_PLAN`) from `config-template-256k-bf16.json`
  and restart the server.
- **One new speedup, no rebuild:** set it to `"0"` in the config's `"env"`, for example
  `"STRATA_SELECT_TWO_PASS": "0"`, `"STRATA_TOPK_SAMPLE": "0"` or `"STRATA_SELECT_LONG": "0"`. Then restart the
  server.
- **All of the card's exact defaults:** `"STRATA_GFX11_DEFAULTS": "0"`.
- **The decode kernels:** remove `STRATA_XTX_FUSE`, `STRATA_VERIFY_DEVICE_HITS`, `STRATA_GU_NT512_IQ4` and
  `STRATA_VERIFY_FLUSH_US` from the config. They are opt-in.
- **The whole fork:** go back to plain Carnelian, then rebuild and copy the engine (`WINDOWS_GUIDE.md`, steps 4
  and 5):

  ```powershell
  git checkout b6f15be
  ```

  `git checkout windows-7900xtx` brings the fork back.
