# Compatibility

## Portable System Installer Safety

The corrected installer was tested on Fedora Linux 44 x86_64 (Cloud image
with GNOME installed), with a Wayland desktop and SELinux enforcing. The
test used the published v2.1.0 payload with only the system installer replaced.
Installation, an upgrade with restrictive extraction permissions and `umask 077`,
and uninstallation each passed a reboot and active Wayland-session check.

All 13 pre-existing shared directories retained their ownership, modes and
extended attributes, including SELinux labels. All 58 installed payload files
passed target-policy label checks; all 56 checksums in the release manifest
matched. An unrelated system file was
preserved. This verifies the installer fix, not full Fedora input-framework or
application compatibility. It does not repair directory attributes damaged by
an older installer; see the [system-install warning](README.md#system-installation).

## v2.13.0 Validation

Both Ubuntu 26.04.1 builds passed all 1,245 core tests and completed the
five Pinyin benchmarks. See the [measurements](BENCHMARK.md#v2130-native-measurements)
or [中文实测](BENCHMARK.CN.md#v2130-原生实测).

| Architecture | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) |
| --- | ---: | ---: |
| x86_64 | 26.007 / 37.968 | 19.452 / 29.325 |
| aarch64 | 16.129 / 62.345 | 16.266 / 26.033 |

The cold trials sent 41 keys to a new process with the full input tables
available, without dropping OS file caches. The blocked trial held back
model loading to check that dictionary input remained responsive.

Isolated IBus and Fcitx 5 sessions checked terminal mode switching and
the native symbol picker, including repeated insertion and recent symbols.
Program rules depend on the client identity or terminal input purpose
reported by the framework. These tests do not cover every application or
verify the appearance of desktop-managed panels.

## v2.12.0 Validation

Both Ubuntu 26.04.1 builds completed the same five Pinyin benchmarks. See the
[measurements](BENCHMARK.md#v2120-native-measurements) or
[中文实测](BENCHMARK.CN.md#v2120-原生实测).

| Architecture | Core tests | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) | Stress RSS growth (KiB) |
| --- | ---: | ---: | ---: | ---: |
| x86_64 | 1,211 | 5.956 / 37.640 | 5.917 / 27.391 | 148 |
| aarch64 | 1,211 | 5.739 / 63.328 | 5.729 / 25.631 | 0 |

The cold trials used 41 keys per new process without dropping OS file caches.
Stress growth compares warm and final RSS over 8,300 IPC key events, not total
memory use. Both architectures passed incremental and whole-input candidate
checks in simplified and traditional Chinese, with and without the model.

Isolated IBus and Fcitx 5 sessions tested a Ctrl tap, Ctrl+C passthrough,
committing pending input when switching to English, mode indicators, cursor
movement in Pinyin, and committing characters by stroke and component.
The tests check what the frameworks receive. They do not verify the icon or
label rendered by every panel, application, desktop theme or compositor.

## v2.11.0 Validation

Both Ubuntu 26.04.1 architectures completed the five Pinyin suites, including
the new 1,018-sentence incremental Tab replay. See the [measurements](BENCHMARK.md#v2110-native-measurements)
or [中文实测](BENCHMARK.CN.md#v2110-原生实测).

| Architecture | Core tests | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) | Stress RSS growth (KiB) |
| --- | ---: | ---: | ---: | ---: |
| x86_64 | 1,142 | 6.065 / 36.568 | 6.456 / 28.840 | 164 |
| aarch64 | 1,142 | 5.572 / 69.198 | 6.214 / 27.571 | 9736 |

Cold trials used 41 keys in a fresh process without flushing OS file caches.
RSS growth compares the warm and final resident sizes in the 8,300-key IPC
stress run, not the process's total memory. Isolated IBus and Fcitx 5
sessions exercised address entry and candidate selection. Core tests also
covered word-at-a-time Tab acceptance, paragraphs containing Chinese text,
typed-memory settings and separation between input contexts.
These checks do not verify pixel placement or every application's handling
of surrounding text.

## v2.10.0 Validation

Both Ubuntu 26.04.1 architectures passed the four full Pinyin suites. See the
[measurements](BENCHMARK.md#v2100-native-measurements) / [中文](BENCHMARK.CN.md#v2100-原生实测).

| Architecture | Core tests | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) | Stress RSS growth (KiB) |
| --- | ---: | ---: | ---: | ---: |
| x86_64 | 1,066 | 4.623 / 29.276 | 4.744 / 26.140 | 128 |
| aarch64 | 1,066 | 4.545 / 76.750 | 4.645 / 25.240 | 0 |

Cold trials used 41 keys in a fresh process, without flushing OS caches.
RSS growth is the change from the warm measurement to the end of the
8,300-key IPC stress run, not the process's total memory.

IBus and Fcitx 5 were tested in isolated sessions: selecting a Wubi
candidate, unique four-key auto-commit, and reverse-code display without
committing the annotation. The core tests separately cover ambiguous
codes, continued Pinyin, contextual completion and learning isolation.
Settings tests cover scheme changes, persistence and mutually exclusive key
pairs. These checks do not establish pixel-level rendering or compatibility
with every application and compositor.

## v2.9.0 Validation

Both Ubuntu 26.04.1 architectures passed all four full-corpus suites with
the v2.9.0 dictionaries and shared character model. See the
[measurements](BENCHMARK.md) / [中文](BENCHMARK.CN.md) for accuracy and latency.

| Architecture | Core tests | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) | Idle RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| x86_64 | 1,032 | 4.716 / 28.996 | 4.618 / 26.868 | 283.0 |
| aarch64 | 1,032 | 4.385 / 77.215 | 4.705 / 25.022 | 287.5 |

Cold trials used 41 keys in new production processes without flushing OS file
caches. Idle RSS is a separate lifecycle measurement, not peak memory.
Both builds passed the same native attention and layer normalization fingerprint checks.

Native tests covered learned-word export and re-import, search and deletion,
transaction rollback, and simplified/traditional candidate replay. IBus and
Fcitx 5 were tested in isolated sessions for fixed horizontal and vertical
orientation, Up/Down item navigation and paging. These tests check what the
framework receives; they do not verify pixel placement or shell-specific
presentation in every compositor or application.

## v2.8.0 Validation

On 2026-11-18 (UTC+8), both Ubuntu 26.04.1 architectures passed the four
full-corpus suites with the v2.8.0 dictionaries and the unmodified model
weights. See [measurements](BENCHMARK.md) / [中文](BENCHMARK.CN.md).

| Architecture | Core tests | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) | Idle RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| x86_64 | 1,029 | 4.633 / 29.855 | 4.366 / 26.235 | 285.9 |
| aarch64 | 1,029 | 4.501 / 77.920 | 4.620 / 25.711 | 291.8 |

Cold trials used new production processes and 41 keys, without flushing OS
file caches. Idle RSS is the separate engine lifecycle test, not peak memory.

Coverage includes migration of older user statistics without fabricating a
second selection, the two-hour preference window, simplified and traditional
candidate replay, and optional first/last-character selection in IBus and
Fcitx 5. Native model tests cover score stability when recent output rows are
reused or evicted. Settings and input were exercised in isolated sessions;
desktop focus, visual positioning and individual applications were not all
manually retested.

## v2.7.0 Validation

The 2026-11-11 (UTC+8) validation uses the v2.7.0 engine, updated shared
character model and six matching decision trees, and fresh simplified and
traditional lexicon databases with conversational-frequency evidence.

Both Ubuntu 26.04.1 x86_64 and aarch64 pass 984 native core tests, settings
and control-client round trips, simplified/traditional static and ready-model
candidate matrices, and isolated IBus/Fcitx 5 input checks. Native inference
checks cover score invariance across batches and caches, cancellation, numeric
precision and the text/query/correction ABI. New regressions cover traditional
and Double Pinyin correction, contextual single characters, split-first-syllable
recall, missing conversational-frequency tables, Zhineng ABC and optional
second/third candidate keys. The new settings preserve older control-client
requests and existing saved values.

The follow-up IBus runs exercise normal, debug, disabled-shortcut, Zhineng ABC
and second/third-selection configurations in separate real input contexts.
They verify committed text, rather than configuration persistence alone;
Fcitx 5's native input tests also cover the added scheme and selection keys.

Automatic, fixed vertical and fixed horizontal layout remain presentation-only
settings shared by both adapters. Existing learning, lifecycle, dictionary-path
and installer-safety checks remain enabled. Production foreground/background
model budgets remain 100/120 ms; full-corpus measurements use the separately
documented deadline-free protocol. Results and tradeoffs are recorded in
[BENCHMARK.md](BENCHMARK.md) / [Chinese](BENCHMARK.CN.md).

Framework checks use isolated contexts and preserve personal settings and user
dictionaries. They do not establish application focus, candidate positioning or
visual appearance in every application and compositor. Earlier desktop and
installer checks below retain their original dates and scope, rather than being
claimed as new tests of this version.

All four full-corpus suites pass without relaxing their quality gates. Fresh
production-process input tests also pass, with 41 keys in each trial:

| Architecture | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) |
| --- | ---: | ---: |
| x86_64 | 4.863 / 44.210 | 4.795 / 28.418 |
| aarch64 | 4.480 / 25.864 | 4.590 / 26.735 |

The blocked-model test verifies input and commits while initialization is held,
then verifies input after releasing it. These tests do not clear OS file caches.

## v2.6.0 Validation

The 2026-11-03 (UTC+8) validation uses the v2.6.0 engine, compact ranking
parameters and freshly built lexicon databases. The shared neural graph,
vocabulary and reading map are unchanged.

Both Ubuntu 26.04.1 x86_64 and aarch64 pass 939 core tests, 69 final-Tab
contract checks, ten settings tests, simplified/traditional static and
ready-neural candidate matrices, and IBus/Fcitx 5 input checks. The GNOME
Wayland platform matrix covers per-user installation, input through the real
desktop IBus daemon, Fcitx 5's isolated native frontend, and addon discovery
and reload in the desktop Fcitx 5 daemon.
New tests cover split-syllable prefix retention, standalone-character learning,
non-overlapping word-frequency evidence, contextual ranking and the native
UTF-16 correction-candidate interface. Cache, cancellation, dictionary-path,
service lifecycle, layout and installer-safety regressions remain enabled.

All four full-corpus suites pass without relaxing accuracy gates. Foreground
and background production budgets remain 100/120 ms, independent of the
deadline-free corpus protocol. Fresh-process input checks also pass, with
41 keys per trial:

| Architecture | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) |
| --- | ---: | ---: |
| x86_64 | 4.539 / 28.193 | 4.327 / 27.065 |
| aarch64 | 4.563 / 26.046 | 4.343 / 25.927 |

