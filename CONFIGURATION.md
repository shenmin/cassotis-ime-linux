# Configuration

[简体中文](CONFIGURATION.CN.md) | English

Cassotis keeps input settings in the shared per-user engine. IBus and Fcitx 5
therefore observe the same state and user dictionary. Open **Cassotis IME
Settings** from the desktop application list or from the framework's Cassotis
property menu.

## General

| Option | Values | Default | Meaning |
| --- | --- | --- | --- |
| Input mode | Simplified Chinese, Traditional Chinese, English | Simplified Chinese | Selects Chinese/English input and the active base dictionary. |
| Pinyin scheme | Full Pinyin; Microsoft, Xiaohe, Ziranma, Sogou, Ziguang, Pinyin Jiajia, or Zhineng ABC shuangpin | Full Pinyin | Changes only keyboard decoding; all schemes share recall, ranking, learning, and completion. |
| Wubi 86 mixed input | Optional scheme; simplified Chinese | Off | Type a Wubi code or full Pinyin in the same composition. |
| Wubi context ordering | On, off | On | Use preceding text to order ambiguous Wubi candidates; turn off to keep table order. |
| Reading hints | On, off | On | Annotate rare Wubi characters and single characters matched only through fuzzy Pinyin. |
| Start in English | Program names | Common terminals | Enter English in listed programs and restore the shared mode on leaving. |
| Remember each program's mode | On, off | Off | Remember the last mode for each named program until the engine exits. |
| Emoji | On, off | On | Show at most two emoji per page after matching words. They are committed without learning. |
| Expand Double Pinyin | On, off | Off | Display decoded syllables (e.g. Xiaohe `svji` as `sui ji`). Enter still submits the original keys. |
| Punctuation | Chinese, English | Chinese | Chooses full-width Chinese punctuation mapping or literal English punctuation. |
| Character width | Half width, full width | Half width | Converts printable ASCII characters when full-width mode is enabled. |
| Decimal period after digits | On, off | On | In Chinese punctuation mode, a period immediately after directly typed digits produces `.` instead of `。`. |
| Recognize English words, commit with Space | On, off | On | In full pinyin, shows recognized English raw text as an unnumbered candidate. |
| Half-width punctuation exceptions | ASCII punctuation characters | Markdown preset | Keeps selected symbols half width in Chinese punctuation and half-width character mode. |

The **Markdown preset** contains `-`, `#`, `*`, `+`, `_`, `=`, the backtick,
`~`, `[`, `]`, `<`, `>`, `|` and `@`. Parentheses, quotation marks, commas,
periods and backslashes are not part of this preset. Use **Clear exceptions**
for ordinary Chinese punctuation or enter your own set. Duplicate symbols are
removed. Switching to English punctuation or full-width characters disables
exceptions without discarding the saved set.

English recognition preserves original case. Its unnumbered candidate appears
only on the first page; Space commits the highlighted candidate, while `1`-`9`
still select the corresponding Chinese candidates. Arrow keys or a mouse click
can select raw input explicitly. The engine remembers the latest raw/Chinese
choice for that query separately from learned Chinese words. This feature does
not reinterpret shuangpin codes or U/I/V quick-input commands. Disable it in
Settings to keep ordinary pinyin selection behavior.

Changing the input mode, pinyin scheme, or fuzzy-pinyin rules clears an active
composition so existing keystrokes are never reinterpreted under another
scheme.

Full pinyin accepts `lue`/`nue` as aliases of `lve`/`nve`, and complete
`jv`/`qv`/`xv`, `jve`/`qve`/`xve`, `jvan`/`qvan`/`xvan` and
`jvn`/`qvn`/`xvn` syllables as aliases of their canonical `u` spelling.
An explicit apostrophe keeps syllables separate (`lu'e` is not `lve`). Partial-prefix
candidates still refer to the original keystrokes, and Enter commits that
original spelling unchanged.

### Per-application input modes

Under General, separate program names with commas or semicolons (for example,
`konsole,kitty`). Spaces are allowed. Clear the list to disable automatic
switching. The limit is 1,024 UTF-8 bytes. Remembered modes override the list
and are never written to disk. Switching manually in a listed application
does not change the shared mode.

