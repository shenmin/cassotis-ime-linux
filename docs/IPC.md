# Cassotis Engine IPC

This document defines protocol version 1.0 between `cassotis-engine`, the IBus
adapter, the Fcitx 5 adapter, and `cassotis-control`. Candidate and ranking
policy never crosses into an adapter.

## Transport

The engine listens on an owner-only Unix-domain socket at
`$XDG_RUNTIME_DIR/cassotis-ime/engine.sock`. Its directory is mode `0700` and
the socket is mode `0600`. The server holds an advisory lock on
`engine.sock.lock` while probing, removing a stale path, binding, and serving;
this prevents two adapters racing at cold start from creating split engine
instances.

The service accepts at most 16 clients. A single-threaded event loop buffers
partial frames per connection and dispatches complete requests serially, so a
slow peer cannot corrupt another connection's stream or concurrently enter the
Pascal engine/SQLite state. Context and buffered-byte counts are bounded.

All integers are little-endian, text is strictly validated UTF-8, and one
frame payload is limited to 16 MiB.

## Frame Header

Every frame starts with this fixed 44-byte header:

| Offset | Size | Field | Description |
| ---: | ---: | --- | --- |
| 0 | 4 | magic | ASCII `CSIM` |
| 4 | 2 | protocol major | Incompatible generation; currently `1` |
| 6 | 2 | protocol minor | Compatible revision; currently `0` |
| 8 | 2 | message type | Stable `TncIpcMessageType` ordinal |
| 10 | 2 | reserved | Zero |
| 12 | 4 | flags | Bit 0 response, bit 1 error |
| 16 | 8 | request id | Correlates one request/response |
| 24 | 8 | context id | Connection-local framework context |
| 32 | 8 | generation id | Rejects stale context operations |
| 40 | 4 | payload length | Bytes after the header |

The decoder consumes exactly one frame and leaves later frames buffered. An
incomplete frame is not an error; invalid magic/version/type/flags/length is.

## Message Types

Message ordinals are wire ABI and must not be reordered.

| Ordinal | Name | Direction/status |
| ---: | --- | --- |
| 1 | `hello` | Reserved for capability negotiation |
| 2 | `hello_ack` | Reserved response |
| 3 | `ping` | Request; opaque payload is echoed |
| 4 | `pong` | Response |
| 5 | `create_context` | Request |
| 6 | `destroy_context` | Request |
| 7 | `reset_context` | Request |
| 8 | `set_active` | Request |
| 9 | `set_surrounding` | Request |
| 10 | `process_key` | Request |
| 11 | `engine_result` | Response |
| 12 | `get_state` | Request/state response |
| 13 | `set_state` | Request/empty response |
| 14 | `shutdown` | Request/acknowledgement |
| 15 | `error` | Structured response |
| 16 | `clear_user_dictionary` | Request/empty response |
| 17 | `poll_result` | Request; asynchronous `engine_result` response |
| 18 | `get_preferences` | Empty request; full preferences response |
| 19 | `set_preferences` | Full preferences request; empty response |
| 20 | `import_user_words` | Absolute file path request; import counts response |
| 21 | `export_user_words` | Absolute output file path; exported row count |
| 22 | `forget_user_words` | Absolute selection file path; selected and removed counts |

`create_context`, `destroy_context`, `reset_context`,
`clear_user_dictionary`, and `poll_result` have empty payloads. Structured
payloads start with `u16 schema_version` and `u16 reserved`, except the full
preferences envelope below, which prefixes the compact state with its byte length,
and the raw UTF-8 import payload described below.

### Personal Word Frequency Import

`import_user_words` carries an absolute, NUL-free UTF-8 file path as its entire
payload, without a schema or string-length prefix. Its size is 1 to 4,096 bytes.
The service reads the file with the logged-in user's permissions and accepts
only regular files of at most 16 MiB. The formats and learning limits are
described in [Configuration](../CONFIGURATION.md) /
[Chinese](../CONFIGURATION.CN.md).