The blocked-model trial verifies input before and after releasing the loading
barrier. Neither trial clears OS file caches. Full quality, latency and memory
measurements are in [BENCHMARK.md](BENCHMARK.md) /
[Chinese](BENCHMARK.CN.md).

Automatic, fixed vertical and fixed horizontal layout remain presentation-only
settings shared by both adapters. Framework checks preserve personal settings
and user dictionaries. Earlier checks below retain their original dates and
scope; they are not substituted for this version's validation. Automated input
contexts do not establish application focus, candidate positioning or visual
appearance in every application and desktop environment.

## v2.5.0 Validation

The 2026-10-29 (UTC+8) validation uses the released v2.5.0 engine and
lexicon inputs. The shared neural graph is unchanged; the short-word tree
and dictionary frequency/transition evidence have been updated.

Both Ubuntu 26.04.1 x86_64 and aarch64 pass 924 core tests, 69 final-Tab
contract checks, ten settings tests, simplified/traditional static and
ready-neural candidate matrices, and isolated IBus/Fcitx 5 input checks.
Native model-score, UTF-16, cache, cancellation, dictionary-path and service
lifecycle checks pass on both architectures. Production foreground/background
budgets remain 100/120 ms, independently of deadline-free corpus evaluation.

All four full-corpus suites pass on both architectures without relaxing the
quality gates. Fresh-process input checks also pass, each with 41 keys:

