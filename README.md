<p align="center">
  <img src="docs/assets/windows-7900xtx-hero.svg" alt="Carnelian Windows RX 7900 XTX Kit: short chat 274 tokens/s (was 238) and 1M chat 169 tokens/s (was 127), Exact Mode, tested 2026-12-22; starts with 0.64 GiB chat memory, tested 2026-12-21; 160 of 160 replies the same after a restart, tested 2026-12-19" width="100%" />
</p>

<p align="center">
  <a href="#-speeds-at-a-glance"><b>Speeds</b></a> ·
  <a href="#-quick-start"><b>Quick Start</b></a> ·
  <a href="#-deep-dives--charts"><b>Deep Dives &amp; Charts</b></a> ·
  <a href="WINDOWS_GUIDE.md"><b>Windows Guide</b></a> ·
  <a href="WINDOWS_AGENT_SETUP.md"><b>Agent Guide</b></a> ·
  <a href="KERNELS_AND_CHANGES.md"><b>Kernels</b></a>
</p>

**Run a big AI model on your own Windows PC, with one graphics card.** It's free, private, and works offline once set up.

| | What you need |
| :--- | :--- |
| **The model** | Qwen4-35B-A3B, for chat and coding |
| **Graphics card** | AMD RX 7900 XTX (24 GB) |
| **RAM** | 64 GB |
| **Disk space** | About 50 GB |
| **Windows** | 10 or 11, no admin rights needed |

**New to this?** Start with the [Windows Guide](WINDOWS_GUIDE.md).

---

## ⚡ Speeds at a Glance

*Tokens/s means writing speed: higher is better. A token is about ¾ of a word.*

| Tested 2026-12-22 | Old version | **New version** | Change |
| :--- | :---: | :---: | :---: |
| **Short chat** | 238 tokens/s | **274 tokens/s** | 15% faster |
| **Huge chat** (1M tokens) | 127–128 tokens/s | **169 tokens/s** | About 33% faster |
| **Time to read 1M tokens** | 4.2 min | **4.0 min** | A little faster |

- **Old version** means our 2026-12-17 build, so the gain includes the speed-ups we posted on 2026-12-21.
- **How we tested:** both versions got the same test on the same PC, once each: 160 short replies, then a 1M chat twice.
- **Settings used:** the 1M chat settings. The download starts with 256K settings, where the ranking file adds only about 1% (1 run).
- **Your speed may differ:** this PC is water-cooled and overclocked, so expect a few % less on a normal card.

### 🆕 What's new (2026-12-22)

- **Faster:** Claude Opus 5.6 (max effort) spotted that our setup had a placeholder where Strata's real ranking file should be. The real file already comes with Strata, and it puts the most-used parts of the model on the card first.
- **Same answers:** with randomness turned off (temperature 0), the same questions in the same order get the same replies, even after a restart. That has held in our tests so far, but deeper testing is always a must.
- **Uses less memory** (added 2026-12-21): it starts small, grows with long chats, then gives memory back.

### Which mode should I use?

**Exact Mode. It's already on**, and all the speeds above use it.

