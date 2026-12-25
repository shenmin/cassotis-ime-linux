# Changelog

## 2.13.0 - Unreleased

- Keep the language model active with fuzzy Pinyin. Correct a mistyped key in long inputs and preserve the original keys when undoing a prefix selection.
- Filter unlikely three- to five-syllable phrases, refine ambiguous syllable splits and recover completions behind weak prefix matches.
- Browse and insert symbols repeatedly from the native IBus or Fcitx 5 panel. Show optional Pinyin readings and allow Wubi auto-commit to be disabled.
- Choose English automatically in listed programs and optionally remember each program's input mode when the framework supplies its name.
- Refresh both dictionaries and add the short-phrase decision tree. The character language model is unchanged.

## 2.12.0 - 2026-12-20

- Edit uncommitted Pinyin in place, display expanded Double Pinyin syllables and place short custom phrases first.
- Look up characters by stroke or component, show readings and optionally offer emoji after matching words.
- Report Chinese and English modes to the desktop panel and allow either Ctrl or Shift to switch modes on release. Other keys used with the modifier cancel the tap.
- Use dictionary weights for short words without preceding text. Improve context-aware word choice, long-sentence ranking and repair, and completion while typing.
- Update both dictionaries, the Wubi table and five ranking trees. The shared neural network is unchanged.

## 2.11.0 - 2026-12-04

- Complete unfinished syllables using preceding text and optionally remember repeated continuations on this device. Shift with the completion key accepts only the next word. Hints that duplicate Space are hidden without changing what Tab commits.
- Type email addresses and URLs in Chinese mode, preserving case, digits and punctuation; Tab can complete a domain or suffix.
- Rerank dictionary completions using prefix evidence, preserve typed readings when generating phrases, and make common two-syllable alternatives accessible without losing single characters when paging.
- Preserve the text on the current line when correcting Pinyin after a Chinese paragraph break.
- Update the simplified and traditional Pinyin dictionaries. The shared character model is unchanged; the two completion decision trees are updated.

## 2.10.0 - 2026-11-25

- Add optional Wubi 86 and full-Pinyin mixed input for simplified Chinese.
  It supports code hints, eligible four-key automatic commits and completion
  for partial codes. Wubi selections do not create Pinyin user words.
- Allow separate punctuation pairs for paging, second/third candidate selection
  and first/last character extraction. The settings dialog shows available pairs.
- Update both Pinyin dictionaries and ship the independent Wubi code table
  with its BSD-3-Clause notice. The character model and decision trees are unchanged.

## 2.9.0 - 2026-11-24

- Refresh the shared character language model and its seven decision trees.
  A learned gate now decides whether each proposed long-sentence correction
  is better than keeping the original. The same model also ranks short
  words, one-key completions and Tab continuations.
  ARM64 attention and layer normalization now follow the same rounding
  order as x86_64 before the model quantizes its activations.
- Give conversational usage more weight when choosing a short word without
  preceding text, while retaining the checks on general frequency and dictionary weight.
- Export learned words, search them by text or pinyin prefix, and forget
  selected readings without penalizing base words. Imported counts no longer
  activate the two-hour preference reserved for repeated manual selections.
- Update both dictionaries to Cassotis Lexicon v2.9.0, including everyday
  expressions, additional readings and revisions to common-word ordering.

## 2.8.0 - 2026-11-18

- Optionally commit the first or last character of the highlighted candidate
  with `[` or `]`. Bracket paging takes precedence; extraction does not train
  the user dictionary.
- The GTK settings sidebar separates candidate keys from function shortcuts.
  Restoring defaults on either page leaves the other page's bindings intact.
- Repeated exact-key selections can temporarily lead subsequent queries. A
  different choice cancels this preference; a one-off single character does
  not become the default.
- Use the pronunciation of sentence-final 没/沒 to distinguish questions
  from statements and prefer the dictionary's 哦哦 for lowercase `oo`.
- Preserve short phrases supported by both corpus paths and the language
  model. Include traditional variants outside the initial scoring window,
  and reuse already-computed next-character scores during single-syllable input.
- Update the simplified and traditional dictionaries to Cassotis Lexicon
  v2.8.0, including everyday and air-travel expressions and traditional
  character usage frequencies. The neural model weights are unchanged.

## 2.7.0 - 2026-11-11