| Architecture | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) |
| --- | ---: | ---: |
| x86_64 | 4.361 / 31.775 | 4.926 / 28.153 |
| aarch64 | 4.869 / 25.245 | 4.210 / 26.484 |

The blocked-model check holds initialization until input and commit checks
finish, then verifies input after loading resumes. These trials do not clear
the operating system's file cache.

Automatic, fixed vertical and fixed horizontal layout settings remain shared
by both adapters. The settings, display-wrapping and shortcut regressions are
retained; none of these settings changes the engine's ranking or commit text.
These tests do not establish a compositor-independent way of reversing the
candidate order according to the panel's position above or below the cursor.

Native quality measurements are recorded in [BENCHMARK.md](BENCHMARK.md) /
[Chinese](BENCHMARK.CN.md). Earlier installed-desktop checks below retain
their own dates and inputs; they are not substituted for this version's
isolated framework tests. The validation does not restart the active desktop
input method or replace personal settings and user dictionaries.

## v2.1.0 Validation

The 2026-10-25 (UTC+8) validation uses the released Windows engine and
Cassotis Lexicon v2.4.0 inputs, including the revised benchmark readings and
Taiwan-form traditional dictionary. The model files are unchanged.

On both Ubuntu 26.04.1 x86_64 and aarch64, 916 core tests, 69 final-Tab projection checks,
SC/TC static and ready-neural candidate checks, isolated IBus/Fcitx 5 checks,
and native next-character query, cache and cancellation checks pass. The new
query interface is available to both foreground and background model views.
Nine GTK settings tests and control-client integration checks also pass. New
coverage includes corpus-prior ranking, short-phrase margin boundaries,
UTF-8/UTF-16/GBK frequency imports, SQLite rollback/persistence, cross-context
cache invalidation and retaining custom phrases when clearing learned data.

