# Kernels and changes

This fork builds on Carnelian `b6f15be` (branch `windows-7900xtx`). The changes hold the 8 parts
below.

**The rule for every change:** the output must be bit-for-bit the same as without it. A change that was faster but
not exact was dropped, even when the error was tiny.

## The 8 parts of this fork

### 1. Windows build options: KV_FP8, STRATA_HIP_EXTRA_FLAGS and STRATA_VS

Build options only. Nothing changes at run time.

- **`STRATA_KV_FP8`:** now a CMake option (default ON, as before). The 7900 XTX build sets it OFF, which leaves out the
  `--kv fp8` kernels it never uses.
- **`STRATA_HIP_EXTRA_FLAGS`:** `build_windows.bat` adds these flags to the HIP compiler. This build uses
  `-DSTRATA_HIP_EXP_LAYOUTS -DSTRATA_HIP_MMVQ_IL`.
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
  DFlash2 on gives the exact same replies as DFlash2 off (`20 / 20`) at 0% speed cost. MTP on vs no drafter is not word-for-word equal (`143 / 160` short replies match); with MTP on, replies still repeat exactly, run after run and after a restart.
- **Exact-mode repeatability defaults (`config-template-256k-bf16.json`):** `--pcie-frac 0`, `--adapt-swaps 0`,
  `STRATA_EXPERT_SLOTS_MAX=9000` (`8000` above 256K max context), `STRATA_IQ_MT_MIN=1`, `STRATA_SPEC_FIXED=1`,
  `STRATA_PREFILL_CPU_SHARE=0`, and `STRATA_PREFILL_HOST_PLAN=0` keep floating-point reduction order fixed across
  runs and restarts (`160 / 160` short replies and identical replies after restarts at `250K`, `500K`, and `1M` / `987K`;
  with DFlash2 on 2026-12-14 and again with MTP on 2026-12-19).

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

## How to roll back

- **Switch from Exact Mode to Fast Mode (~26% faster writing, slight run-to-run variation):** remove the 7 exact-mode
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