The framework must identify the program. IBus GTK modules normally do;
some Wayland, XIM and Qt clients identify only a shared bridge. The
`@terminal` entry applies to unnamed fields the framework identifies as
terminals. Remove it to disable that fallback. Other unnamed applications
use the shared mode.

## Quick Input

### Symbol picker

Select 符号大全 from the input method menu or type `u` in Chinese mode and press
the completion key (default: Tab). In Double Pinyin or mixed Wubi, use
`Shift+U` first. The native candidate list keeps focus in the application.
Use Up/Down for categories, Left/Right for symbols and PgUp/PgDn for pages.
Click or use Space, Enter or a number to insert repeatedly. Press Esc to exit
or start typing letters. Recent symbols are kept only until the engine exits.

### Other commands

Before committing Pinyin, use Left/Right to move by syllable (by code for
Double Pinyin), Ctrl+Left/Right by letter, and Home/End to jump to either end.
Insert at the cursor or remove keys with Backspace and Delete. Use Shift+Left
or Shift+Right, Up or Down to change the selection. Cursor rendering depends
on the application's preedit support.

In full Pinyin, type a command directly. In double Pinyin or Wubi mixed input,
start with `Shift+U`, `Shift+I` or `Shift+V` to leave lowercase letters
available for ordinary input codes.

| Command | Content |
| --- | --- |
| `ufh` | Common symbols |
| `uxh` | Numbered markers |
| `usx` | Mathematical symbols |
| `ujt` | Arrows |
| `udw` | Units |
| `ubd` | Chinese punctuation |
| `urq` | Current date, time and weekday |
| `ubh` | Stroke input: horizontal h, vertical s, left-falling p, dot n, turn z. Type `uhs` directly for 十. |
| `ucz` | Component readings, allowing a partial last component. Type `uniuniuniu` for 犇. |
| `i123.45` / `v123.45` | Chinese numbers and uppercase currency amounts |

In numeric conversion mode, digit keys continue entering the number. Select
with the displayed letter labels (`a/b/c/d`), arrow keys and Space, or a
candidate click. These conversions need no language model and are not learned
as user words.

The default-on **Decimal period after digits** option makes the period key
produce `.` immediately after directly typed digits in Chinese punctuation
mode. It does not infer continuity from existing surrounding text. Navigation,
input-context changes and non-digit input restore ordinary Chinese periods;
candidate-selection digits do not count as directly typed numbers. English
punctuation mode is unchanged.

## Candidates

The candidate page size can be set from 3 through 9; the default is 9. The
**Appearance** page also offers three layouts, shared by IBus and Fcitx 5 and
preserved across restarts:

| Layout | Behavior |
| --- | --- |
| Automatic (default) | Short lists are horizontal; wide lists or a completion switch to vertical. |
| Fixed vertical | Candidates run top to bottom, with completion below them. Typing never switches orientation. |
| Fixed horizontal | Candidates stay side by side. Long text wraps within each item; Tab completion is the final item. |

Native panels have no common interface for a horizontal candidate row with an
independent completion row below it. Fixed horizontal mode therefore places
completion alongside candidates. Wrapping affects display only, not candidate
order, selection labels, paging, or committed text. Prefer fixed vertical for
frequent long sentences.

Fonts, colors, placement and scaling remain controlled by IBus/Fcitx and the
desktop theme; third-party panels may ignore the requested layout. Cassotis
does not draw or position a separate popup, or reverse candidates based on
whether it appears above or below the caret. The frameworks do not currently
give the engine reliable popup-placement feedback; guessing would risk
inconsistent selection behavior.

## Controlled Fuzzy Pinyin

Fuzzy pinyin is disabled by default. Individual initial/final pairs can be
enabled for `z/zh`, `c/ch`, `s/sh`, `l/n`, `f/h`, `r/l`, `an/ang`, `en/eng`,
`in/ing`, `ian/iang`, and `uan/uang`.