Fresh-process input checks passed on both architectures, each with 41 keys:

| Architecture | Process-cold first / maximum key (ms) | Blocked-model first / maximum key (ms) |
| --- | ---: | ---: |
| x86_64 | 3.992 / 30.558 | 3.994 / 28.223 |
| aarch64 | 3.986 / 27.729 | 4.277 / 27.844 |

These tests do not drop OS file caches. Blocked-model tests deliberately hold
model initialization and verify input again after releasing it. The text/next-character/query
ABI checks also verify independent 100 ms foreground, 120 ms background and
deadline-free test views, including supplementary-plane characters and the
traditional-to-simplified query mapping.

All four deadline-free corpus suites passed on both architectures. Long
Top1/Top2 are 13,435/14,314 on x86_64 and 13,435/14,313 on aarch64, out of
16,300. Context-enabled short Top1/Top2 are 63,455/64,423 and 63,454/64,423
out of 65,000. Short completion hits 10,512/12,831 and 10,513/12,831;
long continuation hits 3,876/16,300 and 3,883/16,300, saving 9,576 and 9,591
keys. Accuracy requirements were not relaxed.
Full measurements are in [BENCHMARK.md](BENCHMARK.md) /
[Chinese](BENCHMARK.CN.md).

Both architectures' Debian and portable validation packages contain the frozen SC/TC
databases and one verified model. Staged artifact checks, native inference,
settings and third-party notice checks pass. Installed-package validation passed:

| Platform | Verified checks |
| --- | --- |
| Ubuntu 26.04.1 x86_64 and aarch64, GNOME Wayland | Upgrade of the preceding 2.1.0 development installation, removal/reinstallation and unchanged personal dictionary/preferences; 31 input checks in each IBus/Fcitx 5, GTK 3/4, Wayland/XWayland combination (248 checks per architecture) |
| SteamOS 3.8.14 x86_64, KDE X11, IBus 1.5.32 | User-directory upgrade, uninstall/reinstall, discovery, settings launcher and 32 GTK input checks; personal dictionary/preferences and mount options unchanged, with no system installation |

The installed-input checks cover the effect of imported frequencies on actual
candidate selection, Taiwan-form candidates, traditional Tab completion and
switching back to simplified input, alongside punctuation, shuangpin, U/I/V
input, English recognition and custom phrases. Import tests use an isolated
synthetic dictionary, not personal exports. The SteamOS
check uses the existing desktop mount configuration; it is not a new read-only
mount test or a SteamOS Fcitx 5/game-mode claim.

A follow-up upgrade regression verifies the actual base database file descriptors
with stale user-directory copies still present. It covers system/relocated and
user installations, separate XDG data, symlinked homes/runtimes/launchers,
development fallback, environment and command-line overrides, and missing
explicit paths. Package validation also starts the staged executable without
dictionary overrides and checks both SC/TC paths. Personal data remains separate.
The corpus measurements above used explicit versioned databases; this path-only
fix does not change those dictionaries, models or ranking algorithms.

These results cover the v2.1.0 release inputs and the follow-up dictionary-path
fix described above. Earlier architecture or desktop results below retain their
historical scope; they are not substituted for the checks above. Upgrades refresh
the input framework; an application that was already open may need to be closed
normally and reopened to reconnect. Save any unsent text first.

## v2.0.0 Validation

The 2026-10-17 (UTC+8) alignment uses the released Cassotis IME and Cassotis
Lexicon v2.2.0 tags, fresh schema-24 dictionaries and corrected case readings.
All four complete corpus suites pass the accuracy and memory requirements on
both architectures without search, model or completion wall-clock deadlines.
Accuracy and latency come from the same queries, using eight model threads.
Latency is reported rather than tested against the superseded timed-run ceilings.
Production foreground/background model budgets remain 100/120 ms. The earlier
timed x86_64 long-sentence run scored 37 fewer Top1 and 36 fewer Top2 than its
deadline-free run and missed the original production accuracy floors. Passing
the deadline-free corpus suite does not remove that production limitation.
These budgets are not ceilings on whole-query or end-to-end key latency.
Measurements are in [BENCHMARK.md](BENCHMARK.md) /
[Chinese](BENCHMARK.CN.md).

