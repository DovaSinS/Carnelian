<p align="center">
  <img src="docs/assets/windows-7900xtx-hero.svg" alt="Carnelian Windows RX 7900 XTX Kit" width="100%" />
</p>

<p align="center">
  <a href="#-exact-vs-fast-mode"><b>Exact vs. Fast</b></a> ·
  <a href="#-engine-comparison"><b>Engines</b></a> ·
  <a href="#-benchmarks"><b>Benchmarks</b></a> ·
  <a href="#-accuracy-exact-mode"><b>Accuracy</b></a> ·
  <a href="#-quick-start"><b>Quick Start</b></a> ·
  <a href="WINDOWS_GUIDE.md"><b>Windows Guide</b></a> ·
  <a href="WINDOWS_AGENT_SETUP.md"><b>Agent Guide</b></a> ·
  <a href="KERNELS_AND_CHANGES.md"><b>Kernels</b></a>
</p>

<p align="center">
  Windows 10/11 bit-exact fork of <a href="https://github.com/android-imdad/Carnelian">Carnelian</a> (<a href="https://github.com/Niko1221/Strata">Strata</a>) for a single <b>AMD RX 7900 XTX (24 GB)</b> running <b>Qwen4-35B-A3B (UD-IQ4_XS)</b> up to <b>1M context</b>, with the <b>MTP drafter by default</b> and an optional fast mode.<br/>
  Built on Carnelian <code>b6f15be</code> · Shared upstream in <a href="https://github.com/android-imdad/Carnelian/issues/10"><b>Carnelian Issue #10</b></a>.
</p>