A successful response uses the same message ordinal and contains two decimal
integers separated by one tab: parsed entries and imported entries. Some parsed
entries can be rejected by the normal learning rules. The import commits in one
transaction, invalidates cached candidates and pending background results, and
resets composition contexts. Finish active input before importing. A failed
operation returns a structured error, not a partial success count.

The control client allows up to 120 seconds for the import response rather than
the ordinary 3.5-second request timeout. It must not retry automatically: a lost
acknowledgement does not prove that the transaction failed, and importing again
adds the frequencies again. Older engines reject ordinal 20; upgrade the
service and control client together.

The two newer operations use the same path encoding and extended response
timeout. Export writes a private UTF-8 file atomically, with a BOM and CRLF
line endings; the two response counts both equal the number of written rows.
The destination must be a regular file or a new path ending in `.csv`, `.tsv`
or `.txt`. Forget reads the selected word/reading pairs, rejects a malformed
selection, and removes matches in one transaction without adding penalties.
Repeating a deletion reports zero removed. Older servers reject these requests
without changing their database.

## Payload Primitives

| Type | Encoding |
| --- | --- |
| boolean | One byte, exactly `0` or `1` |
| `u16`, `u32`, `u64`, `i32` | Little-endian fixed-width integer |
| string | `u32` byte count followed by strict UTF-8 |

One string is limited to 1 MiB. Decoders reject truncation, trailing data,
unknown enum/flag values, non-zero reserved fields, and invalid UTF-8.

## Input Requests

`set_active` schema 1 contains one boolean. Schema 2 is used only when
activating a named client. It appends the nonempty program name as a
UTF-8 string (at most 1,024 bytes, no ASCII control bytes below 32).
A shared bridge without a program name uses schema 1. The engine uses
this identifier for mode selection, not as the context identifier.

`set_surrounding` contains a non-negative
`i32` cursor offset and one string. The cursor is measured in UTF-16 code
units, matching the engine's `UnicodeString`; adapters convert their native
cursor convention at this boundary.

`process_key` contains:

| Order | Type | Field |
| ---: | --- | --- |
| 1 | `u16` | framework-neutral special-key ordinal |
| 2 | `u16` | reserved |
| 3 | `u32` | Shift/Ctrl/Alt/Super/Caps/Num modifier mask |
| 4 | `u32` | framework scan code |
| 5 | `u32` | bit 0 release, bit 1 repeat |
| 6 | `u64` | monotonic timestamp in milliseconds |
| 7 | string | framework-decoded text |

Special key 50 opens the symbol picker from a framework menu. It does not
represent a physical key. Both the menu and the quick-input shortcut use
the same context and picker state.

## Engine Result

The schema-v4 result contains handled/selection/page/error fields and a result
flags byte followed by commit text, preedit text, normalized query, one-key
completion, error text, and at most 256 candidates. Result flag bit 0 is
`async_pending`: the ordinary key result is complete and immediately
renderable, while a bounded background completion request may still produce a
new completion row. Bit 1 is `completion_is_exact_tail`: the completion row
converts an already-typed exact suffix instead of predicting additional text.
Adapters retain the configured completion key label but omit the prediction
arrow for this fallback. Bit 2 requests letter selection keys (numeric quick
input); bit 3 requests an unlabelled candidate list. With neither set, selection
uses digits. Setting both is invalid. Schema 2 adds bit 4, `raw_input_selected`,
and a trailing `raw_input_candidate` string after the candidate array. Bit 5
indicates a Wubi code hint in the first candidate's annotation; it is display
metadata, not committed text. Schema 4 assigns bit 6 to the symbol picker.
Its query field carries the active category and page information, and its
completion row cycles categories. Bit 7 is reserved. The previously reserved
`u16` following the handled byte is now a mask of pronunciation hints,
bit 0 for the first candidate. Bits beyond the current page (maximum nine)
are invalid. Results without these extensions still use schema 3.
Decoders also accept schema 1 without the raw-input string
or bit, supplying empty/unselected raw input. Raw input may appear only on page
zero; selecting an empty raw slot is invalid. It is not a numbered Chinese
candidate and does not alter Chinese selection indexes or deletion permissions.
The adapter submits special-key ordinal 48 to select and commit raw input;
the service validates the context, generation and current raw slot before use.
For unlabelled rows, ordinal 49 carries a zero-based visible row in the scan-code
field (empty text, no modifiers). It selects that row before committing with
Space; this keeps literal digits available while typing an address.
Engine and adapters must be upgraded
together and restarted; older decoders reject new flags rather than treating
numeric-conversion input as candidate-selection keys.
Each candidate contains source, display kind, dictionary-weight/deletable
flags, final score, dictionary weight, fuzzy cost and rule mask, text, and
annotation. Sources are 0 rule, 1 user, 2 quick input, 3 Wubi, 4 emoji and
5 custom phrase. A quick-input annotation may contain a reading or a hint;
it is not part of the committed string.