| Platform | Current checks |
| --- | --- |
| Ubuntu 26.04.1 x86_64 and aarch64, GNOME Wayland hosts | 887 core tests and 69 final-Tab projection checks per architecture; six settings tests, candidate-layout and shortcut regressions |
| Both architectures | SC/TC incremental and whole-input candidate checks in static and ready-neural modes; ambiguous nasal boundaries, explicit apostrophes, double Pinyin, partial selection and undo |
| Both architectures | Isolated IBus normal/debug/disabled-shortcut checks and Fcitx 5 adapter checks, including Shift punctuation, U/I/V quick input, decimal periods and English/raw selection |
| Both architectures | Full deadline-free long/short candidate and completion suites, with the earlier x86_64 production limitation noted above; blocked model initialization, independent process-cold input, idle-memory reclamation and native math ABI checks |
| Both architectures | Three fresh-process replays of 500 cases with different argument/environment layouts; all candidate/completion traces identical within each architecture |

The packaging pipeline strips staging copies only, preserves the tested build
output, and uses XZ for Debian payloads. It checks dictionary and model hashes,
retired-model absence, both framework adapters, and portable install/uninstall
in a staging root. These checks do not replace installed-desktop testing.

The installed-package desktop matrix and SteamOS tests below were performed
before this final engine/dictionary alignment. They are retained with their
original scope, not claimed as new tests of these final packages. The current
isolated checks do not restart the user's active desktop input method.

### Earlier v2.1.0 Alignment

The 2026-10-14 alignment against v2.1.0 passed all four complete benchmark
groups, 869 core tests, 69 final-Tab checks, isolated framework checks and
cold-start/idle-memory tests on both architectures. Its dictionaries and case
readings predate the final v2.2.0 updates, so those results do not replace the
current gate. The earlier measurements remain in the benchmark documents.

### Earlier v2.0.0 Desktop And Pre-Alignment Validation

Native follow-up testing on 2026-10-13/14 (UTC+8) uses the Cassotis IME and Cassotis Lexicon
v2.0.0 baseline, one shared character language model and schema-24 dictionaries.
All four complete benchmark groups passed on aarch64. The x86_64 production
long-sentence accuracy gate had not passed at that point; short-word and completion gates
passed. Foreground/background model budgets remain 100/120 ms. These budgets are not
ceilings on whole-query or end-to-end key latency. Accuracy, latency and memory
measurements are in [BENCHMARK.md](BENCHMARK.md) / [Chinese](BENCHMARK.CN.md).

| Platform | Verified checks |
| --- | --- |
| Ubuntu 26.04.1 x86_64 and aarch64, GNOME Wayland | 863 core tests and 69 final-Tab projection checks per architecture; full long/short candidate and completion suites with the x86_64 quality failure noted above; model score/cache/cancellation checks |
| Ubuntu x86_64 and aarch64 | Initial Debian v1.0.1-to-v2.0.0 upgrade and follow-up v2.0.0 reinstall, removal/reinstallation, discovery and unchanged personal-dictionary hashes; only the shared model remains installed |
| Ubuntu x86_64 and aarch64 | 24 input checks in each of eight installed-package IBus/Fcitx 5, GTK 3/4 and Wayland/XWayland combinations (192 checks per architecture), including ASCII punctuation exceptions and English/raw selection |
| Ubuntu x86_64 and aarch64 | Relocated user installation with a read-only system tree; both framework adapters, upgrade/removal and retained user data |
| SteamOS 3.8.14 x86_64, KDE X11, IBus 1.5.32 | Follow-up user-directory upgrade, uninstall/reinstall, discovery, settings launcher and 25 real GTK input checks, including ASCII punctuation and English/raw selection; user data and mount options unchanged |

The follow-up passed both architectures' SC/TC candidate checks in incremental
and whole-input, static and ready-neural modes, actual-dictionary prefix/undo
checks, 25-field settings round trips, blocked-model initialization, independent
process-cold trials and idle-memory checks. Standalone source builds passed on
both architectures. Cold-start checks do not flush OS file caches.

The initial port also passed SC/TC fuzzy-input checks across contexts/restarts
and three identical 500-case candidate replays. A separate 1,000-case long-input
sample on aarch64 found no per-key/whole-input candidate-list differences in
static or ready-neural mode. Those initial-port checks do not replace the
follow-up's complete-corpus quality gate or its recorded x86_64 failure.

The portable native library retains the established glibc math ABI rather than
requiring glibc 2.43 solely because of the build host. Its inference instructions
and constants are unchanged; native model tests and 500-case replays passed
after the compatibility rebuild. SteamOS installation required no `sudo`,
system-directory writes or filesystem-protection changes. Personal dictionary
hashes and mount options were unchanged. Read-only `/usr` enforcement was also
tested in Ubuntu namespaces. No SteamOS corpus-performance result is claimed.

SteamOS Fcitx 5 and Gaming Mode, Chromium/Electron, standalone GNOME X11
sessions and mixed-DPI candidate placement are not newly qualified by these
checks. Text-commit assertions do not replace visual placement tests. The
coverage below remains historical.

## v1.0.1 Punctuation Fix