- Align the engine and dictionaries with Cassotis IME and Cassotis Lexicon v2.7.0.
- Update the shared character language model and its six score-based rankers;
  use conversational frequency alongside general-text evidence for short words.
- Enable the shared phrase and correction paths for traditional and Double Pinyin
  input, and use context to rank single characters without losing prefix choices.
- Retain split-first-syllable characters; refine rare-word completion and short
  phrases ending in question-like particles.
- Add Zhineng ABC Double Pinyin and optional semicolon/apostrophe selection of
  the second/third candidate, with persisted settings shared by both frameworks.
- Refresh simplified/traditional entries, Taiwan forms and ranking signals.
  Preserve candidate-layout options, bounded memory and portable-install safeguards.

## 2.6.0 - 2026-11-03

- Align Linux 2.6.0 with Cassotis IME and Cassotis Lexicon v2.6.0.
- Add non-overlapping word-frequency evidence to long-sentence ranking. Judge
  homophone corrections with both Pinyin-conditioned and whole-sentence scores,
  including bounded dictionary-word alternatives.
- Use separate contextual and context-free short-word policies, with a context
  detail model and conservative second-candidate promotion in the same LM call.
- Keep single characters in dictionary order without context. Learn a standalone
  character preference only when committed alone, while retaining whole-phrase
  learning after partial selections.
- Keep split-syllable prefix characters selectable after whole-syllable entries;
  use the shared model to distinguish genuine particle phrases from false splits.
- Refresh simplified/traditional dictionaries, segmentation-based word frequencies
  and script-specific readings, including both readings of U+4F3A.
- Reuse the SQLite word-frequency statement and retain bounded caches, asynchronous
  model loading, candidate-layout options and safe portable installation.
- Keep a shared engine restarted by the other adapter reachable during source
  installation; only the engine may remove stale sockets under its singleton lock.

## 2.5.0 - 2026-10-30

- Explicitly shut down client sockets when the engine closes a connection, so a
  child process awaiting exec cannot keep a stale connection alive during restart.
- Fix portable system installation overwriting shared system-directory ownership,
  permissions and SELinux labels. Install payload files with explicit modes and
  label them according to the target system policy without relabeling existing
  directories. Keep user installation and Debian package installation unchanged.
- Align Linux 2.5.0 with the engine and dictionaries of Cassotis IME and
  Cassotis Lexicon v2.5.0.
- Use general-text word frequencies in the retrained short-word choice model,
  while retaining strongly supported common words without context and consulting
  preceding text more often when context-free evidence is inconclusive.
- Add transition-backed spans to short-phrase drafts; load transition evidence
  per query with bounded caches rather than loading the entire table at startup.
- Keep up to 512 full-Pinyin single-syllable candidates pageable without duplicates or
  accidental truncation by abbreviated prefixes. Expose whole-key single-character
  readings such as `ng` alongside abbreviated words.
- Refresh base entries, single-character weights, word transitions and promotion
  tables. Reject release dictionaries missing the new word-frequency table.
- Add automatic, fixed vertical and fixed horizontal candidate layouts to
  Appearance settings, shared by IBus and Fcitx 5 and retained after restart.
- Wrap long display text within horizontal items, including raw English and
  the final completion item, without changing selection keys or committed text.
- Keep automatic layout as the default; changing layout preserves composition
  and does not alter candidate ranking or learning.

## 2.1.0 - 2026-10-25

- Align the engine and dictionaries with Cassotis IME and Cassotis Lexicon
  v2.4.0, keeping the existing single language model and seven compact ranking units.
- Retain strongly supported common words when no context is available, and let
  short phrases stand on their own rather than over-favoring a clause ending.
- Import personal word frequencies from CSV, TSV or text exports in Advanced
  settings, with confirmation, validated learning and an atomic transaction.
- Clear learned Tab continuation feedback together with the rest of the user
  dictionary; leave custom phrases intact.
- Preserve a complete dictionary word while its last syllable is still being
  typed; do not carry a generated phrase from the previous keystroke into its place.
- Keep longer predictive words in the completion area instead of mixing them
  into the numbered candidates, and validate matches against canonical syllables.
- Score traditional candidates and context through a simplified model view while
  preserving Taiwan-form output in candidates, correction and background completion.
- Reduce implausible extra short phrases using next-character evidence from the
  same model run, and weigh novel corrections against the shared language model.
- Respect an unambiguous dictionary word's reading even when its characters have
  more common individual readings. Retain valid drafts when a correction cannot
  be aligned with the input.