Schema 3 appends a signed 32-bit preedit caret after all candidates. Offsets
count characters in the displayed Pinyin, not bytes in the original key
sequence. Earlier results and a value of -1 place the cursor at the end.
Fcitx 5 converts the offset to UTF-8 bytes.

Display kind is a one-byte enum with the following wire values:

| Value | Meaning |
| ---: | --- |
| 0 | Ordinary candidate |
| 1 | Language-model compound candidate |
| 2 | Selectable word-boundary prefix of a longer sentence candidate |

Unknown display kinds are rejected. Version 0.9.0 adds value 2 without changing
the candidate record layout. Older decoders reject results containing this
value, so the engine and framework adapters must be upgraded and restarted
together. Display kind is presentation metadata, not permission to delete or
learn a candidate; the engine retains selection and learning policy.

Adapters render only this result. A candidate is shown as deletable only when
the engine marks a persistent user candidate deletable.

When `async_pending` is set, an adapter polls with the same context and current
generation id. A `poll_result` response with `handled = false` means no result
is ready yet. A response with `handled = true` replaces the rendered state and
ends polling, whether the model accepted a completion or abstained. Adapters
use a bounded polling interval and discard the request after focus loss,
context reset, generation change, timeout, or transport failure.

## Engine State Schema 13

The current state payload is schema 14:

| Order | Type | Field |
| ---: | --- | --- |
| 1 | `u8` | input mode |
| 2 | `u8` | simplified/traditional dictionary |
| 3 | `u8` | pinyin scheme |
| 4 | `u8` | full-width, Chinese-punctuation, fuzzy, debug, decimal-period, English-recognition flags |
| 5 | `u32` | fuzzy-rule mask |
| 6 | `u8` | candidate paging-key scheme |
| 7 | `u8` | one-key-completion key |
| 8 | `u8` | page size, 3 through 9 |
| 9 | `u8` | reserved |
| 10 | 5 x shortcut | mode, punctuation, dictionary, width, settings |
| 11 | string | Half-width punctuation exceptions: unique ASCII punctuation, at most 32 characters |
| 12 | `u8` | Candidate layout: 0 automatic, 1 fixed vertical, 2 fixed horizontal |
| 13 | `u8` | Second/third selection: 0 off, 1 semicolon/apostrophe, 2 minus/equal, 3 brackets, 4 comma/period |
| 14 | `u8` | First/last character: 0 off, 1 brackets, 2 minus/equal, 3 comma/period, 4 semicolon/apostrophe |
| 15 | `u8` | Bit 0: mixed Wubi 86/full Pinyin; bit 1: Wubi context order. Other bits reserved. |
| 16 | `u8` | Learn and offer repeated continuations (0 off, 1 on). Earlier schemas default to on. |
| 17 | `u8` | Bit 0: emoji candidates; bit 1: expanded Double Pinyin display. Other bits reserved. |
| 18 | `u8` | Bit 0: automatic Wubi commit; bit 1: reading hints; bit 2: per-program mode memory. Other bits reserved. |
| 19 | string | Programs that default to English; up to 1,024 UTF-8 bytes, no ASCII control bytes below 32 |