Contextual ranking remains available for single characters, words, phrases
and long sentences. Each respelled syllable carries a penalty. Long inputs
are decoded as typed first; a respelling must improve the sentence enough
to replace it. Names without context can still turn into common words.
Enable only the pairs you need.

With or without fuzzy Pinyin, the engine can try a single edit near an
unsegmentable part of a long sentence. It does not repair an unfinished
final syllable. After selecting a corrected prefix, use Backspace to recover
the original keys.

## Paging And Completion

Paging, second/third selection, and first/last character extraction can each
use one of four physical pairs: minus/equal, brackets, comma/period, or
semicolon/apostrophe. A pair has one owner: paging takes precedence, then
second/third selection, then character extraction. Settings removes pairs
already assigned above. Paging also supports `Shift+Tab/Tab`. One-key
completion supports either `Tab` or the backtick key. `Tab` cannot be assigned
to both paging and completion; the settings application resolves that conflict
before applying the state.

Hold Shift with the completion key to take only the next word instead of the whole hint. **Typing memory** can suggest how you usually continue a phrase. A sequence typed once stays in session memory; only repeated sequences are stored locally. Turning the option off stops both collection and suggestions from that memory. Switching it off does not delete saved counts. Clearing the user dictionary removes them along with other learned data.

After at least two complete syllables, dictionary and reliable transition
evidence can offer an immediate completion. The local language model may rerank
or extend it in the background; insufficient-confidence predictions stay hidden.
Completion is displayed separately from ordinary candidates and does not change
their order. Ordinary candidate selection remains available while the model works.

## Second/Third Selection Keys

The **Keys** page can assign a pair to the second/third candidate on the
current page. The default is off. With semicolon/apostrophe assigned,
an apostrophe during Chinese composition selects a candidate instead of
separating syllables; choose another pair if you use explicit separators. In Double
Pinyin, a semicolon that completes a valid pair still enters its final.
If that candidate does not exist, the key leaves the composition unchanged.
Outside composition and in U/I/V quick input, normal key handling is retained.

## First Or Last Character

In **Keys**, assign a free pair to commit just one character
of the highlighted Chinese candidate: with brackets, `[` takes its first character, `]` its
last. For example, with 你好 highlighted, the keys commit 你 and 好 respectively.
The rest of the composition is discarded; this does not teach the user
dictionary either the word or the extracted character. The setting is off by
default and unavailable when the brackets are assigned to candidate paging.
Outside a Chinese candidate list the brackets retain their usual behavior.

## Wubi 86 Mixed Input

Choose **五笔混输（86）** under General. Enter `wq` and press Space for 你,
or type ordinary full Pinyin. An eligible unique four-key code commits
automatically unless it can still be read as full Pinyin. Ambiguous codes
wait for selection. The completion row may offer a longer Wubi code after
two or three keys. Wubi selections update the current text context, not
Pinyin learning. The simplified/traditional shortcut does not change the
Wubi table. Choosing traditional Chinese in Settings switches to full Pinyin.

Under Keys, disable 五笔上屏 to turn off both unique four-key commits and
commits triggered by a fifth key. Continue typing an English word or
confirm the candidate with Space, a digit or punctuation.

## Custom Phrases

Add shortcuts and literal text on the **Custom Phrases** page, then click
**Apply**. Shortcuts contain 1–32 ASCII letters and are case-insensitive.
The list supports 1,024 entries with up to 4,096 UTF-16 code units per phrase.
In Chinese mode, an exact shortcut takes priority in the completion row;
press the configured `Tab` or backtick key to commit it. Full pinyin and all
seven shuangpin schemes match the keys actually typed, not decoded pinyin.

By default, numbered candidates and Space selection are unchanged. Mark a
single-line phrase of up to four characters without tabs as the first choice
to commit it with Space, shifting regular candidates down. Whitespace, newlines
and tabs are preserved; phrases are not converted between scripts or widths
and are not learned as ordinary user words. The panel shows only a bounded
single-line preview. Expansion is disabled in English mode and after choosing
a prefix word within the current composition.