- Refresh dictionary readings, traditional forms and completion/promotion tables.
- Load the base dictionaries accompanying the running installation, so old
  user-directory copies cannot shadow an upgraded system package. Preserve
  user-directory installations, explicit path overrides and personal data.

## 2.0.0 - 2026-10-18

- Align the engine and dictionaries with Cassotis IME and Cassotis Lexicon
  v2.2.0. One character language model now handles long and short candidates,
  pinyin-constrained correction, one-key completion and continuation.
- Consolidate the neural models into one model with seven compact compiled
  parameter units. Remove retired runtime code and clean obsolete model assets
  during upgrades, while retaining asynchronous loading and bounded caches.
- Compose three-to-five-syllable phrases absent from the dictionary using the
  language model and typed pinyin, with learning after explicit selection.
- Add U/I/V symbol, date, time and Chinese-number conversion modes. Numeric
  conversions use letter selection labels in both IBus and Fcitx 5; shuangpin
  enters these modes with Shift+U/I/V.
- Add a default-on setting for decimal periods immediately after directly typed
  numbers in Chinese punctuation mode.
- Add configurable half-width punctuation exceptions with a Markdown preset.
- Recognize English words in full pinyin, offer an unnumbered raw-text candidate
  and allow Space confirmation while preserving Chinese selection numbers.
  Remember raw/Chinese choices without adding raw text to the Chinese user lexicon.
- Preserve original keystrokes during partial typo correction and undo,
  including transpositions across a confirmed-prefix boundary.
- Retain selectable single-character prefixes at ambiguous vowel boundaries
  without changing complete-word ranking or crossing explicit apostrophes.
- Extend nasal/vowel-boundary prefix recall while preserving shuangpin boundaries,
  paging and original-keystroke undo. Keep fixed whole-syllable choices for
  `ying`, `jiu` and `bu` scoped to exact input.
- Strip release ELF debug symbols and use XZ compression for Debian packages;
  retain runtime resources and unstripped development binaries.
- Add ordered custom phrases with literal multiline commits, JSON import/export,
  and a dedicated settings page; group diagnostics under Advanced.
- Preserve consecutive Unicode escapes and supplementary characters in custom
  phrase JSON rather than truncating their UTF-8 representation.
- Preserve all dictionary readings when drafting short phrases, score empty-context
  input as a clause and avoid learning quoted pinyin as an English preference.
- Add reviewed poetry entries, prefix completion and next-line continuation.
  Refresh dictionary pronunciation corrections and matching benchmark cases.

## 1.0.1 - 2026-10-07

- Fixed Chinese punctuation entered with Shift and the number row in both
  IBus and Fcitx 5. Resolved symbols such as `(` and `)` now reach the engine's
  punctuation rules instead of passing through as ASCII in Chinese mode.
- Preserved English punctuation, half-width digits, modifier shortcuts and
  Shift-release behavior while entering punctuation during composition.
- Kept the v1.0.0 dictionaries, language models and candidate-ranking behavior.

## 1.0.0 - 2026-10-04

- Aligned the engine and dictionaries with Cassotis IME and Cassotis Lexicon
  v1.31.0. Replaced the RBT3 short-context models with a shared character
  language model for long-sentence ranking, contextual short-word selection
  and completion, without requiring a GPU or network service.
- Added asynchronous short-word completion reranking and learned long-completion
  selection over dictionary tails, next-word recall and predicted characters.
  Pending work is bounded and stale results cannot replace the current input.
- Preserved mixed-abbreviation matches and validated completion tails against
  individual syllables rather than accepting an incompatible partial reading.
- Kept model verification and loading off the first-key path and retained
  file-backed weights, foreground inference priority and idle memory release.
- Added checksum-verified assembly of numbered character-model files during
  builds and updated upgrade/removal handling for superseded model assets.

## 0.9.1 - 2026-09-29

- Reduced resident engine memory with compact exact-key caches and bounded
  circular FIFO storage, preventing cache eviction queues from growing with
  continued typing. Cache limits and eviction order are unchanged.
- Stored large model weights and shared completion indexes in file-backed
  mappings while preserving tensor precision, dictionary contents and ranking
  rules. Models continue to load asynchronously.
- Returned unused heap and completion-index pages after five seconds without
  input, without unloading models or discarding live composition and context.
  Typing resumes without waiting for a periodic cleanup task.