One shortcut is `u16 key_code`, `u8` Shift/Ctrl/Alt mask, and a `u8 disabled`
boolean (0 or 1). A disabled shortcut retains its validated chord but neither
matches input nor conflicts with active shortcuts. Duplicate active or unsafe
shortcuts and a Tab paging/completion conflict are rejected. A standalone Ctrl (0x11,
no modifiers) is valid only for switching input mode. Ctrl and Shift taps
are resolved on release; an intervening key cancels the tap.

State decoders remain backward-compatible: schema 1 carries the first four
bytes, schema 2 adds fuzzy rules, and schema 3 adds paging/completion and five
shortcuts with a reserved `u16`. Schema 4 adds page size and debug mode.
Schema 5 uses each shortcut's formerly reserved zero byte for `disabled`;
older schemas still reject nonzero values there. Schema 6 adds flag bit 4
(`0x10`) for automatic decimal periods after directly typed digits. Old state
frames decode with this option enabled by default; older schemas reject the
new bit if present. Schema 7 adds English recognition at bit 5 (`0x20`) and
the punctuation string. Older state payloads default to English recognition
enabled and the Markdown punctuation preset. Schema 8 appends the candidate
layout; older payloads default to automatic, and values outside 0..2 are rejected.
Schema 9 appends the second/third selection setting; older payloads default
to off and values outside 0..1 are rejected.
Schema 10 appends the first/last character setting; it defaults to off for
earlier payloads. Schema 11 extends the selection enums and adds Wubi
flags. Older frames select Pinyin with Wubi context ordering enabled for
future use. Wubi requires simplified Chinese and full Pinyin. Duplicate
physical punctuation pairs are invalid; the settings UI and controller
resolve them in paging, second/third, first/last order before sending.
Schema 12 adds input memory. Schema 13 adds display flags: earlier payloads
enable emoji and keep the original Double Pinyin codes.
Schema 14 adds the program list and three switches. Earlier frames enable
Wubi auto-commit and reading hints, disable per-program mode memory and
use the default terminal list.
Layout is presentation-only: it does not change engine ranking or reset a
composition. Older schemas must not carry new
flags or trailing data. Other payload types except `set_active` and
engine results remain at schema 1.

Pinyin ordinals 0..7 are full pinyin, Microsoft, Xiaohe, Ziranma, Sogou, Ziguang,
Pinyin Jiajia and Zhineng ABC. Persisted settings are engine-owned and shared by both
frameworks. Changes that alter input interpretation clear active compositions.

## Full Preferences

`get_preferences` and `set_preferences` keep potentially large custom phrase
lists out of the compact state queried during typing. Their payload is a
little-endian `u32` state-byte count, the existing state payload (at most 1,024
bytes), and UTF-8 JSON occupying the remaining frame. The JSON is an ordered
array of `[shortcut, text]` or `[shortcut, text, as_candidate]` entries, limited to 1,024 entries, 32 ASCII letters
per shortcut and 4,096 UTF-16 units per text. JSON is limited to 16 MiB minus
1,024 bytes; malformed input is rejected before any preferences are changed.
The optional boolean defaults to false. Only single-line phrases without
tabs, up to four characters, can also take the first candidate slot.

`set_state` preserves stored custom phrases, including requests from older
clients. Only `set_preferences` replaces them. The CLI reads phrase JSON on
standard input rather than command-line arguments. A custom phrase result
contains a bounded single-line preview; the engine retains the literal text
for commitment. Neither adapter receives the entire phrase list during typing.

## Errors And Lifecycle

An error payload is `u32 error_code` plus one UTF-8 message. Current codes are
1001 invalid request, 1002 invalid payload, 1003 context/lifecycle failure,
and 1004 unimplemented request.

Wire context ids are connection-local. The service maps them to unique engine
contexts and destroys only that client's mappings on disconnect. Generation
ids never decrease within a context; stale requests and responses are
discarded. Adapters use bounded transport timeouts, reconnect after an engine
restart, recreate their context, and synchronize active/surrounding state.

Protocol major changes are rejected. A newer minor is rejected until explicit
negotiation is implemented. Pascal records are never copied to the wire, and
existing fields or enum ordinals must not be repurposed.