Edit, delete or reorder entries; the first entry wins for duplicate shortcuts.
Import/export uses the same UTF-8 JSON format as the Windows version:

```json
[["ee", "嗯嗯", true], ["addr", "My usual address"], ["sig", "First line\nSecond line"]]
```

Import validates the entire file before asking to replace the editor list;
click **Apply** to persist it. Restoring defaults and clearing learned words
do not delete custom phrases. Use the page's Delete button instead. Phrases
are stored as settings in the user database, shared by both frameworks and
preserved across restarts.

## Function Shortcuts

| Action | Default |
| --- | --- |
| Chinese/English mode | `Shift` |
| Chinese/English punctuation | `Ctrl+.` |
| Simplified/Traditional dictionary | `Ctrl+Shift+T` |
| Half/full width | `Shift+Space` |
| Open settings | `Ctrl+Shift+F10` |

Each function shortcut can be enabled or disabled independently. Disabling
one preserves its configured key combination without consuming those keys;
the setting is shared by both frameworks and survives restart. Only enabled
shortcuts must be unique. A standalone key can be Shift or F1-F24. Ctrl alone
is also available for Chinese/English switching. A single modifier toggles on
release unless another key was pressed, so `Ctrl+C` still copies. IBus and
Fcitx 5 report the mode label and icon to the panel; desktop support varies.

## User Data And Diagnostics

The Advanced page can show engine scores in candidate annotations, open the
data directory, or clear the user dictionary after confirmation. Clearing the
user dictionary removes learned words and related preferences, including Tab
continuation feedback and imported frequencies, and cannot be undone. Custom
phrases are kept.

### Importing Word Frequencies

In Advanced, choose **Import word frequencies** (导入输入频次), read the warning,
then select a file containing your own typing statistics. This changes candidate
ranking immediately; it is not a replacement base dictionary and does not need
Apply. Use only statistics you trust. Reimporting the same file adds its counts
again; an import cannot be undone separately. Back up your user data with the
engine stopped if you need to restore it later.

Accepted formats include CSV, tab-separated text, and numbered text exports:

```text
实现,shixian,30
shiyan,实验,12
"测试","ceshi","5"
1. 输入法 — 20 次 — shurufa
```

For CSV/TSV, fields may be in any order; the count is optional and defaults to
one. ASCII/full-width commas and optionally quoted fields are accepted. Use
full pinyin, not abbreviations or Double Pinyin codes. Blank lines, `#` comments
and invalid rows are skipped. UTF-8, BOM-marked UTF-16 and GBK files up to 16 MiB
are supported.

Entries pass normal user-learning validation; a parsed row may still be rejected
if its text and reading do not match. Each row contributes at most 400 selections,
and the most frequent row for an input becomes its latest choice. The entire
import is one transaction; database errors roll it back. The result reports both
parsed and imported rows. It takes effect in IBus and Fcitx 5 and survives an
engine restart. Complete any pending composition before importing.

Imported counts do not count as recent manual selections: importing cannot
start the two-hour preference for a repeatedly selected word.

### Exporting And Removing Learned Words

In **Advanced**, choose **Export user words** (导出用户词库) to save the
eligible learned words as UTF-8 CSV with a BOM. Each row has the word,
full pinyin and count. The same format can be imported again. This is a
word list, not a full database backup: single-character recency, context
history, completion feedback and custom phrases are not exported.

Choose **Manage user words** (管理用户词) to search by word or the start of
its pinyin. Select one or more rows and confirm deletion. This forgets
the selected word and reading, including its counts and associated choices;
it neither deletes a base dictionary entry nor penalizes it. Both input
frameworks see the change.

Default paths follow the XDG base-directory specification:

```text
~/.local/share/cassotis-ime/user_dict.db
~/.local/share/cassotis-ime/dict_sc.db
~/.local/share/cassotis-ime/dict_tc.db
$XDG_RUNTIME_DIR/cassotis-ime/engine.sock
```

System packages place read-only base dictionaries under
`/usr/share/cassotis-ime/`; a per-user dictionary at the path above takes
precedence. Learned data is never removed by package or portable uninstall.