- Hardened model packaging and upgrades with checksum-verified weight sidecars.
  Keep the complete model directory together when deploying portable binaries.

## 0.9.0 - 2026-09-28

- Updated the engine and simplified/traditional dictionaries to Cassotis IME
  and Cassotis Lexicon v1.29.0.
- Added conservative context-aware short-word disambiguation using four INT8
  early-exit models. It only considers the first two exact dictionary candidates
  and preserves learned choices, single characters and fuzzy matches.
- Allowed up to 60 ms for contextual short-word inference on Linux to reduce
  timeout abstentions on slower CPUs and virtual machines. Completed queries
  return immediately; cancelled inference keeps the original candidate order.
- Added pinyin-aligned literary phrase recovery for long sentences, sharing the
  existing local-repair context encoder and retaining trusted user words. Repaired
  text remains consistent with one-key completion.
- Improved evidence-backed short compounds and longer sentence-prefix selection,
  and corrected common-character ordering for fuzzy input.
- Avoided counting the same text repeatedly when a word has additional readings.
  Expanded low-weight specialist coverage without admitting catalogue-only terms
  into predictive completion.
- Reduced repeated pinyin prefix allocation and compound-tail scans with
  precomputed compatibility checks and indexed dictionary lookups.
- Kept model loading off the input path, shared model instances across input
  contexts, and retained ordinary candidates when optional inference is unavailable.
- Prevented background model verification from retaining input-service sockets
  during shutdown, so framework reconnection does not reuse a closing service.
- Cleaned up each packaging attempt's temporary staging directory on success or
  failure, without removing generated release archives or earlier work.

## 0.8.0 - 2026-09-18

- Updated the engine and fresh simplified/traditional dictionaries to the
  Cassotis IME and Cassotis Lexicon v1.27.0 baseline.
- Added exact-tail Tab conversion as a bounded fallback below predictive
  completion, without recursively joining words or learning the converted text.
  Both frameworks distinguish it from predictive hints and allow asynchronous
  predictions to replace the fallback.
- Revalidated reused paths against current syllables and exact readings,
  restored five-syllable sentence decoding, and fetched bounded span-LM evidence
  when the span cache is cold.
- Preserved learned exact-prefix priority using raw dictionary weights and
  bounded learning evidence, without reordering unlearned exact groups.
- Added portable installation into writable user directories for read-only
  systems, with dependency preflight and tracked upgrade/removal. Bundled an
  isolated OpenCC fallback and preserved IBus input-source selection after
  installation. Verified user installation and desktop input on SteamOS KDE
  X11 with IBus; other framework/runtime combinations still require compatible
  system dependencies.
- Added joint local sentence repair with bilateral context verification,
  retaining existing candidates when model or dictionary evidence is insufficient.
- Preserved corrected text through one-key completion and added bounded
  background prefetch with exact request identity checks.
- Improved incremental retroflex-initial handling and exact-component ordering;
  fixed Ziguang shuangpin initial/final boundaries.
- Used OpenCC for user-word display across simplified/traditional modes while
  keeping learning, frequency and deletion tied to the original word.
- Applied consistent quantized inference precision to joint repair heads on
  x86 CPUs without VNNI. Models still load and warm up asynchronously, and
  ordinary input does not wait for neural initialization.
- Preserved reachable sentence paths on aarch64 by avoiding a compiler-specific
  signed-minimum comparison error, without changing candidate weights.

## 0.7.0 - 2026-09-11

- Updated the engine and dictionaries to Cassotis IME and Cassotis Lexicon
  v1.25.0, with freshly generated simplified and traditional schema-24 databases.
- Accepted `lue`/`nue` as aliases of `lve`/`nve` while preserving explicit
  apostrophes, raw input, selection offsets, and ordinary `lu`/`nu` prefixes.
- Accepted `jv`/`qv`/`xv` aliases for canonical `ju`/`qu`/`xu` spelling,
  including compound syllables, without changing raw Enter commits or explicit
  syllable boundaries.
- Unified evidence-backed short-compound admission, retained strong contextual
  evidence, and ranked prefixes using effective word weight and matched length.
- Preserved candidate identity and selection across pages and deferred dictionary
  handoff; predictive-prefix recall remains separate from exact and Tab recall.
- Improved exact-prefix recall across ambiguous nasal boundaries and after
  partial selection; kept alternative single characters available across pages.