The shared IBus/Fcitx 5 key mapping now converts resolved Shift+number-row
symbols before applying the selected punctuation mode. Chinese punctuation
with half-width characters produces `（` and `）` from Shift+9 and Shift+0.
English punctuation, ordinary digits and modified application shortcuts retain
their existing behavior.

Regression coverage includes both native adapters, all ten shifted number-row
symbols, half/full-width modes and Shift release after a composition commit.
Package qualification covers Ubuntu x86_64 and aarch64, both frameworks and
GTK 3/4 Wayland/XWayland clients, alongside upgrade and user-install checks.
The reported Arch Linux Obsidian/VS Code environment and SteamOS are not
newly qualified for this patch. Text assertions do not establish visual
candidate-placement correctness.

Models, dictionaries and ranking are unchanged from v1.0.0. The benchmark
tables and historical measurements below retain their original version and
date; no new corpus benchmark result is claimed for this punctuation patch.

## v1.0.0 Validation

The shared character-language-model update uses the v1.31.0 engine and
dictionary baseline. Native qualification and installed-package checks were
completed on 2026-10-04.

| Platform | Verified checks |
| --- | --- |
| Ubuntu 26.04.1 x86_64 and aarch64, GNOME Wayland | 543 core tests per architecture; complete long-sentence and short-word candidate suites; production and deadline-free long completion; short completion; cold-start, inference cancellation, repeatability and IPC recovery |
| Ubuntu x86_64 and aarch64 | Debian v0.9.1-to-v1.0.0 upgrade, removal/reinstallation, immediate GNOME discovery and unchanged personal-dictionary hashes |
| Ubuntu x86_64 and aarch64 | Installed-package GTK 3/4 input through IBus and Fcitx 5, with Wayland and XWayland clients: eight combinations per architecture |
| Ubuntu x86_64 and aarch64 | Relocated portable user installation with a read-only `/usr`, both native frameworks, upgrade/removal and retained user data |
| SteamOS 3.8.14 x86_64, KDE X11, IBus 1.5.32 | User installation/upgrade, uninstall/reinstall, source discovery, settings launcher, Chinese/traditional/Ziguang input, bare Shift and Shift-letter handling, English punctuation and Tab completion |

All four complete quality suites passed on both architectures. Production uses
a 100 ms foreground character-model budget and a separate 120 ms background
completion budget; neither is a ceiling on the whole query. Models load
asynchronously, and dictionary candidates remain available during initialization.
Accuracy, latency, cold-start and memory measurements are published in
[BENCHMARK.md](BENCHMARK.md) / [Chinese](BENCHMARK.CN.md).

SteamOS installation did not require `sudo`, system-directory writes or changes
to filesystem protection. Enforcement of a read-only `/usr` was also exercised
in Ubuntu namespaces. No SteamOS corpus-performance result is claimed.
SteamOS Fcitx 5 and Gaming Mode, Chromium/Electron, standalone GNOME X11
sessions and mixed-DPI candidate placement are not newly qualified by these
checks. Text-commit assertions do not replace visual candidate-placement checks.
Previous version coverage below remains historical.

## v0.9.1 Validation

The memory-maintenance update retains the v1.29.0 engine/data baseline and both
framework adapters. The following checks were completed on 2026-09-29.

| Platform | Verified checks |
| --- | --- |
| Ubuntu x86_64 and aarch64 | 507 core tests per architecture; complete long-sentence, short-word and completion suites; cold-start, IPC recovery and sustained resident-memory checks |
| Ubuntu x86_64 and aarch64 | Debian v0.9.0-to-v0.9.1 upgrade, removal/reinstallation, immediate GNOME discovery and unchanged personal-dictionary hashes |
| Ubuntu x86_64 and aarch64 | Installed-package GTK 3/4 input through IBus and Fcitx 5, using Wayland and XWayland clients: eight combinations per architecture |
| Ubuntu x86_64 and aarch64 | Relocated portable user installation with a read-only `/usr`, both native frameworks, upgrade/removal and retained user data |
| SteamOS 3.8.14 x86_64, KDE X11, IBus 1.5.32 | User installation/upgrade, uninstall/reinstall, source discovery, settings launcher, Chinese/traditional/Ziguang input, Shift shortcuts and Tab completion |

After 11,000 queries and six seconds of inactivity, engine RSS measured
495.8 MiB on x86_64 and 494.6 MiB on aarch64, without swap. Complete long/short
candidate accuracy did not decline relative to v0.9.0. The x86_64 production
completion run saved 977 keys versus 979 previously; this two-key difference is
an explicitly accepted v0.9.1 exception, not a change to the 50 ms runtime budget
or other quality gates. Measurements and scope are recorded in
[BENCHMARK.md](BENCHMARK.md) / [Chinese](BENCHMARK.CN.md).

