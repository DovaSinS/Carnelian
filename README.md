<p align="center">
  <img src="docs/assets/windows-7900xtx-hero.svg" alt="Carnelian Windows RX 7900 XTX Kit: 238.8 tok/s Short Chat Exact (301.4 Fast Mode), 120.8 tok/s 1M Hard Prompt Exact (156 Fast, 240 Fast coding), 0.64 GiB elastic KV start (grows to 10.3 GiB at 1M, auto-frees), 160/160 exact accuracy with 0.000 KL" width="100%" />
</p>

<p align="center">
  <a href="#-speeds-at-a-glance"><b>Speeds</b></a> ·
  <a href="#-quick-start"><b>Quick Start</b></a> ·
  <a href="#-deep-dives--charts"><b>Deep Dives &amp; Charts</b></a> ·
  <a href="WINDOWS_GUIDE.md"><b>Windows Guide</b></a> ·
  <a href="WINDOWS_AGENT_SETUP.md"><b>Agent Guide</b></a> ·
  <a href="KERNELS_AND_CHANGES.md"><b>Kernels</b></a>
</p>

- **What it is:** Windows 10/11 bit-exact fork of [Carnelian](https://github.com/android-imdad/Carnelian) ([Strata](https://github.com/Niko1221/Strata)) for one **AMD RX 7900 XTX (24 GB)** running **Qwen4-35B-A3B (`UD-IQ4_XS` + BF16 + MTP 5)** up to **1M context**. Built on Carnelian `b6f15be` · Shared upstream in [Carnelian Issue #10](https://github.com/android-imdad/Carnelian/issues/10).
- **What's new (2026-12-21):** **+10–14% faster at 1M** (bit-exact), **elastic KV RAM** (starts at `0.64 GiB`, saves `5–10 GiB` when set to `1M` — default template is `256K` — and frees `9.7 GiB` of slabs / `~7.5 GB` free RAM back to Windows after a 1M chat), and **`1.8 GiB` less VRAM borrowed** during prompt reads.
- **What you need:** Windows 10/11, RX 7900 XTX (24 GB), **64 GB RAM** (close big apps before a full 1M prompt), ~50 GB disk, no admin rights.
- **Honest note:** Shared as-is from one **water-cooled, overclocked** Windows 10 PC (**stock air-cooled cards sit a few % lower**), built & tested with **Claude Code** & **Antigravity**. Other AMD cards can check [`WINDOWS_WDDM_NOTES.md`](WINDOWS_WDDM_NOTES.md) for the Windows driver fix (untested on other cards).

---

## ⚡ Speeds at a Glance

| Chat Length | Exact Mode *(default)* | Fast Mode *(optional)* | Prompt Read |
| :--- | :---: | :---: | :---: |
| **Short chat** *(greedy, 20-pass median)* | **238.8 tok/s** *(284 ms)* | **301.4 tok/s** *(160 ms)* | — |
| **250K filled** *(hard prompt)* | **160–164 tok/s** | **184 tok/s** | **6,538 tok/s** *(38 s)* |
| **500K filled** *(hard prompt)* | **139–141 tok/s** | **160 tok/s** | **5,709 tok/s** *(87 s)* |
| **1M filled** *(hard prompt)* | **120.8 tok/s** *(64-tok prompt, +10.7% vs 108 off)* | **153–156 tok/s** *(+14% step)* | **4,320 tok/s** *(~228 s)* |
| **~960K real coding** *(1 run)* | not tested | **239.6 tok/s** *(~217 fair)* | **4,322 tok/s** |

**Exact Mode (default)** gives 100% identical replies every run and after restarts up to 1M (`0.000 KL`). **Fast Mode (optional)** is ~26% faster with the same smarts — just tiny near-tie word variation between runs. *(Real coding prompts write faster than hard prompts because MTP guesses more words right.)*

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
3. **Run locally:** update paths & GPU index (`0`, or `1` with an enabled Ryzen iGPU) in [`config-template-256k-bf16.json`](config-template-256k-bf16.json) (local-only `127.0.0.1:8080`, Exact Mode, defaults to `256K` — set `--max-context 1048576` + `STRATA_EXPERT_SLOTS_MAX=8000` for `1M`) and start the server.

<details>
<summary><b>🤖 Copy-paste prompt for Claude Code / Antigravity / AI coding agents</b></summary>

```text
Follow WINDOWS_AGENT_SETUP.md in this repo to preflight, build, and configure Carnelian on my RX 7900 XTX (Windows, space-free paths, no admin, local 127.0.0.1:8080 only). Ask me before downloading large model weights or changing any paths outside C:\AI\.
```

</details>

---

## 📂 Deep Dives & Charts

<details>
<summary><b>⚖️ Exact vs. Fast Mode — chart, full comparison &amp; how to switch</b></summary>

<p align="center">
  <img src="docs/assets/windows-7900xtx-exact-vs-fast.svg" alt="Exact Mode vs Fast Mode (2026-12-21): Exact default 238.8 tok/s short, 160/160 restart parity, 120.8 tok/s at 1M (19.1 to 17.3 ms, +10.7%) vs Fast optional 301.4 tok/s short (+26%), 1M hard 153-156 tok/s (+14%), ~960K code 239.6 tok/s (~217 fair, 1 run)" width="100%" />
</p>

| MTP on · greedy · 1M max-ctx cap | Exact Mode *(default)* | Fast Mode *(optional)* |
| :--- | :---: | :---: |
| **Short-chat writing** *(20-pass median / BB score)* | **238.8 tok/s** *(224.5)* | **301.4 tok/s** *(282.7)* · ~26% faster |
| **First token** | 284 ms | **160 ms** |
| **Filled-prompt writing** *(250K / 500K / 1M)* | **160–164 / 139–141 / 120.8 tok/s** *(1M: 19.14 → 17.29 ms, +10.7%)* | **153–156 tok/s @ 1M** *(15.13 → 13.27 ms, +14%)* · **~217–240 @ ~960K code** |
| **Same reply after a restart** *(160 replies)* | **160 / 160** | 36 / 160 |
| **Same reply, 20 repeats in one run** | **20 / 20** | every repeat differed |
| **Same reply after a restart** *(250K / 500K / 1M)* | ✅ / ✅ / ✅ | not tested |

*With DFlash2 instead (2026-12-14): 244.6 tok/s exact / 321.5 fast on short chats, 146 / 127 / 114–118 tok/s at 250K / 500K / 1M, and the same 160 / 160 restart result.*

**The 7 Exact Mode switches (remove them from `config-template-256k-bf16.json` for Fast Mode, keep `STRATA_RDNA_OFF=1024`):**
- `args`: `"--pcie-frac", "0", "--adapt-swaps", "0"`
- `env`: `"STRATA_EXPERT_SLOTS_MAX": "9000"` (`"8000"` above 256K max context), `"STRATA_IQ_MT_MIN": "1"`, `"STRATA_SPEC_FIXED": "1"`, `"STRATA_PREFILL_CPU_SHARE": "0"`, `"STRATA_PREFILL_HOST_PLAN": "0"`

</details>

<details>
<summary><b>📊 Full Benchmarks — BetterBench 0.6.1, coding replay &amp; sweeps</b></summary>

<p align="center">
  <img src="docs/assets/windows-7900xtx-benchmarks-summary.svg" alt="Fast Mode Benchmarks: BetterBench 0.6.1 (286.3 DFlash2 / 270.8 MTP 5), ~960K real coding 239.6 tok/s (~217 fair, 15.4 ms/win), and Short to 1M Long-Context Sweep (153-156 tok/s at 1M hard test)" width="100%" />
</p>

*We lead with 20-pass BetterBench medians instead of peak bursts (single bursts peaked at **498.1 tok/s** DFlash2 JSON, **408.3 tok/s** greedy chat/code, and **376.5 tok/s** MTP 5).*

#### Real Coding Replay — 2026-12-17/18 Baseline (8-request Claude Code session, temp `0`, Fast Mode, `1M` max context)

| Prompt size | MTP 5 *(default)* | DFlash2 Q8 | MTP gain |
| :--- | ---: | ---: | ---: |
| ~20K | **285.1** | 244.6 | +17% |
| ~64K | **262.9** | 240.6 | +9% |
| ~128K | **263.0** | 236.7 | +11% |
| ~256K | **247.3** | 223.2 | +11% |
| ~475K | **213.6** / **214.0** | — | — |

#### 2026-12-21 `~960K` Real Coding Replay — New 1M Scorer ON vs OFF (same build, 1 run per arm)

| Setting | Step Time (ms/win) | Writing Speed | Prompt Read |
| :--- | :---: | :---: | :---: |
| **OFF** *(baseline, full RAM expert arena)* | 17.61 ms | 190.4 tok/s | 4,351 tok/s |
| **ALL-ON** *(new 1M scorer, full RAM expert arena)* | **15.43 ms** *(-12.4% / +14.1% faster)* | **239.6 tok/s** *(~217 fair)* | 4,322 tok/s |

*All 8 requests were faster per window with ALL-ON. Part of the `190.4 → 239.6 tok/s` jump comes from Fast Mode acceptance variance (kept separate from the older `2026-12-17/18` table above so `239.6` is not misread against `~475K: 214.0`).*

#### BetterBench 0.6.1 (temp `0.7`, top-p `0.95`, top-k `20`, cold cache, 20 passes/category)

*(`temp 0.7` scores lower than greedy `301.4` because random sampling accepts fewer draft guesses.)*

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

*Category weights: code 0.30, reasoning 0.20, prose 0.15, json 0.15, file_edit 0.10, summarization 0.10. Re-run 2026-12-19 (`256K` max context, Fast Mode): MTP **274.8 tok/s** median vs DFlash2 `275.7` (about even).*

#### Cold Prompt Reading Sweep (2K – 64K)

| Target Depth | Prompt Tokens (med) | Prefill Median (tok/s) | TTFT p50 |
| :---: | ---: | ---: | ---: |
| ~2K | 1,531 | **4,020.9** | 378.7 ms |
| ~8K | 5,932 | **6,279.8** | 946.7 ms |
| ~16K | 11,820 | **6,567.0** | 1,802.0 ms |
| ~32K | 23,624 | **6,595.0** | 3,591.6 ms |
| ~64K | 47,064 | **6,710.2** | 7,024.0 ms |

#### Hard-Prompt Long-Context Sweep (Short to 1M)

| Length | Max Ctx | Prompt Read (tok/s) | With DFlash2 (tok/s) | With MTP 5\* (tok/s) | Plain — Both Off (tok/s) |
| :--- | :---: | ---: | ---: | ---: | ---: |
| **Short** *(single-prompt sweep)* | 256K | — | **354** *(304–397)* | **330** *(318–335)* | **166** *(155–173)* |
| **25K** | 256K | **6,985** *(3.6 s)* | **211** *(207–216)* | **231–234** | **134** *(133–135)* |
| **89K** | 256K | **7,139** *(12.5 s)* | **198** *(176–220)* | **197–200** | **144** |
| **250K** | 256K | **6,538** *(38.1 s)* | **163** *(158–168)* | **184** *(170–197)* | **134** |
| **500K** | 512K | **5,709** *(87.4 s)* | **147** *(143–150)* | **160** *(141–179)* | **117** |
| **1M** *(2026-12-21)* | 1M | **4,320** *(~228 s)* | — | **153–156** *(13.3 ms/win)* | — |

*\* `Short` (`330`) is a single-prompt sweep, not the 20-pass greedy `301.4` or `temp 0.7` `270.8` BetterBench medians. `Short/25K/89K` MTP 5 from earlier pass; `250K/500K` live; `1M` hard prompt measured `2026-12-21` in Fast Mode (`15.13 → 13.27 ms/win`, 1 run per arm). Not directly comparable with Carnelian's Linux table (`UD-IQ4_XS` vs `IQ3_S`, OC/water-cooled GPU, full BF16, `STRATA_GDN_CHUNKED=1`).*

</details>

<details>
<summary><b>🖥️ Test PC Specs, Cooling/OC, VRAM &amp; Elastic 1M RAM</b></summary>

| Component | Spec |
| :--- | :--- |
| **OS** | Windows 10 (Build 19045) |
| **CPU** | AMD Ryzen 7 9800X3D (8C/16T, **-10 Curve Optimizer**) |
| **RAM** | 64 GB DDR5 (2×32 GB) @ 6000 MT/s |
| **GPU** | AMD Radeon RX 7900 XTX 24 GB (`gfx1100`, AMD driver `32.0.32029.2010`) |
| **GPU Tuning (OC/UV)** | Core target **3100 MHz** (~**3047 MHz** avg max), **1130 mV** UV, **VRAM 2700 MHz Fast Timing**, **+15% power limit** (**430 W** max). No voltage-reporting mod used |
| **Cooling** | Custom water loop (~30 °C avg water temp) |
| **Model & Drafter** | Qwen4-35B-A3B `UD-IQ4_XS` + MTP 5 *(default)* or DFlash2 Q8 |
| **Precision & KV** | Full-precision BF16 layer link (`STRATA_HC_Q8=0`), `--kv int8`, `--kv-resident 32768` |

| Context | 8-bit KV in Pinned RAM | Experts in VRAM (with DFlash2) | Experts in VRAM (no drafter) |
| :---: | :---: | :---: | :---: |
| **256K** *(template default)* | 0.64 → 2.58 GiB *(elastic)* | 9,594 – 9,922 *(9,000 exact cap)* / 10,240 | 10,135 – 10,240 / 10,240 |
| **512K** | 0.64 → 5.16 GiB *(elastic)* | 9,684 *(8,000 exact cap)* / 10,240 | all 10,240 / 10,240 |
| **1M** | 0.64 → 10.31 GiB *(elastic)* | 10,076 auto *(8,000 exact cap)* / 10,240 | — |

With MTP instead of DFlash2, `1M` gives 9,958 auto slots *(8,000 exact cap)*.

**Free RAM matters at `1M`:** with `STRATA_KV_HOST_ELASTIC=1` + `STRATA_KV_HOST_ELASTIC_SHRINK=1`, all three context sizes (`256K` / `512K` / `1M`) start at **0.64 GiB**. At `1M`, that saves **5–10 GiB** on shorter chats, grows in 64K slabs up to **10.31 GiB** at peak 1M, and frees **9.67 GiB** of slabs (**~7.5 GB** free RAM back to Windows) on the next short prompt. Peak 1M still uses all **10.31 GiB**, so the engine wants about **48 GiB free RAM at startup** — close big background apps on a 64 GB PC before a full 1M run. `STRATA_PLE_ADMIT_KV=1`, `STRATA_UNLOCK_TRIM=1`, and elastic startup headroom kept free RAM above 8 GiB (`8.2–13.6 GiB` min free in tests); the low-RAM fallback path with elastic KV is compiled and code-checked, though not triggered on this 64 GB PC because enough RAM was free. Windows automatically reserves **1,280 MiB** of VRAM for the display driver.

</details>

<details>
<summary><b>🎯 Accuracy Log, Dropped Options &amp; What Changed in This Fork</b></summary>

Every kept speedup passed automated exactness tests on this PC with **zero measured drift** vs turning it off *(not a universal guarantee across all systems)*:

- ✅ **Logit & kernel parity:** **`0.000 KL`** & `0` max logit diff up to `500K` · **`44 / 44`** greedy replies identical at `256K` & `512K` · **`0 / 2.33M`** QSA queries differed at `250K` · **`43 / 43`** clean-rebuild match
- ✅ **Restart & drafter parity:** **`160 / 160`** short replies and **`250K` / `500K` / `1M`** (`987K`) exact after restart (DFlash2 2026-12-14 & MTP 2026-12-19) · **`20 / 20`** DFlash2 on = off with `STRATA_RDNA_OFF=1024` · MTP on vs no drafter: `143 / 160` (repeatable with MTP on)
- ✅ **Long-context checks:** **Needles PASS** at `24K`, `85K`, `250K`, and `500K` (`7429`) · **`8 / 8`** fact checks
- ✅ **Prompt-reading switches (2026-12-17 / 12-19):** `STRATA_KV_STAGE_FIT=1` + `STRATA_KV_HOST_DMA=1` **byte-identical** for 14 prompts from `300` tokens to `~1M`, and with prompt cache on
- ✅ **1M scorer, elastic KV & prefill switches (2026-12-21):** `STRATA_QSA_ROWS_HIP=1`, elastic host KV grow/shrink, Windows RAM fixes, and upstream `STRATA_KV_PREFETCH`, `STRATA_PF_HC_REGION`, `STRATA_EMB_REUSE_ACCOUNT` passed **32 / 32** short-to-89K replies, **33 / 33** first-token logit dumps, and full **1M (`987K`)** replies + logits byte-identical vs OFF

**Faster non-exact options dropped:** `STRATA_HC_Q8=1` (2.9% top-word flips, worst KL `1.40`) · `HC_REQ8` (KL `5.62`) · tuned `hipBLASLt` (+8.3% prefill, KL `0.089`) · WMMA BF16 GEMMs (+7%, KL `0.080`) · Router WMMA (+1.0–1.3%, KL `0.0078`) · `STRATA_XTX_FUSE` bits `1` & `64` (KL `0.043` / `0.038`).

| Area | What Changed | Effect |
| :--- | :--- | :--- |
| **Decode Kernels** | Fused 7900 XTX launches (`STRATA_XTX_FUSE=169225858` MTP / `169225346` DFlash2), device hits, `FLUSH_US=100` ([routhjim `xtx-qwen4`](https://github.com/routhjim/Strata/tree/xtx-qwen4)) | Removes Windows WDDM launch & 2 ms poll stalls |
| **BF16 Layer Link** | In-flight BF16 hyper-connection read (`rdna_gr.cu`, `STRATA_HC_Q8=0`) | Faster exact BF16 read with zero 8-bit drift |
| **Long-Context QSA** | Exact two-pass block scorer + split/sample top-k on HIP RDNA3 | 250K prefill `40.2 → 38.1 s` (**-5.3%**), plain decode `+6.0%` |
| **Repeatability Fix** | `STRATA_RDNA_OFF=1024` + 7 exact-mode defaults | 100% identical replies across restarts up to `1M` |
| **Prompt Read** | `STRATA_KV_STAGE_FIT=1` + `STRATA_KV_HOST_DMA=1` | Stage fit: short prompts **+23–29%** · DMA: +2.5–2.8% at `25K–89K` |
| **1M Decode Scorer** | `STRATA_QSA_ROWS_HIP=1` (Wave32 DPP single-pass 1–8 query scorer, 0 spills) | Exact 1M `19.14 → 17.29 ms` (**+10.7%**); Fast 1M `15.13 → 13.27 ms` (**+14%**); ~960K code `17.61 → 15.43 ms` |
| **Elastic 1M KV & RAM Fixes** | `STRATA_KV_HOST_ELASTIC=1`, `STRATA_KV_HOST_ELASTIC_SHRINK=1`, `STRATA_PLE_ADMIT_KV=1`, `STRATA_UNLOCK_TRIM=1`, `STRATA_KV_STAGE_ROUND=1` + upstream `STRATA_KV_PREFETCH=1`, `STRATA_PF_HC_REGION=1`, `STRATA_EMB_REUSE_ACCOUNT=1` | Starts at `0.64 GiB` KV RAM (saves 5–10 GiB below 1M), frees `9.67 GiB` of slabs (`~7.5 GB` free RAM back to Windows) after 1M, borrows `1.8 GiB` less VRAM during prefill |
| **Windows Kit** | [`WINDOWS_GUIDE.md`](WINDOWS_GUIDE.md), [`WINDOWS_AGENT_SETUP.md`](WINDOWS_AGENT_SETUP.md), [`WINDOWS_WDDM_NOTES.md`](WINDOWS_WDDM_NOTES.md), [`check-windows-setup.bat`](check-windows-setup.bat), [`build-windows-template.bat`](build-windows-template.bat), [`config-template-256k-bf16.json`](config-template-256k-bf16.json) | Clean no-admin build, preflight debug check & local-only (`127.0.0.1`) setup |

Full kernel details, dropped experiments & rollback steps: **[`KERNELS_AND_CHANGES.md`](KERNELS_AND_CHANGES.md)**.

</details>

---

## 📜 License & Credits

**MIT License** — same as Strata and Carnelian (`Copyright (c) 2026 Niko1221 and the Strata contributors`). Model and drafter weights keep their own licenses.

- **[Strata](https://github.com/Niko1221/Strata)** (Niko1221 & contributors, MIT) · **[Carnelian](https://github.com/android-imdad/Carnelian)** (android-imdad, MIT)
- **[routhjim](https://github.com/routhjim/Strata/tree/xtx-qwen4)** (MIT) — huge thank you for the `xtx-qwen4` fused decode kernels (`STRATA_XTX_FUSE`)
- **[nicejunjie](https://github.com/nicejunjie/Strata-rdna3)** (MIT) · **[llama.cpp / ggml](https://github.com/ggml-org/llama.cpp)** (MIT) · **[RadixArk](https://huggingface.co/RadixArk/Qwen4-35B-A3B-Dflash2)** (Apache-2.0 DFlash2)
- **Qwen** · **Unsloth** · **AMD ROCm** · **[BetterBench](https://github.com/GGZ14/BetterBench)** · **Claude Code & Antigravity** (AI tooling)