- Restricted short-query long predictions to bounded, evidence-supported
  completions without filtering full exact words or Tab recall.
- Added bounded local-repair refinement with aligned-path validation and
  protection against reversing edits or breaking trusted word spans.
- Kept base models loaded during user-dictionary refreshes and retained
  asynchronous model loading and warm-up for responsive cold-start input.
- Increased the asynchronous completion result deadline from 40 ms to 50 ms;
  keystrokes still do not wait for background completion or model loading.
- Added individual enable switches for function shortcuts, retaining their
  saved bindings when disabled in both IBus and Fcitx 5.
- Matched completion benchmark timing to the final visible candidate path.

## 0.6.0 - 2026-09-07

- Ported the Cassotis IME v1.22.0 engine changes while retaining the matching
  Cassotis Lexicon v1.21.0 schema-24 dictionaries.
- Added six-layer INT8 pinyin-constrained local sentence repair with word,
  exact-query and user-word safeguards, plus a bounded document-context cache.
- Improved long-sentence completion arbitration without hiding static results
  while a background model is pending or refreshing identical completions.
- Preserved model and character alignment across candidate selection, paging
  and commit; added repair, context-isolation and native-runtime regressions.
- Bundled the repair models and their Apache-2.0 attribution in both native
  architecture packages and portable archives.
- Kept model loading and warm-up off the input thread, with production IPC
  regression coverage while native initialization is deliberately blocked.
- Bounded model-session arena retention and returned unused heap pages at
  initialization/destruction boundaries without changing candidate scores.

## 0.5.0 - 2026-09-05

- Advanced the reviewed engine and dictionary baseline to Cassotis IME and
  Cassotis Lexicon v1.21.0 with matching schema-24 dictionaries.
- Added bounded exact-text prefix resolution and retained complete exact
  lexicon paths while the next syllable is still partial.
- Expanded one-key completion recall with lexical and phonetic-repair
  selectors, then applied the same deterministic full-query work budget and
  final arbitration used by the Windows baseline.
- Added document-local continuation and copy completion with scoped positive
  and negative feedback. Evidence is derived only from text already exposed
  by the active framework, stays in memory, and is never persisted.
- Preserved document evidence across ordinary composition resets while
  clearing it on context teardown, and resolved copied completion anchors to
  their complete dictionary Pinyin before learning subsequent feedback.
- Made completed local model inference remain eligible after a diagnostic wait
  expires; unavailable, stale, or still-running work continues to fail closed.
- Added exact short-word completion result signatures to the native release
  gate alongside the existing long/short quality and production completion
  benchmarks.
- Made the long-sentence accuracy track use deterministic work limits and one
  ONNX inference thread to reduce concurrency-related variation; the separate
  latency track continues to exercise deployed inference concurrency.
- Initialized shared long-search cache and expansion state before fast paths,
  fixing candidate changes caused by undefined local values. Release validation
  now compares recorded 500-case candidate/completion traces across fresh
  process layouts.
- Prevented saturating quantized inference on x86 CPUs without VNNI using the
  runtime's precision mode, with an exact integer-arithmetic regression test.
  Deployed models, dictionary weights, and candidate ranking policy are unchanged.
- Hardened release validation so source-parity reports must match the current
  reviewed revisions and dictionary hashes, and artifact extraction uses a
  disk-backed, uniquely scoped temporary directory.

## 0.4.0 - 2026-08-31

- Advanced the reviewed engine and dictionary baseline to Cassotis IME and
  Cassotis Lexicon v1.20.0 with matching schema-24 dictionaries.
- Added bounded document-local term and transition adaptation from framework
  surrounding-text snapshots without persisting document contents.
- Added the constrained Pinyin-aligned long-candidate generator and its
  learned invocation/fusion gates to the existing final ranking pipeline.
- Added the constrained local-completion fallback generator while preserving
  the existing asynchronous, generation-safe timeout and abstention behavior.
- Extended source, model, staged-payload, and runtime smoke validation to bind
  and execute every newly deployed v1.20 asset on x86_64 and aarch64.
- Bounded generator-session memory on glibc hosts by avoiding retained
  peak-shape ONNX arenas and returning freed session pages at runtime lifecycle
  boundaries, without adding work to the key-processing path.

## 0.3.0 - 2026-08-30