- **Other AMD GPUs (WDDM fix):** Tuned for `gfx1100` (RX 7900 XTX), **but the same Windows WDDM stall-fix trick** (fused launches, GPU-side hits, `FLUSH_US=100`) may be adaptable to other AMD / RDNA cards to cut driver overhead — see [`WINDOWS_WDDM_NOTES.md`](WINDOWS_WDDM_NOTES.md) *(untested on other cards — forks & tests welcome)*.
- **Why 20-pass medians instead of peak bursts:** Single runs peaked at **498.1 tok/s** (DFlash2 JSON), **408.3 tok/s** (greedy chat/code), and **376.5 tok/s** (MTP 5); we lead with 20-pass [BetterBench 0.6.1](https://github.com/GGZ14/BetterBench) medians for honest everyday numbers.
- **Experimental sandbox (use at your own risk):** Shared as-is from one Windows 10 PC, built & tested with **Claude Code** & **Antigravity**. "Bit-exact" reflects automated tests on this PC, not a universal guarantee.

---

## ⚖️ Exact vs. Fast Mode

<p align="center">
  <img src="docs/assets/windows-7900xtx-exact-vs-fast.svg" alt="Exact Mode vs Fast Mode with MTP: 238.8 tok/s default with 160/160 restart parity up to 1M vs 301.4 tok/s optional Fast Mode" width="100%" />
</p>

<details>
<summary><b>📊 Exact vs. Fast table &amp; plain-English explanation (speed vs. exactness)</b></summary>

**Update (2026-12-14):** Earlier accuracy checks ran with the audit tool's repeat switches turned on, while the template left them off. A new 20-repeat & restart benchmark showed that without them, the exact same prompt can flip a few words between runs or after a restart — especially at `1M` max context. The template is now **bit-exact by default**, with **Fast Mode optional**.

**Update (2026-12-19):** The template now uses the **MTP drafter** instead of DFlash2, because it writes faster in real coding work (see [Benchmarks](#-benchmarks)). The table below is re-measured with MTP.

| MTP on · greedy · 1M max-ctx cap | Exact Mode *(default)* | Fast Mode *(optional)* |
| :--- | :---: | :---: |
| **Short-chat writing** *(20-pass median / BB score)* | **238.8 tok/s** *(224.5)* | **301.4 tok/s** *(282.7)* · ~26% faster |
| **First token** | 284 ms | **160 ms** |
| **Filled-prompt writing** *(250K / 500K / 1M)* | **160–164 / 139–141 / 128 tok/s** | not tested |
| **Same reply after a restart** *(160 replies)* | **160 / 160** | 36 / 160 |
| **Same reply, 20 repeats in one run** | **20 / 20** | every repeat differed |
| **Same reply after a restart** *(250K / 500K / 1M)* | ✅ / ✅ / ✅ | not tested |

*Speeds measured 2026-12-19 with enough free RAM (see Memory Footprint below). A first fast run that morning, while the PC was short on free RAM, gave 175 tok/s; the rerun with RAM free gave 301.4, and a quick 3-pass check agreed (300.4). The fast restart cell compares those two fast runs.*

*With DFlash2 instead (2026-12-14): 244.6 tok/s exact / 321.5 fast on the same short chats, 146 / 127 / 114–118 tok/s at 250K / 500K / 1M, and the same 160 / 160 restart result. DFlash2 is quicker on these short chats; MTP writes faster on long prompts and in real coding work.*

**Speed vs. exactness — what you actually gain or lose:**
- **Why Fast Mode is ~26% faster:** It packs as many experts into free VRAM as fit at that moment, dynamically swaps hot experts in and out, and lets the CPU help read prompts. That changes floating-point addition order slightly from run to run, so a near-tie word can flip. **Model intelligence is the same** for everyday chat and coding — it just isn't word-for-word identical across restarts.
- **Why Exact Mode (default) is ~21% slower:** It locks VRAM expert slots to a fixed count (`9,000`, or `8,000` above 256K max context) and turns off dynamic expert swapping and CPU prompt sharing so the math runs in the exact same order every time — giving **100% identical replies** even across restarts up to **1M (`987K`)** context.

</details>

<details>
<summary><b>⚙️ The 7 Exact Mode switches &amp; how to toggle Fast Mode</b></summary>

- **The 7 Exact Mode switches (enabled in `config-template-256k-bf16.json` by default):**
  - `args`: `"--pcie-frac", "0", "--adapt-swaps", "0"`
  - `env`: `"STRATA_EXPERT_SLOTS_MAX": "9000"` (`"8000"` above 256K max context), `"STRATA_IQ_MT_MIN": "1"`, `"STRATA_SPEC_FIXED": "1"`, `"STRATA_PREFILL_CPU_SHARE": "0"`, `"STRATA_PREFILL_HOST_PLAN": "0"`
  - Plus `"STRATA_RDNA_OFF": "1024"` so DFlash2 on matches DFlash2 off (`20 / 20`) at 0% speed cost.
  - MTP on vs no drafter is **not** word-for-word equal: `143 / 160` short replies match. With MTP on, every reply still repeats exactly, run after run and after a restart.
- **To switch to Fast Mode (~26% faster writing):** remove those 7 exact-mode settings from `args` and `env` (keep `STRATA_RDNA_OFF=1024`).
- **Why all 7?** A quick test showed `--adapt-swaps 0` and `STRATA_PREFILL_CPU_SHARE=0` alone fix short-chat repeats (`20 / 20`), but long reads at 250K–1M still diverged after a restart until all 7 were enabled.

</details>

---

## 🔁 Engine Comparison

<p align="center">
  <img src="docs/assets/windows-7900xtx-engines-128k.svg" alt="Local 128K Engine Check: This fork 179.6 tok/s vs 6 other Windows engines" width="100%" />
</p>

<details>
<summary><b>📊 Full 128K engine check table (BetterBench score, first token, 2K / 25K / 89K reads)</b></summary>

A quick one-PC test, not a full shoot-out. The AI found and set up the engines it could run on Windows on this PC and ran each with its default settings: **128K max context, no drafter, thinking off, greedy, BetterBench 0.6.1 decode, 20 passes**. With only one PC and limited time I couldn't tune the others or try my tweaks on them, so these are not their best results. Linux-only engines (`vLLM`, `SGLang`) were not tested.

| Engine | tok/s (median) | BetterBench score | First token | Prompt read 2K / 25K / 89K (tok/s) | Same reply, 20 repeats |
| :--- | ---: | ---: | ---: | ---: | :---: |
| **This fork (no drafter)¹** | **179.6** | **182.8** | **137 ms** | **5,249 / 6,735 / 6,843** | **20 / 20** |
| routhjim Strata fork | 132.7 | 134.1 | 546 ms | 1,514 / 2,887 / 3,154 | 10 / 20 |
| Strata 0.2 | 128.7 | 129.8 | 545 ms | 1,558 / 3,196 / 3,171 | 11 / 20 |
| llama.cpp HIP (b13171) | 103.7 | 104.2 | 192 ms | 541 / 514 / 396 | 20 / 20 |
| KoboldCpp 1.126.2 (Vulkan) | 84.9 | 84.9 | 1,380 ms | 818 / 1,803 / 1,045 | 20 / 20 |
| Lemonade 2026.50.10 | 74.1 | 71.5 | 370 ms | 886 / 777 / 435 | 15 / 20 |
| llama.cpp Vulkan (b13171) | 46.3 | 46.4 | 366 ms | 443 / 455 / 53 | 7 / 20 |

*¹ With `--adapt-swaps 0` and `STRATA_PREFILL_CPU_SHARE=0`; full exact mode was not run at these settings. With a drafter on (MTP or DFlash2), this fork is much faster again (see Benchmarks below). LM Studio and Ollama were set up but not finished.*

</details>

---

## ⚡ Benchmarks

<p align="center">
  <img src="docs/assets/windows-7900xtx-benchmarks-summary.svg" alt="Fast Mode Benchmarks: BetterBench 0.6.1 (286.3 DFlash2 / 270.8 MTP 5) and Short to 500K Long-Context Sweep" width="100%" />
</p>

#### 🛠️ Why MTP is the default: real coding work

A recorded 8-request Claude Code session (tools and all; for the bigger sizes, the same session with more source code in front), replayed at temp `0` with the prompt cache on, Fast Mode, `1M` max context. Writing speed over all requests:

| Prompt size | MTP 5 *(default)* | DFlash2 Q8 | MTP gain |
| :--- | ---: | ---: | ---: |
| ~20K | **285.1** | 244.6 | +17% |
| ~64K | **262.9** | 240.6 | +9% |
| ~128K | **263.0** | 236.7 | +11% |
| ~256K | **247.3** | 223.2 | +11% |
| ~475K | **213.6** / **214.0** | — | — |
| ~960K | **183.2** / **172.5** | — | — |

*Measured 2026-12-17/18, one run per size (two MTP runs at ~475K / ~960K; DFlash2 was not run at those sizes). DFlash2 still wins short plain chats by about 5%. MTP reads prompts slower: 2–3% in a same-build test, and 6–14% at 25K–89K in the 2026-12-19 MTP runs vs the 2026-12-14 DFlash2 runs (different builds).*

<details>
<summary><b>📊 Raw benchmark tables (BetterBench 8-category, 2K–64K prefill &amp; Short–500K sweep)</b></summary>

#### BetterBench 0.6.1 (temp `0.7`, top-p `0.95`, top-k `20`, cold cache, 20 passes/category)

| Category | DFlash2 Q8 (tok/s) | MTP 5 (tok/s) | DFlash2 TTFT / p99 | MTP 5 TTFT / p99 |
| :--- | ---: | ---: | ---: | ---: |
| **json** | **413.6** | 331.2 | 163 ms / 12.2 ms | 150 ms / 10.9 ms |
| **math** | **362.0** | 309.4 | 158 ms / 12.2 ms | 149 ms / 10.9 ms |
| **file_edit** | **325.2** | 323.5 | 165 ms / 13.3 ms | 153 ms / 13.7 ms |
| **code** | **313.6** | 284.8 | 161 ms / 12.4 ms | 152 ms / 10.8 ms |
| **chat** | **290.0** | 280.1 | 162 ms / 12.4 ms | 154 ms / 12.3 ms |
| **summarization** | **263.9** | 260.7 | 168 ms / 12.2 ms | 157 ms / 10.7 ms |
| **reasoning** | 222.5 | **245.6** | 163 ms / 12.1 ms | 160 ms / 10.7 ms |
| **prose** | 178.9 | **187.3** | 162 ms / 11.9 ms | 154 ms / 10.5 ms |
| **Weighted Median** | **286.3** | **270.8** | **163 ms / 12.3 ms** | **154 ms / 11.0 ms** |

*Category weights: code 0.30, reasoning 0.20, prose 0.15, json 0.15, file_edit 0.10, summarization 0.10.*

*Re-run 2026-12-19 on this build (same settings, `256K` max context, Fast Mode): MTP **274.8 tok/s** median (score `262.6`, first token `221 ms`). The 2026-12-14 DFlash2 run at the same settings gave `275.7` (score `264.3`): about even.*

#### Cold Prompt Reading Sweep (2K – 64K)

| Target Depth | Prompt Tokens (med) | Prefill Median (tok/s) | TTFT p50 |
| :---: | ---: | ---: | ---: |
| ~2K | 1,531 | **4,020.9** | 378.7 ms |
| ~8K | 5,932 | **6,279.8** | 946.7 ms |
| ~16K | 11,820 | **6,567.0** | 1,802.0 ms |
| ~32K | 23,624 | **6,595.0** | 3,591.6 ms |
| ~64K | 47,064 | **6,710.2** | 7,024.0 ms |

#### Long-Context Sweep (Short to 500K)

*Each reply column tests one mode: **With DFlash2** (DFlash2 on), **With MTP 5** (MTP 5 on, `STRATA_XTX_FUSE=169225858`), or **Plain — Both Off** (no drafter).*

| Length | Max Ctx | Prompt Read (tok/s) | With DFlash2 (tok/s) | With MTP 5\* (tok/s) | Plain — Both Off (tok/s) |
| :--- | :---: | ---: | ---: | ---: | ---: |
| **Short** | 256K | — | **354** *(304–397)* | **330** *(318–335)* | **166** *(155–173)* |
| **25K** | 256K | **6,985** *(3.6 s)* | **211** *(207–216)* | **231–234** | **134** *(133–135)* |
| **89K** | 256K | **7,139** *(12.5 s)* | **198** *(176–220)* | **197–200** | **144** |
| **250K** | 256K | **6,538** *(38.1 s)* | **163** *(158–168)* | **184** *(170–197)* | **134** |
| **500K** | 512K | **5,709** *(87.4 s)* | **147** *(143–150)* | **160** *(141–179)* | **117** |

*\* Short/25K/89K MTP 5 from earlier pass; 250K/500K live. Not directly comparable with Carnelian's Linux table (different quant `UD-IQ4_XS` vs `IQ3_S`, different prompts, OC/water-cooled GPU — stock cards will sit slightly lower — full BF16, and `STRATA_GDN_CHUNKED=1`). No Linux run was made on this PC.*

</details>

<details>
<summary><b>🖥️ Test PC specs, OC/cooling tuning &amp; VRAM / RAM footprint</b></summary>

#### Hardware & Tuning
| Component | Spec |
| :--- | :--- |
| **OS** | Windows 10 (Build 19045) |
| **CPU** | AMD Ryzen 7 9800X3D (8C/16T, **-10 Curve Optimizer**) |
| **RAM** | 64 GB DDR5 (2×32 GB) @ 6000 MT/s |
| **GPU** | AMD Radeon RX 7900 XTX 24 GB (`gfx1100`, AMD driver `32.0.32029.2010`) |
| **GPU Tuning (OC/UV)** | Core target **3100 MHz** (~**3047 MHz** avg max), **1130 mV** UV, **VRAM 2700 MHz Fast Timing**, **+15% power limit** (**430 W** max). Looking into a software voltage-reporting mod (TBA — **not used** in these tests) |
| **Cooling** | Custom water loop (~30 °C avg water temp) |
| **Model & Drafter** | Qwen4-35B-A3B `UD-IQ4_XS` + MTP 5 *(default)* or DFlash2 Q8 |
| **Precision & KV** | Full-precision BF16 layer link (`STRATA_HC_Q8=0`), `--kv int8`, `--kv-resident 32768` |

#### Memory Footprint
| Context | 8-bit KV in Pinned RAM | Experts in VRAM (with DFlash2) | Experts in VRAM (no drafter) |
| :---: | :---: | :---: | :---: |
| **256K** | 2.58 GiB | 9,594 – 9,922 *(9,000 exact cap)* / 10,240 | 10,135 – 10,240 / 10,240 |
| **512K** | 5.16 GiB | 9,684 *(8,000 exact cap)* / 10,240 | all 10,240 / 10,240 |
| **1M** | 10.31 GiB | 10,076 auto *(8,000 exact cap)* / 10,240 | — |

With MTP instead of DFlash2, `1M` gives 9,958 auto slots *(8,000 exact cap)*.

**Free RAM matters at `1M`:** the engine wants about **48 GiB of free RAM when the server starts** (the `1M` KV, the n-gram table, its RAM copy of the experts, and the 8 GiB `--ram-keep-gib` leaves free); less at the template's `256K`, where the KV is 2.6 GiB instead of 10.3. With less, it reads experts from the model file instead. On this 64 GB PC, 16 GiB already in use by other apps was enough to cause that. In our runs, Exact Mode was 2% slower that way (233.7 vs 238.8 tok/s) and one Fast Mode run was 42% slower (175 vs 301 tok/s; not re-tested). Close big apps first; the engine log says `not enough RAM for the expert arena` when this happens.

Windows automatically keeps **1,280 MiB** of VRAM free so the display driver never pages VRAM. Setting 256K adds zero short-chat slowdown (`368` at 128K vs `366` at 256K).

</details>

---

## 🎯 Accuracy (exact mode)

Every kept speedup passed our automated AI test gate with **zero measured drift** vs turning it off *(measured on this PC — not a personal guarantee across all systems)*:

- ✅ **Logit & kernel parity:** **`0.000 KL`** & `0` max logit diff up to `500K` · **`44 / 44`** greedy replies identical at `256K` & `512K` · **`0 / 2.33M`** QSA queries differed at `250K` · **`43 / 43`** clean-rebuild match
- ✅ **Restart & drafter parity:** **`160 / 160`** short replies and **`250K` / `500K` / `1M`** (`987K`) exact after restart, with DFlash2 (2026-12-14) and again with MTP (2026-12-19) · **`20 / 20`** DFlash2 on = off with `STRATA_RDNA_OFF=1024` (0% speed cost) · MTP on vs no drafter: `143 / 160` (MTP is repeatable, but not equal to no drafter)
- ✅ **Long-context checks:** **Needles PASS** at `24K`, `85K`, `250K`, and `500K` (`7429`) · **`8 / 8`** fact checks
- ✅ **Prompt-reading switches (2026-12-17):** `STRATA_KV_STAGE_FIT=1` on vs off: **byte-identical** replies and first-token logits for 8 prompts from `300` tokens to `500K` (`1M` max context) · `STRATA_KV_HOST_DMA=1` on vs off: **byte-identical** at `256K`, `512K` and `1M` max context · both on vs both off on this build (2026-12-19): **byte-identical** for 14 prompts from `300` tokens to `~1M`, and with the prompt cache on (three-turn chat + shared `24K` prefix)

<details>
<summary><b>🧪 Faster non-exact options tested &amp; dropped (with measured KL drift)</b></summary>

Several options tested **faster** than this exact setup, but were left off or dropped because they pushed outputs off strict bit-exactness:
- `STRATA_HC_Q8=1` (Carnelian's default 8-bit link): slightly faster without drafting; changed `148 / 5,049` (2.9%) top word picks vs BF16 (mean KL `0.0146`, worst `1.40`)
- `HC_REQ8` group (~+4% drafted decode): worst-word KL spike `5.62`
- Tuned `hipBLASLt` GEMM table (**+8.3% 250K prefill**): KL up to `0.089`
- WMMA BF16 GEMMs (**~+7% prefill**): KL `0.080` at 25K · Router WMMA (+1.0–1.3%): KL `0.0078`
- `STRATA_XTX_FUSE` bits `1` and `64`: mean KL `0.043` / `0.038`

See [`KERNELS_AND_CHANGES.md`](KERNELS_AND_CHANGES.md) for the complete list.

</details>

---

## 🧩 What's in This Fork

| Area | What Changed | Effect |
| :--- | :--- | :--- |
| **Decode Kernels** | Fused 7900 XTX launches (`STRATA_XTX_FUSE=169225858` with MTP, `169225346` with DFlash2), device hits, `FLUSH_US=100` ([routhjim `xtx-qwen4`](https://github.com/routhjim/Strata/tree/xtx-qwen4)) | Removes Windows WDDM launch & 2 ms poll stalls |
| **BF16 Layer Link** | In-flight BF16 hyper-connection read (`rdna_gr.cu`, default with `STRATA_HC_Q8=0`) | Faster exact BF16 read with zero 8-bit drift |
| **Long-Context QSA** | Exact two-pass block scorer + split/sample top-k on HIP RDNA3 | 250K prefill `40.2 → 38.1 s` (**-5.3%**), plain decode `+6.0%` |
| **Repeatability Fix** | `STRATA_RDNA_OFF=1024` in `rdna_mmvq.cu` + 7 exact-mode defaults | 100% identical replies across restarts up to `1M` |
| **Prompt Read** | `STRATA_KV_STAGE_FIT=1` (KV staging pool sized to the prompt, not the whole context) + `STRATA_KV_HOST_DMA=1` (KV copies on the DMA engine), both exact in our tests | Stage fit: `300`-token prompts **+23%**, `1.2K` **+29%**, `5K` +4%, `25K`+ +0–2% · DMA: +2.5–2.8% at `25K`–`89K` *(measured at `1M` max context)* |
| **Windows Kit** | [`WINDOWS_GUIDE.md`](WINDOWS_GUIDE.md), [`WINDOWS_AGENT_SETUP.md`](WINDOWS_AGENT_SETUP.md), [`WINDOWS_WDDM_NOTES.md`](WINDOWS_WDDM_NOTES.md), [`check-windows-setup.bat`](check-windows-setup.bat), [`build-windows-template.bat`](build-windows-template.bat), [`config-template-256k-bf16.json`](config-template-256k-bf16.json) | Clean no-admin build, preflight debug check, WDDM notes & local-only (`127.0.0.1`) setup |

Full kernel details, kept/dropped switches, and rollback steps: **[`KERNELS_AND_CHANGES.md`](KERNELS_AND_CHANGES.md)**.

---

## 🚀 Quick Start

**Human guide:** [`WINDOWS_GUIDE.md`](WINDOWS_GUIDE.md) *(includes optional DFlash2 & Fast Mode)* · **AI Agent guide:** [`WINDOWS_AGENT_SETUP.md`](WINDOWS_AGENT_SETUP.md)

```powershell
git clone -b windows-7900xtx https://github.com/DovaSinS/Carnelian.git C:\AI\Carnelian
cd C:\AI\Carnelian
```

*(Optional preflight: double-click [`check-windows-setup.bat`](check-windows-setup.bat) to verify Python, VS 2022, RAM, space-free paths & GPU index.)*

1. **Build:** run [`build-windows-template.bat`](build-windows-template.bat) (space-free path, auto-downloads ROCm wheels, no admin or HIP SDK needed).
2. **Prepare model:** follow Carnelian's [`docs/AGENT_SETUP.md`](docs/AGENT_SETUP.md) (sections 3 & 4).
3. **Run locally:** update paths & GPU index (`0`, or `1` with an enabled Ryzen iGPU) in [`config-template-256k-bf16.json`](config-template-256k-bf16.json) (local-only `127.0.0.1:8080`, Exact Mode on by default) and start the server.

<details>
<summary><b>🤖 Copy-paste prompt for Claude Code / Antigravity / AI coding agents</b></summary>

```text
Follow WINDOWS_AGENT_SETUP.md in this repo to preflight, build, and configure Carnelian on my RX 7900 XTX (Windows, space-free paths, no admin, local 127.0.0.1:8080 only). Ask me before downloading large model weights or changing any paths outside C:\AI\.
```

</details>

---

## 📜 License & Credits

**MIT License** — same as Strata and Carnelian (`Copyright (c) 2026 Niko1221 and the Strata contributors`). Model and drafter weights keep their own licenses.

- **[Strata](https://github.com/Niko1221/Strata)** (Niko1221 & contributors, MIT) · **[Carnelian](https://github.com/android-imdad/Carnelian)** (android-imdad, MIT)
- **[routhjim](https://github.com/routhjim/Strata/tree/xtx-qwen4)** (MIT) — huge thank you for the `xtx-qwen4` fused decode kernels (`STRATA_XTX_FUSE`)
- **[nicejunjie](https://github.com/nicejunjie/Strata-rdna3)** (MIT) · **[llama.cpp / ggml](https://github.com/ggml-org/llama.cpp)** (MIT) · **[RadixArk](https://huggingface.co/RadixArk/Qwen4-35B-A3B-Dflash2)** (Apache-2.0 DFlash2)
- **Qwen** · **Unsloth** · **AMD ROCm** · **[BetterBench](https://github.com/GGZ14/BetterBench)** · **Claude Code & Antigravity** (AI tooling)