SteamOS checks did not change filesystem protection; read-only `/usr` enforcement
was exercised separately in Ubuntu namespaces. SteamOS Fcitx 5 and Gaming Mode,
Chromium/Electron, standalone GNOME X11 sessions and mixed-DPI candidate placement
are not newly qualified by these checks. Text-commit assertions do not replace
visual candidate-placement checks. The v0.9.0 coverage below remains historical.

## v0.9.0 Validation

The v1.29.0 engine/dictionary port and Linux 60 ms short-context inference budget
use the following native and installed-package coverage. Full corpus measurements
were completed on 2026-09-28; each final package must also pass payload, lifecycle
and desktop checks from its recorded source revision before publication.

| Platform | Verified checks |
| --- | --- |
| Ubuntu x86_64 and aarch64 | 491 core tests per architecture; complete long-sentence, short-word and completion suites; blocked-model and process-cold input; IPC stress and restart recovery |
| Ubuntu x86_64 and aarch64 | Debian v0.8.0-to-v0.9.0 upgrade, removal/reinstallation, immediate GNOME discovery and unchanged personal-dictionary hashes |
| Ubuntu x86_64 and aarch64 | Installed-package GTK 3/4 input under IBus/Fcitx 5, each with Wayland and XWayland clients: eight combinations per architecture |
| Ubuntu x86_64 and aarch64 | Relocated portable user installation with a read-only `/usr`, native tests for both frameworks, upgrade/removal and retained user data |
| SteamOS 3.8.14 x86_64, KDE X11, IBus 1.5.32 | User installation/upgrade, uninstall/reinstall, source discovery, preferences launcher, ordinary/traditional/Ziguang input and Tab completion |