- Advanced the development baseline to Cassotis IME and Cassotis Lexicon
  v1.19.0 with the matching schema-24 dictionaries.
- Ported the Pinyin-conditioned 16-candidate Transformer scorer and its learned
  runtime gate and fusion decision to the Linux host on x86_64 and aarch64.
- Expanded constrained one-key completion with the v2 multi-level suffix index
  and native recall selector.
- Preserved strong four-syllable compound prefixes under controlled suffixes
  and rejected divergent completion prefixes that only share a trailing
  anchor.
- Bound cleanly rebuilt schema-24 dictionaries by hash and by lexical,
  completion-competition, pair-audit, and long-completion row counts so stale
  importer output cannot pass the release gate.
- Added a full 16,300-case static-plus-neural completion benchmark and
  architecture-specific quality/latency gates alongside the deterministic
  neural lifecycle smoke test.
- Made deterministic completion validation disable both neural wall-clock
  cutoffs and run both ONNX paths single-threaded, while retaining deployed
  concurrency and aggregate gates for neural long-sentence decisions whose
  exact boundary cases can vary across equivalent ONNX evaluations.

## 0.2.0 - 2026-08-28

- Ported the Cassotis IME and Cassotis Lexicon v1.18.0 behavior/data baseline,
  including schema-24 dictionary signals and all 42 generated ranking models.
- Added the compact long-sentence Transformer reranker through a native
  C++20/ONNX Runtime bridge for x86_64 and aarch64.
- Added constrained asynchronous local completion with generation-safe result
  polling in the shared service and both IBus and Fcitx 5 adapters.
- Bundled and checksum-gated the architecture-specific ONNX Runtime 1.20.1
  libraries, deployed models, runtime index, and third-party notices.
- Extended source, dictionary, quality, staged-payload, and release-artifact
  validation to cover the new neural runtime and model assets.
- Made character-LM span scoring independent of unrelated query-cache history
  and re-froze the audited per-architecture long-sentence signatures without
  lowering aggregate quality floors.
- Hardened rootless IBus upgrades with exact executable-path shutdown,
  persistent component-cache refresh, stale bus-address cleanup, and explicit
  rejection of mixed system-wide and per-user Cassotis installations.
- Completed the native v1.18.0 quality, memory, package-installation, and
  five-stage IBus/Fcitx release gates on both x86_64 and aarch64.
- Bound release manifests to runtime symlinks and hardened portable uninstall
  cleanup so package extraction and removal round trips leave no managed files
  or directories behind.

## 0.1.1 - 2026-08-27

- Fixed bare Shift mode switching in both IBus and Fcitx 5 so applications
  receive a balanced key press/release pair. This prevents the next character
  from being interpreted as Shift-modified, such as `.` becoming `>` after
  switching to English input mode.
- Added adapter-level regression coverage for the modifier-release contract on
  both supported input-method frameworks.

## 0.1.0 - 2026-08-25

First Linux release based on the Cassotis IME and Cassotis Lexicon v1.17.0
behavior/data baseline.

- Added one shared Free Pascal engine with complete short-word, long-sentence,
  completion, context ranking, and user-learning paths.
- Added full pinyin and six shuangpin schemes with controlled fuzzy pinyin.
- Added native IBus and Fcitx 5 adapters backed by the same engine, settings,
  dictionaries, and learned data.
- Added a GTK 3 settings application for supported cross-platform options.
- Added deterministic amd64 and arm64 Debian packages and portable binary
  archives, each containing both framework adapters.
- Made package installation/removal refresh desktop component caches while
  retaining user data and recommending IBus or Fcitx 5 as alternatives.
- Added source/data parity checks, frozen simplified/traditional candidate
  tests, native Linux corpus benchmarks, concurrent-engine stress tests, and
  a real-daemon framework matrix.
- Added clean-build release validation, exact packaged-dictionary integrity
  checks, and bounded-memory corpus runs for reproducible delivery artifacts.
- Hardened the shared adapter transport budget so valid bounded long-sentence
  queries are not mistaken for an unresponsive engine under load.

At the time of v0.1.0, the full release-gated desktop target was Ubuntu 26.04
x86_64 on GNOME Wayland. ARM64 had passed native build, core/regression,
artifact, package-installation, and installed-engine validation, but its
complete desktop matrix and manual GUI checks had not yet been completed for
that release. Current platform status is tracked in
[COMPATIBILITY.md](COMPATIBILITY.md).