There is also a Fast Mode, but with the normal setup it's probably not worth it now. It's about the same in short chats (275 tokens/s), slower in huge ones (144–163), and a few words may change each time. [See the full comparison](#-deep-dives--charts).

---

## 🚀 Quick Start

**1. Get the files.** Paste this into PowerShell:

```powershell
git clone -b windows-7900xtx https://github.com/DovaSinS/Carnelian.git C:\AI\Carnelian
cd C:\AI\Carnelian
```

**2. Check your PC.** Double-click [`check-windows-setup.bat`](check-windows-setup.bat). It tells you if anything is missing.

**3. Build it.** Double-click [`build-windows-template.bat`](build-windows-template.bat). It downloads what it needs.

**4. Get the model and start it.** Follow the [Windows Guide](WINDOWS_GUIDE.md), step by step.

**5. Chat.** Open `http://127.0.0.1:8080` in your browser. Only your PC can reach it.

*Using an AI coding agent? Give it the [Agent Guide](WINDOWS_AGENT_SETUP.md), or copy the prompt below.*

<details>
<summary><b>🤖 Copy-paste prompt for Claude Code / Antigravity / AI coding agents</b></summary>

```text
Follow WINDOWS_AGENT_SETUP.md in this repo to preflight, build, and configure Carnelian on my RX 7900 XTX (Windows, space-free paths, no admin, local 127.0.0.1:8080 only). Ask me before downloading large model weights or changing any paths outside C:\AI\.
```

</details>

---

## 📂 Deep Dives & Charts

*Want the details? Click any line to open it.*

<details>
<summary><b>📝 What changed &amp; project status</b></summary>

- **What it is:** a Windows fork of [Carnelian](https://github.com/android-imdad/Carnelian) (itself built on [Strata](https://github.com/Niko1221/Strata)), based on Carnelian `b6f15be`. Shared upstream in [Carnelian issue #10](https://github.com/android-imdad/Carnelian/issues/10).
- **What it runs:** Qwen4-35B-A3B (`UD-IQ4_XS` + BF16 + MTP 5), with up to 1M tokens of context.

**What changed since the 2026-12-17 build**

- **Real expert ranking** (`qwen4_strp_ranks.bin`, 2026-12-22): the most-used parts of the model now go on the card first. The file is [Strata's own work](https://github.com/Niko1221/Strata/commit/67f7ff81). Our template used a placeholder instead, until Opus 5.6 spotted it. In its own 3-prompt test, it made Exact Mode about 14% faster at 8,000 slots, or 19% at 8,500, which needs more free graphics memory.
- **Using Strata on another AMD card?** You may have the placeholder too. Strata's setup gives NVIDIA cards the real file (since v0.2.33), but most AMD cards still get the placeholder (checked 2026-12-23). To use the real one, point `--expert-profile` at `terminal/data/qwen4_strp_ranks.bin`. It only matters if the whole model doesn't fit on your card, and here it helped Exact Mode but not Fast Mode.
- **Faster 1M chats:** a new exact scorer made each 1M step 10–14% faster (tested 2026-12-21).
- **Less RAM** (2026-12-21): chat memory starts at `0.64 GiB`. After a 1M chat, about `7.5 GB` goes back to Windows.
- **Less graphics memory** (2026-12-21): reading a prompt borrows `1.8 GiB` less.
- **Restart check** (2026-12-22): 37 of 37 requests gave the same reply after a restart, up to `987K` tokens (temperature 0, same order).

**Where it stands**

- This looks close to the limit for exact answers on this card under Windows. The last ideas we tried gave about 0% or were slower ([dropped list](KERNELS_AND_CHANGES.md#switches-and-ideas-dropped)).
- I'll still check other open-source engines for new speed-ups now and then.
- Next up: trying another model in 4-bit, just for some fun.

**Good to know**

- It's shared as-is from one PC, and was built and tested with Claude Code and Antigravity.
- Other AMD cards are untested. The [Windows driver notes](WINDOWS_WDDM_NOTES.md) may still help.

</details>

<details>
<summary><b>⚖️ Exact vs. Fast Mode — chart, full comparison &amp; how to switch</b></summary>

<p align="center">
  <img src="docs/assets/windows-7900xtx-exact-vs-fast.svg" alt="Exact vs Fast Mode, tested 2026-12-22. Exact: short chat 274 tokens/s (was 238), 1M chat 169 (was 127), 1M read in 4.0 min. Fast: short chat 275 (was 281), 1M chat 144-163 (was 121-137), 1M read in 4.0 min fresh or 7.4 min after 160 short chats. Same reply after a restart, tested 2026-12-19: Exact 160 of 160, Fast 36 of 160" width="100%" />
</p>

| MTP on · greedy · 1M max-ctx cap | Exact Mode *(default)* | Fast Mode *(optional)* | Tested |
| :--- | :---: | :---: | :---: |
| **Short chat, new** *(20-pass median / BB score)* | **273.7 / 263.2** | **275.2 / 258.9** | 2026-12-22 |
| **Short chat, old** *(20-pass median / BB score)* | 237.6 / 224.9 | 280.5 / 262.7 | 2026-12-22 |
| **First token, new / old** *(median)* | **170 / 251 ms** | 368 / 304 ms | 2026-12-22 |
| **1M writing, new** *(~982K prompt, 2 rounds)* | **168.5–169.5 tok/s · 12.3–12.4 ms/win** | 144–163 tok/s · 14.0–14.2 ms/win | 2026-12-22 |
| **1M writing, old** *(same prompt, 2 rounds)* | 127–128 tok/s · 15.2 ms/win | 121–137 tok/s · 16.2–17.5 ms/win | 2026-12-22 |
| **1M prompt read, new / old** | **4,056–4,096 / 3,905–3,958 tok/s** | 2,207–2,220 / 3,008–3,052 tok/s | 2026-12-22 |
| **1M first, no short chats before, new** | not run | read 4,106–4,156 tok/s · wrote 148–158 tok/s | 2026-12-22 |
| **Same 1M reply twice in one run** | ✅ new and old | ❌ new and old | 2026-12-22 |
| **250K / 500K writing, old** | 160–164 / 139–141 tok/s | — | 2026-12-19 |
| **Same reply after a restart, old** *(160 replies)* | **160 / 160** | 36 / 160 | 2026-12-19 |
| **Same reply after a restart, old** *(250K / 500K / 1M)* | ✅ / ✅ / ✅ | not tested | 2026-12-19 |

*New = this update (new build + real expert ranking). Old = the 2026-12-17 build + generic ranking. 1 run per arm; Exact capped at 8,000 slots, Fast had 8,617 (new) and 8,809 (old). A separate Exact run the same day with 8,386 slots (more than 8,000) measured 283.8 tok/s. Each 1M speed is timed over only about 140–200 tokens, so expect a few % between runs.*

**Which helper is quicker? (new version, same test, 1 run each)**

| Helper | Short chat, Exact / Fast *(tok/s)* | 1M writing, Exact / Fast *(tok/s)* | 1M read, Exact / Fast | Tested |
| :--- | :---: | :---: | :---: | :---: |
| **MTP 5** *(default)* | 273.7 / 275.2 | **168.5–169.5** / 144–163 | 4.0 / 7.4 min | 2026-12-22 |
| **DFlash2** *(RadixArk, Q8)* | **286.1 / 297.9** | 159–166 / 134–164 | **3.9 / 3.9 min** | 2026-12-23 |
| **DFlash2 v3** *(omkardamame, Q8)* | 283.9 / 291.2 | 160–162 / 132–162 | 3.9 / 4.5 min | 2026-12-23 |

*In Exact Mode all three gave the same 1M reply, byte for byte. v3 was no faster here than the original DFlash2. In an older coding replay (2026-12-17/18, Fast Mode), MTP beat DFlash2 by 9–17%. Older DFlash2 numbers (2026-12-14, old version): 244.6 exact / 321.5 fast on short chats, and 160 / 160 the same after a restart.*

**For 1M chats:** in [`config-template-256k-bf16.json`](config-template-256k-bf16.json), set `--max-context 1048576` and `STRATA_EXPERT_SLOTS_MAX=8000`. The GPU index is `0`, or `1` with an enabled Ryzen iGPU.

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

#### BetterBench 0.6.1 — tested 2026-12-12 (temp `0.7`, top-p `0.95`, top-k `20`, cold cache, 20 passes/category)

*(`temp 0.7` usually scores lower than greedy because random sampling accepts fewer draft guesses.)*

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

#### Cold Prompt Reading Sweep (2K – 64K) — tested 2026-12-12

| Target Depth | Prompt Tokens (med) | Prefill Median (tok/s) | TTFT p50 |
| :---: | ---: | ---: | ---: |
| ~2K | 1,531 | **4,020.9** | 378.7 ms |
| ~8K | 5,932 | **6,279.8** | 946.7 ms |
| ~16K | 11,820 | **6,567.0** | 1,802.0 ms |
| ~32K | 23,624 | **6,595.0** | 3,591.6 ms |
| ~64K | 47,064 | **6,710.2** | 7,024.0 ms |

#### Hard-Prompt Long-Context Sweep (Short to 1M) — tested 2026-12-12, except the 1M row

| Length | Max Ctx | Prompt Read (tok/s) | With DFlash2 (tok/s) | With MTP 5\* (tok/s) | Plain — Both Off (tok/s) |
| :--- | :---: | ---: | ---: | ---: | ---: |
| **Short** *(single-prompt sweep)* | 256K | — | **354** *(304–397)* | **330** *(318–335)* | **166** *(155–173)* |
| **25K** | 256K | **6,985** *(3.6 s)* | **211** *(207–216)* | **231–234** | **134** *(133–135)* |
| **89K** | 256K | **7,139** *(12.5 s)* | **198** *(176–220)* | **197–200** | **144** |
| **250K** | 256K | **6,538** *(38.1 s)* | **163** *(158–168)* | **184** *(170–197)* | **134** |
| **500K** | 512K | **5,709** *(87.4 s)* | **147** *(143–150)* | **160** *(141–179)* | **117** |
| **1M** *(2026-12-21)* | 1M | **4,320** *(~228 s)* | — | **153–156** *(13.3 ms/win)* | — |

*\* `Short` (`330`) is a single-prompt sweep, not a 20-pass median. `Short/25K/89K` MTP 5 from earlier pass; `250K/500K` live; `1M` hard prompt measured `2026-12-21` in Fast Mode (`15.13 → 13.27 ms/win`, 1 run per arm). Not directly comparable with Carnelian's Linux table (`UD-IQ4_XS` vs `IQ3_S`, OC/water-cooled GPU, full BF16, `STRATA_GDN_CHUNKED=1`).*

</details>

<details>
<summary><b>🖥️ Test PC Specs, Cooling/OC, VRAM &amp; Elastic 1M RAM</b></summary>

| Component | Spec |
| :--- | :--- |
| **OS** | Windows 10 (Build 19045) |
| **CPU** | AMD Ryzen 7 9800X3D (8C/16T, **-10 Curve Optimizer**) |
| **RAM** | 64 GB DDR5 (2×32 GB) @ 6000 MT/s |
| **GPU** | AMD Radeon RX 7900 XTX 24 GB (`gfx1100`, AMD driver `32.0.32031.5009` since 2026-12-17, `32.0.32029.2010` before) |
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
| **Repeatability Fix** | `STRATA_RDNA_OFF=1024` + 7 exact-mode defaults | Identical replies across restarts in our tests, up to `1M` (temperature 0, same requests in the same order) |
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
- **[nicejunjie](https://github.com/nicejunjie/Strata-rdna3)** (MIT) · **[llama.cpp / ggml](https://github.com/ggml-org/llama.cpp)** (MIT) · **[RadixArk](https://huggingface.co/RadixArk/Qwen4-35B-A3B-Dflash2)** (Apache-2.0 DFlash2) · **[omkardamame](https://huggingface.co/omkardamame/Qwen4-35B-A3B-DFlash2-v3)** (Apache-2.0 DFlash2 v3)
- **Qwen** · **Unsloth** · **AMD ROCm** · **[BetterBench](https://github.com/GGZ14/BetterBench)** · **Claude Code & Antigravity** (AI tooling)