SteamOS testing did not change filesystem protection. This host currently has
a writable `/usr`; enforcement of a read-only `/usr` was tested separately in
the isolated Ubuntu namespaces. No SteamOS corpus benchmark was required.
The SteamOS Fcitx 5 and Gaming Mode combinations remain untested. The input
assertions do not establish candidate placement or mixed-DPI rendering correctness.
Aggregate quality results and timing scope are recorded in
[BENCHMARK.md](BENCHMARK.md#v090-native-measurements) and
[BENCHMARK.CN.md](BENCHMARK.CN.md#v090-原生实测).

Both Ubuntu hosts run GNOME Wayland with IBus 1.5.34-rc2 and Fcitx 5.1.19.
The final package checks include both frameworks and all eight GTK/backend
combinations per architecture. SteamOS acceptance uses the final x86_64 portable
bundle; it is not an additional corpus-performance qualification.

Chromium/Electron, standalone GNOME X11 sessions, Gaming Mode and mixed-DPI
candidate placement are not claimed as newly verified by these automated runs.
Framework-managed candidate rendering still needs application-specific manual
observation; a successful text-commit assertion is not a visual-placement test.

## Historical v0.8.0 Release Matrix

| Platform | IBus | Fcitx 5 | Status |
| --- | --- | --- | --- |
| Ubuntu 26.04.1 x86_64, GNOME, Wayland | Native adapter, real daemon and GTK 3/4 input | Native addon, official testfrontend and GTK 3/4 input | Framework matrix and package acceptance passed |
| Ubuntu 26.04.1 x86_64, GNOME, X11 | Expected from the same framework APIs | Expected from the same framework APIs | Not yet release-gated |
| Ubuntu 26.04.1 aarch64, GNOME, Wayland | Native adapter, real daemon and GTK 3/4 input | Native addon, official testfrontend and GTK 3/4 input | Framework matrix and package acceptance passed |
| SteamOS 3.8.14 x86_64, KDE, X11 | IBus 1.5.32, user-directory installation and real GTK input | Not installed on the test host | User install/upgrade/removal, settings and desktop input passed |
| Other distributions | Source build | Source build | Community-tested; no repackaged Debian binaries |

The x86_64 release-gated host uses Ubuntu 26.04.1, Linux 7.0.0-31,
Free Pascal 3.2.2, IBus
1.5.34-rc2, and Fcitx 5.1.19. Its automated desktop matrix was last completed
on 2026-09-18. Native ARM64 framework validation was completed on 2026-09-18
using Ubuntu 26.04.1, Linux 7.0.0-30, Free Pascal 3.2.2, IBus 1.5.34-rc2, and
Fcitx 5.1.19. These v1.27.0 qualification runs use the frozen schema-24
simplified/traditional dictionaries. Debian acceptance separately covers a
v0.7.0 upgrade, removal and fresh v0.8.0 installation, with byte-identical
user data and immediate GNOME input-source discovery. Installed base
dictionaries match the v1.27.0 hashes.

Both architecture qualification runs covered the core test suite, simplified/traditional
dictionary regressions, frozen corpus quality and memory measurements, neural-runtime
smokes, blocked-model cold start, IPC stress/restart recovery, and all five
automated IBus/Fcitx desktop matrix stages. Completion results and the remaining
small cross-architecture differences are recorded in [BENCHMARK.md](BENCHMARK.md)
and [BENCHMARK.CN.md](BENCHMARK.CN.md). Both complete completion tracks pass
their unchanged quality and latency gates.
Each binary release must separately pass the full gate from its exact source
revision. Application focus behavior outside the tested clients, candidate
placement, rendering and desktop appearance remain manual checklist items.

Real GTK 3 and GTK 4 entry fields were exercised through both IBus and Fcitx 5
on the GNOME Wayland hosts on 2026-09-18, using native Wayland and XWayland
clients. Native keyboard events verified Chinese
commit, raw Enter commit, bare Shift followed by an English period, and a
Shift-letter chord that must preserve Chinese mode. These input assertions
do not establish candidate placement or mixed-DPI rendering correctness.
XWayland client tests do not imply that a standalone GNOME X11 session was tested.

Both framework adapters are deliberately thin. Parsing, dictionaries,
ranking, completion, settings state, and user learning live in the same local
engine, so framework choice must not change candidate quality.

## Automated Framework Matrix

Coverage includes:

| Framework | Automated assertion |
| --- | --- |
| IBus | Per-user installation, settings state round-trip, real desktop-daemon input context, preedit, candidates, raw commit, debug-weight mode, engine restart recovery |
| Fcitx 5 | Per-user installation, official isolated native testfrontend key path, candidate and completion behavior, settings state, addon discovery and reload in the real desktop daemon |
| Shared engine | One socket service, shared simplified/traditional dictionaries, shared user learning, all seven pinyin modes |

## Manual Release Checks

Wayland prevents an SSH-launched process from reliably stealing focus. The
following remain explicit manual checks before publishing a release:

- Enable Cassotis from GNOME Settings and type in one GTK 3 and one GTK 4 app.
- Switch between IBus and Fcitx 5 and confirm the same candidate order.
- Exercise simplified/traditional, full pinyin, one shuangpin scheme, user
  learning/deletion, completion, and the settings launcher.
- Confirm candidate placement and scaling on the release desktop.

Floating status-window styling, a tray application, and product logging remain
outside the current Linux product scope.

Windows-style red pinyin warnings are not part of this release. Windows renders
them in its own candidate window. IBus supports text-color attributes, whereas
the native Fcitx 5 text-format API offers theme-defined highlighting rather than
an explicit warning color. Linux retains the framework's normal rendering and
does not promise consistent red warnings across desktops or client applications.

## Read-Only Systems And User Installation

The portable `--user` installer was exercised on Ubuntu x86_64 and aarch64 on
2026-09-17/18 with a read-only `/usr`, a separate writable HOME and an isolated
D-Bus/PID namespace. Both native frameworks passed input, completion and
shortcut tests using relocated runtime files and registration metadata.
Upgrade and removal retained the learned-word database. These checks do not
modify the user's active desktop session.

The portable bundle was also tested on a SteamOS 3.8.14 x86_64 host
(build 20260707.10, glibc 2.41), KDE X11, IBus 1.5.32 on 2026-09-17.
Install, upgrade, uninstall and reinstall wrote only to the desktop user's
writable directories and preserved the user database byte-for-byte. A real
GTK entry field verified Chinese commit, raw Enter commit, bare Shift followed
by an English period, a Shift-letter chord, traditional conversion and Tab
completion. Ziguang shuangpin additionally passed ordinary input and an `ong`
boundary case. The actual IBus preferences entry opened the settings window,
and the installer preserved the
selected English keyboard and other IBus input sources during refresh.
No system OpenCC was installed: this test exercised the bundle's private
OpenCC/MARISA libraries and conversion data, including their attribution files.
No filesystem protection was changed. Gaming Mode and Fcitx 5 on SteamOS remain
untested; the separate Ubuntu read-only namespace tests cover write protection.
SteamOS acceptance is limited to installation and actual usability. Corpus
quality and performance benchmarks run on the two Ubuntu hosts, not SteamOS.

A compatible IBus or Fcitx 5 and the remaining runtime libraries must already
be available. The installer refuses unsupported architectures,
missing/ABI-incompatible dependencies, non-writable or noexec runtime paths,
and conflicting installations before copying files. It never turns off OS
filesystem protection or lowers compiled framework version requirements.
See [portable user installation](BUILD.md#portable-user-installation).
