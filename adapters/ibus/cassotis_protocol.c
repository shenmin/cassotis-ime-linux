#include "cassotis_protocol.h"

#include <string.h>

#define CASSOTIS_PROTOCOL_MAJOR 1U
#define CASSOTIS_PROTOCOL_MINOR 0U
#define CASSOTIS_PAYLOAD_SCHEMA 1U
#define CASSOTIS_ENGINE_STATE_FUZZY_SCHEMA 2U
#define CASSOTIS_ENGINE_STATE_SHORTCUTS_SCHEMA 3U
#define CASSOTIS_ENGINE_STATE_DEBUG_SCHEMA 4U
#define CASSOTIS_ENGINE_STATE_DECIMAL_SCHEMA 6U
#define CASSOTIS_ENGINE_STATE_SCHEMA 14U
#define CASSOTIS_MIN_PAGE_SIZE 3U
#define CASSOTIS_DEFAULT_PAGE_SIZE 9U
#define CASSOTIS_MAX_PAGE_SIZE 9U
#define CASSOTIS_MAX_CANDIDATES 256U
#define CASSOTIS_MAX_TEXT_BYTES (1024U * 1024U)
#define CASSOTIS_STATE_FLAG_FULL_WIDTH 0x01U
#define CASSOTIS_STATE_FLAG_PUNCTUATION_FULL_WIDTH 0x02U
#define CASSOTIS_STATE_FLAG_FUZZY_PINYIN_ENABLED 0x04U
#define CASSOTIS_STATE_FLAG_DEBUG_MODE 0x08U
#define CASSOTIS_STATE_FLAG_DECIMAL_PERIOD 0x10U
#define CASSOTIS_STATE_FLAG_AUTO_ENGLISH 0x20U
#define CASSOTIS_STATE_KNOWN_FLAGS                                      \
    (CASSOTIS_STATE_FLAG_FULL_WIDTH |                                  \
     CASSOTIS_STATE_FLAG_PUNCTUATION_FULL_WIDTH |                      \
     CASSOTIS_STATE_FLAG_FUZZY_PINYIN_ENABLED |                        \
     CASSOTIS_STATE_FLAG_DEBUG_MODE | CASSOTIS_STATE_FLAG_DECIMAL_PERIOD | \
     CASSOTIS_STATE_FLAG_AUTO_ENGLISH)
#define CASSOTIS_ENGINE_RESULT_FLAG_ASYNC_PENDING 0x01U
#define CASSOTIS_ENGINE_RESULT_FLAG_EXACT_TAIL 0x02U
#define CASSOTIS_ENGINE_RESULT_FLAG_LETTER_KEYS 0x04U
#define CASSOTIS_ENGINE_RESULT_FLAG_UNLABELLED 0x08U
#define CASSOTIS_ENGINE_RESULT_FLAG_RAW_SELECTED 0x10U
#define CASSOTIS_ENGINE_RESULT_FLAG_FIRST_WUBI_HINT 0x20U
#define CASSOTIS_ENGINE_RESULT_FLAG_SYMBOL_PANEL 0x40U
#define CASSOTIS_ENGINE_RESULT_KNOWN_FLAGS \
    (CASSOTIS_ENGINE_RESULT_FLAG_ASYNC_PENDING | CASSOTIS_ENGINE_RESULT_FLAG_EXACT_TAIL | \
     CASSOTIS_ENGINE_RESULT_FLAG_LETTER_KEYS | CASSOTIS_ENGINE_RESULT_FLAG_UNLABELLED | \
     CASSOTIS_ENGINE_RESULT_FLAG_RAW_SELECTED | CASSOTIS_ENGINE_RESULT_FLAG_FIRST_WUBI_HINT | \
     CASSOTIS_ENGINE_RESULT_FLAG_SYMBOL_PANEL)
#define CASSOTIS_SHORTCUT_KNOWN_MODIFIERS                               \
    (CASSOTIS_MODIFIER_SHIFT | CASSOTIS_MODIFIER_CONTROL |             \
     CASSOTIS_MODIFIER_ALT)

typedef struct {
    const guint8 *data;
    gsize length;
    gsize offset;
    GError **error;
} PayloadReader;

G_DEFINE_QUARK(cassotis-protocol-error-quark, cassotis_protocol_error)

void cassotis_engine_state_init_defaults(CassotisEngineState *state)
{
    g_return_if_fail(state != NULL);
    memset(state, 0, sizeof(*state));
    state->input_mode = CASSOTIS_INPUT_CHINESE;
    state->dictionary_variant = CASSOTIS_DICTIONARY_SIMPLIFIED;
    state->pinyin_scheme = CASSOTIS_PINYIN_FULL;
    state->wubi_context_order = TRUE;
    state->tab_memory = TRUE;
    state->emoji_candidates = TRUE;
    state->wubi_auto_commit = TRUE;
    state->candidate_reading_hint = TRUE;
    g_strlcpy(state->english_programs,
              "@terminal,gnome-terminal,gnome-terminal-server,gnome-console,kgx,"
              "org.gnome.Console,ptyxis,konsole,xfce4-terminal,xterm,kitty,alacritty,wezterm-gui,foot,ghostty",
              sizeof(state->english_programs));
    state->punctuation_full_width = TRUE;
    state->decimal_period_after_digit = TRUE;
    state->auto_english = TRUE;
    g_strlcpy(state->punctuation_ascii_symbols, CASSOTIS_MARKDOWN_ASCII_SYMBOLS,
              sizeof(state->punctuation_ascii_symbols));
    state->candidate_page_size = CASSOTIS_DEFAULT_PAGE_SIZE;
    state->candidate_layout = CASSOTIS_LAYOUT_AUTO;
    state->candidate_page_key_scheme = CASSOTIS_PAGE_KEYS_MINUS_PLUS;
    state->one_key_completion_key = CASSOTIS_COMPLETION_TAB;
    state->second_third_candidate_keys = CASSOTIS_SECOND_THIRD_NONE;
    state->select_character_keys = CASSOTIS_SELECT_CHARACTER_NONE;
    state->shortcuts.input_mode_toggle.key_code = 0x10U;
    state->shortcuts.punctuation_toggle.key_code = 0xbeU;
    state->shortcuts.punctuation_toggle.modifiers =
        CASSOTIS_MODIFIER_CONTROL;
    state->shortcuts.dictionary_variant_toggle.key_code = (guint16)'T';
    state->shortcuts.dictionary_variant_toggle.modifiers =
        CASSOTIS_MODIFIER_SHIFT | CASSOTIS_MODIFIER_CONTROL;
    state->shortcuts.full_width_toggle.key_code = 0x20U;
    state->shortcuts.full_width_toggle.modifiers =
        CASSOTIS_MODIFIER_SHIFT;
    state->shortcuts.open_settings.key_code = 0x79U;
    state->shortcuts.open_settings.modifiers =
        CASSOTIS_MODIFIER_SHIFT | CASSOTIS_MODIFIER_CONTROL;
}

static void append_u8(GByteArray *buffer, guint8 value)
{
    g_byte_array_append(buffer, &value, 1);
}

static void append_u16(GByteArray *buffer, guint16 value)
{
    guint16 encoded = GUINT16_TO_LE(value);
    g_byte_array_append(buffer, (const guint8 *)&encoded, sizeof(encoded));
}

static void append_u32(GByteArray *buffer, guint32 value)
{
    guint32 encoded = GUINT32_TO_LE(value);
    g_byte_array_append(buffer, (const guint8 *)&encoded, sizeof(encoded));
}

static void append_i32(GByteArray *buffer, gint32 value)
{
    append_u32(buffer, (guint32)value);
}

static void append_u64(GByteArray *buffer, guint64 value)
{
    guint64 encoded = GUINT64_TO_LE(value);
    g_byte_array_append(buffer, (const guint8 *)&encoded, sizeof(encoded));
}

static void append_string(GByteArray *buffer, const gchar *value)
{
    gsize length = value != NULL ? strlen(value) : 0;
    g_return_if_fail(length <= CASSOTIS_MAX_TEXT_BYTES);
    append_u32(buffer, (guint32)length);
    if (length > 0)
        g_byte_array_append(buffer, (const guint8 *)value, length);
}

static void append_shortcut(GByteArray *buffer,
                            const CassotisShortcut *shortcut)
{
    append_u16(buffer, shortcut->key_code);
    append_u8(buffer, shortcut->modifiers);
    append_u8(buffer, shortcut->disabled ? 1U : 0U);
}

static void write_u16_at(GByteArray *buffer, gsize offset, guint16 value)
{
    guint16 encoded = GUINT16_TO_LE(value);
    memcpy(buffer->data + offset, &encoded, sizeof(encoded));
}

static void write_u32_at(GByteArray *buffer, gsize offset, guint32 value)
{
    guint32 encoded = GUINT32_TO_LE(value);
    memcpy(buffer->data + offset, &encoded, sizeof(encoded));
}

static void write_u64_at(GByteArray *buffer, gsize offset, guint64 value)
{
    guint64 encoded = GUINT64_TO_LE(value);
    memcpy(buffer->data + offset, &encoded, sizeof(encoded));
}

static guint16 read_u16_at(const guint8 *data, gsize offset)
{
    guint16 encoded;
    memcpy(&encoded, data + offset, sizeof(encoded));
    return GUINT16_FROM_LE(encoded);
}

static guint32 read_u32_at(const guint8 *data, gsize offset)
{
    guint32 encoded;
    memcpy(&encoded, data + offset, sizeof(encoded));
    return GUINT32_FROM_LE(encoded);
}

static guint64 read_u64_at(const guint8 *data, gsize offset)
{
    guint64 encoded;
    memcpy(&encoded, data + offset, sizeof(encoded));
    return GUINT64_FROM_LE(encoded);
}

static GByteArray *build_frame(CassotisMessageType message_type,
                               guint64 request_id,
                               guint64 context_id,
                               guint64 generation_id,
                               GByteArray *payload)
{
    gsize payload_length = payload != NULL ? payload->len : 0;
    GByteArray *frame = g_byte_array_sized_new(
        CASSOTIS_IPC_HEADER_SIZE + payload_length);
    g_byte_array_set_size(frame, CASSOTIS_IPC_HEADER_SIZE);
    memcpy(frame->data, "CSIM", 4);
    write_u16_at(frame, 4, CASSOTIS_PROTOCOL_MAJOR);
    write_u16_at(frame, 6, CASSOTIS_PROTOCOL_MINOR);
    write_u16_at(frame, 8, (guint16)message_type);
    write_u16_at(frame, 10, 0);
    write_u32_at(frame, 12, 0);
    write_u64_at(frame, 16, request_id);
    write_u64_at(frame, 24, context_id);
    write_u64_at(frame, 32, generation_id);
    write_u32_at(frame, 40, (guint32)payload_length);
    if (payload_length > 0)
        g_byte_array_append(frame, payload->data, payload_length);
    if (payload != NULL)
        g_byte_array_unref(payload);
    return frame;
}

static GByteArray *new_payload(void)
{
    GByteArray *payload = g_byte_array_new();
    append_u16(payload, CASSOTIS_PAYLOAD_SCHEMA);
    append_u16(payload, 0);
    return payload;
}

static GByteArray *new_payload_with_schema(guint16 schema)
{
    GByteArray *payload = g_byte_array_new();
    append_u16(payload, schema);
    append_u16(payload, 0);
    return payload;
}

GByteArray *cassotis_protocol_build_word_file_request(CassotisMessageType type,
    guint64 request_id, const gchar *path)
{
    GByteArray *payload;
    if ((type != CASSOTIS_MESSAGE_IMPORT_USER_WORDS && type != CASSOTIS_MESSAGE_EXPORT_USER_WORDS &&
         type != CASSOTIS_MESSAGE_FORGET_USER_WORDS) ||
        path == NULL || path[0] != '/' || strlen(path) > 4096 ||
        !g_utf8_validate(path, -1, NULL))
        return NULL;
    payload = g_byte_array_new();
    g_byte_array_append(payload, (const guint8 *)path, strlen(path));
    return build_frame(type, request_id, 0, 0, payload);
}

GByteArray *cassotis_protocol_build_empty_request(
    CassotisMessageType message_type,
    guint64 request_id,
    guint64 context_id,
    guint64 generation_id)
{
    return build_frame(message_type, request_id, context_id, generation_id,
                       NULL);
}

static gboolean valid_program_text(const gchar *text)
{
    if (strlen(text) > CASSOTIS_PROGRAM_LIST_BYTES || !g_utf8_validate(text, -1, NULL))
        return FALSE;
    for (const gchar *p = text; *p; ++p)
        if ((guchar)*p < 0x20)
            return FALSE;
    return TRUE;
}

GByteArray *cassotis_protocol_build_set_active_request(
    guint64 request_id,
    guint64 context_id,
    guint64 generation_id,
    gboolean active,
    const gchar *program)
{
    gboolean named = active && program && *program && valid_program_text(program);
    GByteArray *payload = named ? new_payload_with_schema(2) : new_payload();
    append_u8(payload, active ? 1 : 0);
    if (named)
        append_string(payload, program);
    return build_frame(CASSOTIS_MESSAGE_SET_ACTIVE, request_id, context_id,
                       generation_id, payload);
}

GByteArray *cassotis_protocol_build_set_surrounding_request(
    guint64 request_id,
    guint64 context_id,
    guint64 generation_id,
    gint32 cursor_offset,
    const gchar *text)
{
    g_return_val_if_fail(cursor_offset >= 0, NULL);
    GByteArray *payload = new_payload();
    append_i32(payload, cursor_offset);
    append_string(payload, text != NULL ? text : "");
    return build_frame(CASSOTIS_MESSAGE_SET_SURROUNDING, request_id,
                       context_id, generation_id, payload);
}

GByteArray *cassotis_protocol_build_process_key_request(
    guint64 request_id,
    guint64 context_id,
    guint64 generation_id,
    CassotisSpecialKey special_key,
    guint32 modifiers,
    guint32 scan_code,
    gboolean is_release,
    gboolean is_repeat,
    guint64 timestamp_ms,
    const gchar *text)
{
    guint32 flags = (is_release ? 1U : 0U) | (is_repeat ? 2U : 0U);
    GByteArray *payload = new_payload();
    append_u16(payload, (guint16)special_key);
    append_u16(payload, 0);
    append_u32(payload, modifiers);
    append_u32(payload, scan_code);
    append_u32(payload, flags);
    append_u64(payload, timestamp_ms);
    append_string(payload, text != NULL ? text : "");
    return build_frame(CASSOTIS_MESSAGE_PROCESS_KEY, request_id, context_id,
                       generation_id, payload);
}

GByteArray *cassotis_protocol_build_set_state_request(
    guint64 request_id,
    const CassotisEngineState *state)
{
    guint8 flags = 0;
    GByteArray *payload;
    g_return_val_if_fail(state != NULL, NULL);
    payload = new_payload_with_schema(CASSOTIS_ENGINE_STATE_SCHEMA);
    append_u8(payload, (guint8)state->input_mode);
    append_u8(payload, (guint8)state->dictionary_variant);
    append_u8(payload, (guint8)state->pinyin_scheme);
    if (state->full_width_mode)
        flags |= CASSOTIS_STATE_FLAG_FULL_WIDTH;
    if (state->punctuation_full_width)
        flags |= CASSOTIS_STATE_FLAG_PUNCTUATION_FULL_WIDTH;
    if (state->decimal_period_after_digit)
        flags |= CASSOTIS_STATE_FLAG_DECIMAL_PERIOD;
    if (state->auto_english)
        flags |= CASSOTIS_STATE_FLAG_AUTO_ENGLISH;
    if (state->fuzzy_pinyin_enabled)
        flags |= CASSOTIS_STATE_FLAG_FUZZY_PINYIN_ENABLED;
    if (state->debug_mode)
        flags |= CASSOTIS_STATE_FLAG_DEBUG_MODE;
    append_u8(payload, flags);
    append_u32(payload, state->fuzzy_pinyin_rules);
    append_u8(payload, (guint8)state->candidate_page_key_scheme);
    append_u8(payload, (guint8)state->one_key_completion_key);
    append_u8(payload, state->candidate_page_size);
    append_u8(payload, 0);
    append_shortcut(payload, &state->shortcuts.input_mode_toggle);
    append_shortcut(payload, &state->shortcuts.punctuation_toggle);
    append_shortcut(payload, &state->shortcuts.dictionary_variant_toggle);
    append_shortcut(payload, &state->shortcuts.full_width_toggle);
    append_shortcut(payload, &state->shortcuts.open_settings);
    append_string(payload, state->punctuation_ascii_symbols);
    append_u8(payload, (guint8)state->candidate_layout);
    append_u8(payload, (guint8)state->second_third_candidate_keys);
    append_u8(payload, (guint8)state->select_character_keys);
    append_u8(payload, (state->wubi_mixed ? 1U : 0U) | (state->wubi_context_order ? 2U : 0U));
    append_u8(payload, state->tab_memory ? 1 : 0);
    append_u8(payload, (state->emoji_candidates ? 1 : 0) |
                       (state->shuangpin_full_pinyin ? 2 : 0));
    append_u8(payload, (state->wubi_auto_commit ? 1U : 0U) |
                       (state->candidate_reading_hint ? 2U : 0U) |
                       (state->remember_program_mode ? 4U : 0U));
    append_string(payload, state->english_programs);
    return build_frame(CASSOTIS_MESSAGE_SET_STATE, request_id, 0, 0,
                       payload);
}

GByteArray *cassotis_protocol_build_set_preferences_request(
    guint64 request_id, const CassotisEngineState *state, const gchar *phrases)
{
    GByteArray *compact, *payload;
    gsize length;
    if (phrases == NULL || !g_utf8_validate(phrases, -1, NULL))
        return NULL;
    length = strlen(phrases);
    if (length == 0 || length > CASSOTIS_CUSTOM_PHRASES_MAX_JSON)
        return NULL;
    compact = cassotis_protocol_build_set_state_request(request_id, state);
    if (compact == NULL)
        return NULL;
    payload = g_byte_array_new();
    append_u32(payload, compact->len - CASSOTIS_IPC_HEADER_SIZE);
    g_byte_array_append(payload, compact->data + CASSOTIS_IPC_HEADER_SIZE,
                        compact->len - CASSOTIS_IPC_HEADER_SIZE);
    g_byte_array_append(payload, (const guint8 *)phrases, length);
    g_byte_array_unref(compact);
    return build_frame(CASSOTIS_MESSAGE_SET_PREFERENCES, request_id, 0, 0, payload);
}

gboolean cassotis_protocol_decode_preferences(
    const guint8 *payload, gsize length, CassotisEngineState *state,
    gchar **phrases, GError **error)
{
    guint32 state_length;
    gsize json_length;
    *phrases = NULL;
    if (length < 4 || length > CASSOTIS_IPC_MAX_PAYLOAD)
        goto invalid;
    state_length = read_u32_at(payload, 0);
    if (state_length > 1024 || state_length > length - 4)
        goto invalid;
    json_length = length - 4 - state_length;
    if (json_length == 0 || json_length > CASSOTIS_CUSTOM_PHRASES_MAX_JSON ||
        !g_utf8_validate((const gchar *)payload + 4 + state_length, json_length, NULL))
        goto invalid;
    if (!cassotis_protocol_decode_engine_state(payload + 4, state_length, state, error))
        return FALSE;
    *phrases = g_strndup((const gchar *)payload + 4 + state_length, json_length);
    return TRUE;
invalid:
    g_set_error_literal(error, cassotis_protocol_error_quark(), 1,
                        "invalid preferences payload");
    return FALSE;
}

static gboolean set_reader_error(PayloadReader *reader, const gchar *message)
{
    g_set_error_literal(reader->error, cassotis_protocol_error_quark(), 1,
                        message);
    return FALSE;
}

static gboolean reader_require(PayloadReader *reader, gsize count)
{
    if (count > reader->length - reader->offset)
        return set_reader_error(reader, "truncated IPC payload");
    return TRUE;
}

static gboolean reader_u8(PayloadReader *reader, guint8 *value)
{
    if (!reader_require(reader, 1))
        return FALSE;
    *value = reader->data[reader->offset++];
    return TRUE;
}

static gboolean reader_u16(PayloadReader *reader, guint16 *value)
{
    if (!reader_require(reader, 2))
        return FALSE;
    *value = read_u16_at(reader->data, reader->offset);
    reader->offset += 2;
    return TRUE;
}

static gboolean reader_u32(PayloadReader *reader, guint32 *value)
{
    if (!reader_require(reader, 4))
        return FALSE;
    *value = read_u32_at(reader->data, reader->offset);
    reader->offset += 4;
    return TRUE;
}

static gboolean reader_i32(PayloadReader *reader, gint32 *value)
{
    guint32 encoded;
    if (!reader_u32(reader, &encoded))
        return FALSE;
    *value = (gint32)encoded;
    return TRUE;
}

static gboolean reader_string(PayloadReader *reader, gchar **value)
{
    guint32 length;
    if (!reader_u32(reader, &length))
        return FALSE;
    if (length > CASSOTIS_MAX_TEXT_BYTES)
        return set_reader_error(reader, "IPC string exceeds configured limit");
    if (!reader_require(reader, length))
        return FALSE;
    if (!g_utf8_validate((const gchar *)reader->data + reader->offset,
                         length, NULL))
        return set_reader_error(reader, "IPC string is not valid UTF-8");
    *value = g_strndup((const gchar *)reader->data + reader->offset, length);
    reader->offset += length;
    return TRUE;
}

static gboolean reader_header(PayloadReader *reader)
{
    guint16 schema;
    guint16 reserved;
    if (!reader_u16(reader, &schema) || !reader_u16(reader, &reserved))
        return FALSE;
    if (schema != CASSOTIS_PAYLOAD_SCHEMA || reserved != 0)
        return set_reader_error(reader, "unsupported IPC payload schema");
    return TRUE;
}

static gboolean reader_state_header(PayloadReader *reader, guint16 *schema)
{
    guint16 reserved;
    if (!reader_u16(reader, schema) || !reader_u16(reader, &reserved))
        return FALSE;
    if ((*schema < CASSOTIS_PAYLOAD_SCHEMA ||
         *schema > CASSOTIS_ENGINE_STATE_SCHEMA) ||
        reserved != 0)
        return set_reader_error(reader,
                                "unsupported engine state payload schema");
    return TRUE;
}

static gboolean reader_shortcut(PayloadReader *reader, guint16 schema,
                                CassotisShortcut *shortcut)
{
    guint8 reserved;
    if (!reader_u16(reader, &shortcut->key_code) ||
        !reader_u8(reader, &shortcut->modifiers) ||
        !reader_u8(reader, &reserved))
        return FALSE;
    if (reserved > 1 || (schema < 5U && reserved != 0) ||
        (shortcut->modifiers & ~CASSOTIS_SHORTCUT_KNOWN_MODIFIERS) != 0)
        return set_reader_error(reader, "invalid shortcut payload");
    shortcut->disabled = reserved != 0;
    return TRUE;
}

static gboolean shortcut_is_valid(const CassotisShortcut *shortcut)
{
    if (shortcut->key_code == 0)
        return FALSE;
    if (shortcut->key_code == 0x10U)
        return shortcut->modifiers == 0;
    if (shortcut->key_code == 0x11U || shortcut->key_code == 0x12U)
        return FALSE;
    return shortcut->modifiers != 0 ||
           (shortcut->key_code >= 0x70U && shortcut->key_code <= 0x87U);
}

static gboolean shortcuts_are_valid(const CassotisShortcutConfig *config)
{
    const CassotisShortcut *items[] = {
        &config->input_mode_toggle,
        &config->punctuation_toggle,
        &config->dictionary_variant_toggle,
        &config->full_width_toggle,
        &config->open_settings,
    };
    guint first;
    guint second;

    for (first = 0; first < G_N_ELEMENTS(items); ++first) {
        if (!(first == 0 && items[first]->key_code == 0x11U &&
              items[first]->modifiers == 0) && !shortcut_is_valid(items[first]))
            return FALSE;
        if (items[first]->disabled)
            continue;
        for (second = first + 1; second < G_N_ELEMENTS(items); ++second) {
            if (!items[second]->disabled &&
                items[first]->key_code == items[second]->key_code &&
                items[first]->modifiers == items[second]->modifiers)
                return FALSE;
        }
    }
    return TRUE;
}

gboolean cassotis_protocol_parse_header(const guint8 *data,
                                        gsize length,
                                        CassotisFrameHeader *header,
                                        GError **error)
{
    guint16 major;
    guint16 minor;
    guint16 reserved;
    if (data == NULL || header == NULL || length < CASSOTIS_IPC_HEADER_SIZE) {
        g_set_error_literal(error, cassotis_protocol_error_quark(), 1,
                            "truncated IPC frame header");
        return FALSE;
    }
    if (memcmp(data, "CSIM", 4) != 0) {
        g_set_error_literal(error, cassotis_protocol_error_quark(), 1,
                            "invalid IPC frame magic");
        return FALSE;
    }
    major = read_u16_at(data, 4);
    minor = read_u16_at(data, 6);
    reserved = read_u16_at(data, 10);
    if (major != CASSOTIS_PROTOCOL_MAJOR ||
        minor > CASSOTIS_PROTOCOL_MINOR || reserved != 0) {
        g_set_error_literal(error, cassotis_protocol_error_quark(), 1,
                            "unsupported IPC frame version");
        return FALSE;
    }
    header->message_type = read_u16_at(data, 8);
    header->flags = read_u32_at(data, 12);
    header->request_id = read_u64_at(data, 16);
    header->context_id = read_u64_at(data, 24);
    header->generation_id = read_u64_at(data, 32);
    header->payload_length = read_u32_at(data, 40);
    if (header->message_type == CASSOTIS_MESSAGE_INVALID ||
        header->message_type > CASSOTIS_MESSAGE_FORGET_USER_WORDS ||
        (header->flags & ~(CASSOTIS_IPC_FLAG_RESPONSE |
                           CASSOTIS_IPC_FLAG_ERROR)) != 0 ||
        header->payload_length > CASSOTIS_IPC_MAX_PAYLOAD) {
        g_set_error_literal(error, cassotis_protocol_error_quark(), 1,
                            "invalid IPC frame header fields");
        return FALSE;
    }
    return TRUE;
}

void cassotis_engine_result_clear(CassotisEngineResult *result)
{
    guint32 index;
    if (result == NULL)
        return;
    g_free(result->commit_text);
    g_free(result->preedit_text);
    g_free(result->query_text);
    g_free(result->completion_text);
    g_free(result->raw_input_candidate);
    g_free(result->error_text);
    for (index = 0; index < result->candidate_count; ++index) {
        g_free(result->candidates[index].text);
        g_free(result->candidates[index].comment);
    }
    g_free(result->candidates);
    memset(result, 0, sizeof(*result));
    result->selected_index = -1;
}

gboolean cassotis_protocol_decode_engine_result(
    const guint8 *payload,
    gsize payload_length,
    CassotisEngineResult *result,
    GError **error)
{
    PayloadReader reader = {payload, payload_length, 0, error};
    guint8 handled;
    guint8 result_flags;
    guint16 reserved16;
    guint16 schema;
    guint32 candidate_count;
    guint32 index;
    guint8 source;
    guint8 display_kind;
    guint8 has_weight;
    guint8 deletable;
    guint32 ignored_u32;
    gint32 ignored_i32;

    memset(result, 0, sizeof(*result));
    result->selected_index = -1;
    if (!reader_state_header(&reader, &schema) || !reader_u8(&reader, &handled) ||
        !reader_u16(&reader, &reserved16) ||
        !reader_u8(&reader, &result_flags) ||
        !reader_i32(&reader, &result->selected_index) ||
        !reader_i32(&reader, &result->page_index) ||
        !reader_i32(&reader, &result->page_count) ||
        !reader_u32(&reader, &result->error_code) ||
        !reader_string(&reader, &result->commit_text) ||
        !reader_string(&reader, &result->preedit_text) ||
        !reader_string(&reader, &result->query_text) ||
        !reader_string(&reader, &result->completion_text) ||
        !reader_string(&reader, &result->error_text) ||
        !reader_u32(&reader, &candidate_count))
        goto fail;
    if (schema > 4 || handled > 1 || (schema < 4 && reserved16 != 0) ||
        (reserved16 >> MIN(candidate_count, CASSOTIS_MAX_PAGE_SIZE)) != 0 ||
        (schema < 2 && (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_RAW_SELECTED)) ||
        (schema < 4 && (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_SYMBOL_PANEL)) ||
        (result_flags & (CASSOTIS_ENGINE_RESULT_FLAG_LETTER_KEYS |
                         CASSOTIS_ENGINE_RESULT_FLAG_UNLABELLED)) ==
            (CASSOTIS_ENGINE_RESULT_FLAG_LETTER_KEYS |
             CASSOTIS_ENGINE_RESULT_FLAG_UNLABELLED) ||
        (result_flags & ~CASSOTIS_ENGINE_RESULT_KNOWN_FLAGS) != 0 ||
        candidate_count > CASSOTIS_MAX_CANDIDATES) {
        set_reader_error(&reader, "invalid engine result fields");
        goto fail;
    }
    result->handled = handled != 0;
    result->async_pending =
        (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_ASYNC_PENDING) != 0;
    result->completion_is_exact_tail =
        (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_EXACT_TAIL) != 0;
    result->symbol_panel = (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_SYMBOL_PANEL) != 0;
    result->raw_input_selected =
        (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_RAW_SELECTED) != 0;
    result->selection_kind = (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_LETTER_KEYS)
        ? CASSOTIS_SELECTION_LETTERS
        : (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_UNLABELLED)
            ? CASSOTIS_SELECTION_UNLABELLED : CASSOTIS_SELECTION_DIGITS;
    result->candidate_count = candidate_count;
    result->candidates = g_new0(CassotisCandidate, candidate_count);
    for (index = 0; index < candidate_count; ++index) {
        CassotisCandidate *candidate = &result->candidates[index];
        if (!reader_u8(&reader, &source) ||
            !reader_u8(&reader, &display_kind) ||
            !reader_u8(&reader, &has_weight) ||
            !reader_u8(&reader, &deletable) ||
            !reader_i32(&reader, &candidate->score) ||
            !reader_i32(&reader, &candidate->dictionary_weight) ||
            !reader_i32(&reader, &ignored_i32) ||
            !reader_u32(&reader, &ignored_u32) ||
            !reader_string(&reader, &candidate->text) ||
            !reader_string(&reader, &candidate->comment))
            goto fail;
        if (source > (schema >= 3 ? 5 : 3) ||
            display_kind > CASSOTIS_CANDIDATE_SENTENCE_PREFIX ||
            has_weight > 1 || deletable > 1) {
            g_set_error(reader.error, cassotis_protocol_error_quark(), 1,
                        "invalid candidate fields at index %u "
                        "(source=%u display_kind=%u has_weight=%u "
                        "deletable=%u)",
                        index, source, display_kind, has_weight, deletable);
            goto fail;
        }
        candidate->has_dictionary_weight = has_weight != 0;
        candidate->has_quick_hint = source == 2;
        candidate->has_reading_hint = index < CASSOTIS_MAX_PAGE_SIZE && (reserved16 & (1U << index));
        candidate->has_wubi_hint = source == 3 ||
            (index == 0 && (result_flags & CASSOTIS_ENGINE_RESULT_FLAG_FIRST_WUBI_HINT) != 0);
        candidate->deletable = deletable != 0;
    }
    if (schema >= 2 && !reader_string(&reader, &result->raw_input_candidate))
        goto fail;
    result->preedit_caret = -1;
    if (schema >= 3 && (!reader_i32(&reader, &result->preedit_caret) ||
                        result->preedit_caret < -1 ||
                        result->preedit_caret > g_utf8_strlen(result->preedit_text, -1)))
        goto fail;
    if (reader.offset != reader.length ||
        (result->raw_input_selected && (!result->raw_input_candidate ||
                                       !*result->raw_input_candidate)) ||
        (result->raw_input_candidate && *result->raw_input_candidate &&
         result->page_index != 0)) {
        set_reader_error(&reader, "invalid raw selection or trailing bytes in engine result");
        goto fail;
    }
    return TRUE;

fail:
    cassotis_engine_result_clear(result);
    return FALSE;
}

/* Physical key pair IDs in the order - =, [ ], , ., ; ', or zero for none. */
void cassotis_resolve_candidate_keys(CassotisEngineState *state)
{
    static const guint8 page[] = {1, 2, 3, 0, 4};
    static const guint8 pick[] = {0, 4, 1, 2, 3};
    static const guint8 character[] = {0, 2, 1, 3, 4};
    if ((guint)state->candidate_page_key_scheme >= G_N_ELEMENTS(page) ||
        (guint)state->second_third_candidate_keys >= G_N_ELEMENTS(pick) ||
        (guint)state->select_character_keys >= G_N_ELEMENTS(character)) return;
    guint8 paging = page[state->candidate_page_key_scheme];
    if (paging && pick[state->second_third_candidate_keys] == paging)
        state->second_third_candidate_keys = CASSOTIS_SECOND_THIRD_NONE;
    guint8 chars = character[state->select_character_keys];
    if (chars && (chars == paging || chars == pick[state->second_third_candidate_keys]))
        state->select_character_keys = CASSOTIS_SELECT_CHARACTER_NONE;
}

gboolean cassotis_protocol_decode_engine_state(
    const guint8 *payload,
    gsize payload_length,
    CassotisEngineState *state,
    GError **error)
{
    PayloadReader reader = {payload, payload_length, 0, error};
    guint8 input_mode;
    guint8 dictionary_variant;
    guint8 pinyin_scheme;
    guint8 flags;
    guint16 schema;
    guint32 fuzzy_rules = 0;
    guint8 candidate_page_key_scheme;
    guint8 one_key_completion_key;
    guint8 candidate_page_size;
    guint8 candidate_layout = CASSOTIS_LAYOUT_AUTO;
    guint8 second_third_candidate_keys = CASSOTIS_SECOND_THIRD_NONE;
    guint8 select_character_keys = CASSOTIS_SELECT_CHARACTER_NONE;
    guint8 wubi_flags = 2, tab_memory = 1, display_flags = 1;
    guint8 options = 3;
    guint8 reserved_byte;
    guint16 reserved;

    g_return_val_if_fail(state != NULL, FALSE);
    cassotis_engine_state_init_defaults(state);
    candidate_page_key_scheme = (guint8)state->candidate_page_key_scheme;
    one_key_completion_key = (guint8)state->one_key_completion_key;
    candidate_page_size = state->candidate_page_size;
    reserved_byte = 0;
    reserved = 0;
    if (!reader_state_header(&reader, &schema) ||
        !reader_u8(&reader, &input_mode) ||
        !reader_u8(&reader, &dictionary_variant) ||
        !reader_u8(&reader, &pinyin_scheme) || !reader_u8(&reader, &flags))
        return FALSE;
    if (schema >= CASSOTIS_ENGINE_STATE_FUZZY_SCHEMA &&
        !reader_u32(&reader, &fuzzy_rules))
        return FALSE;
    if (schema >= CASSOTIS_ENGINE_STATE_SHORTCUTS_SCHEMA) {
        if (!reader_u8(&reader, &candidate_page_key_scheme) ||
            !reader_u8(&reader, &one_key_completion_key))
            return FALSE;
        if (schema >= CASSOTIS_ENGINE_STATE_DEBUG_SCHEMA) {
            if (!reader_u8(&reader, &candidate_page_size) ||
                !reader_u8(&reader, &reserved_byte) || reserved_byte != 0)
                return FALSE;
        } else if (!reader_u16(&reader, &reserved) || reserved != 0) {
            return FALSE;
        }
        if (!reader_shortcut(&reader, schema, &state->shortcuts.input_mode_toggle) ||
            !reader_shortcut(&reader, schema, &state->shortcuts.punctuation_toggle) ||
            !reader_shortcut(
                &reader, schema, &state->shortcuts.dictionary_variant_toggle) ||
            !reader_shortcut(&reader, schema, &state->shortcuts.full_width_toggle) ||
            !reader_shortcut(&reader, schema, &state->shortcuts.open_settings))
            return FALSE;
    }
    if (schema >= 7) {
        gchar *symbols = NULL;
        if (!reader_string(&reader, &symbols))
            return FALSE;
        gboolean valid = strlen(symbols) < sizeof(state->punctuation_ascii_symbols);
        for (const gchar *symbol = symbols; valid && *symbol; ++symbol)
            valid = g_ascii_ispunct(*symbol) && !strchr(symbol + 1, *symbol);
        if (valid)
            g_strlcpy(state->punctuation_ascii_symbols, symbols,
                      sizeof(state->punctuation_ascii_symbols));
        g_free(symbols);
        if (!valid)
            return set_reader_error(&reader, "invalid ASCII punctuation symbols");
    }
    if (schema >= 8 && !reader_u8(&reader, &candidate_layout))
        return FALSE;
    if (schema >= 9 && !reader_u8(&reader, &second_third_candidate_keys))
        return FALSE;
    if (schema >= 10 && !reader_u8(&reader, &select_character_keys))
        return FALSE;
    if (schema >= 11 && !reader_u8(&reader, &wubi_flags))
        return FALSE;
    if (schema >= 12 && !reader_u8(&reader, &tab_memory))
        return FALSE;
    if (schema >= 13 && !reader_u8(&reader, &display_flags))
        return FALSE;
    if (schema >= 14) {
        gchar *programs = NULL;
        if (!reader_u8(&reader, &options) || !reader_string(&reader, &programs))
            return FALSE;
        gboolean valid = options <= 7 && valid_program_text(programs);
        if (valid)
            g_strlcpy(state->english_programs, programs, sizeof(state->english_programs));
        g_free(programs);
        if (!valid)
            return set_reader_error(&reader, "invalid program or candidate settings");
    }
    if (input_mode > CASSOTIS_INPUT_ENGLISH ||
        dictionary_variant > CASSOTIS_DICTIONARY_TRADITIONAL ||
        pinyin_scheme > CASSOTIS_PINYIN_ZHINENGABC ||
        (flags & ~CASSOTIS_STATE_KNOWN_FLAGS) != 0 ||
        (schema == CASSOTIS_PAYLOAD_SCHEMA &&
         (flags & CASSOTIS_STATE_FLAG_FUZZY_PINYIN_ENABLED) != 0) ||
        (schema < CASSOTIS_ENGINE_STATE_DEBUG_SCHEMA &&
         (flags & CASSOTIS_STATE_FLAG_DEBUG_MODE) != 0) ||
        (schema < CASSOTIS_ENGINE_STATE_DECIMAL_SCHEMA &&
         (flags & CASSOTIS_STATE_FLAG_DECIMAL_PERIOD) != 0) ||
        (schema < 7 && (flags & CASSOTIS_STATE_FLAG_AUTO_ENGLISH) != 0) ||
        (fuzzy_rules & ~CASSOTIS_FUZZY_RULE_MASK) != 0 ||
        candidate_page_size < CASSOTIS_MIN_PAGE_SIZE ||
        candidate_page_size > CASSOTIS_MAX_PAGE_SIZE ||
        candidate_layout > CASSOTIS_LAYOUT_HORIZONTAL ||
        (schema < 11 && (candidate_page_key_scheme > CASSOTIS_PAGE_KEYS_SHIFT_TAB ||
                         second_third_candidate_keys > CASSOTIS_SECOND_THIRD_SEMICOLON_QUOTE ||
                         select_character_keys > CASSOTIS_SELECT_CHARACTER_BRACKETS)) ||
        second_third_candidate_keys > CASSOTIS_SECOND_THIRD_COMMA_PERIOD ||
        select_character_keys > CASSOTIS_SELECT_CHARACTER_SEMICOLON_QUOTE ||
        candidate_page_key_scheme > CASSOTIS_PAGE_KEYS_SEMICOLON_QUOTE ||
        display_flags > 3 || tab_memory > 1 || wubi_flags > 3 || ((wubi_flags & 1) &&
        (dictionary_variant != CASSOTIS_DICTIONARY_SIMPLIFIED || pinyin_scheme != CASSOTIS_PINYIN_FULL)) ||
        one_key_completion_key > CASSOTIS_COMPLETION_BACKTICK ||
        (candidate_page_key_scheme == CASSOTIS_PAGE_KEYS_SHIFT_TAB &&
         one_key_completion_key == CASSOTIS_COMPLETION_TAB) ||
        !shortcuts_are_valid(&state->shortcuts) ||
        reader.offset != reader.length)
        return set_reader_error(&reader, "invalid engine state payload");
    state->input_mode = (CassotisInputMode)input_mode;
    state->dictionary_variant =
        (CassotisDictionaryVariant)dictionary_variant;
    state->pinyin_scheme = (CassotisPinyinScheme)pinyin_scheme;
    state->wubi_mixed = (wubi_flags & 1) != 0;
    state->wubi_context_order = (wubi_flags & 2) != 0;
    state->tab_memory = tab_memory != 0;
    state->emoji_candidates = (display_flags & 1) != 0;
    state->shuangpin_full_pinyin = (display_flags & 2) != 0;
    state->wubi_auto_commit = (options & 1) != 0;
    state->candidate_reading_hint = (options & 2) != 0;
    state->remember_program_mode = (options & 4) != 0;
    state->fuzzy_pinyin_enabled =
        (flags & CASSOTIS_STATE_FLAG_FUZZY_PINYIN_ENABLED) != 0;
    state->fuzzy_pinyin_rules = fuzzy_rules;
    state->full_width_mode =
        (flags & CASSOTIS_STATE_FLAG_FULL_WIDTH) != 0;
    state->punctuation_full_width =
        (flags & CASSOTIS_STATE_FLAG_PUNCTUATION_FULL_WIDTH) != 0;
    state->decimal_period_after_digit =
        schema < CASSOTIS_ENGINE_STATE_DECIMAL_SCHEMA ||
        (flags & CASSOTIS_STATE_FLAG_DECIMAL_PERIOD) != 0;
    state->auto_english = schema < 7 || (flags & CASSOTIS_STATE_FLAG_AUTO_ENGLISH) != 0;
    state->candidate_page_size = candidate_page_size;
    state->candidate_layout = (CassotisCandidateLayout)candidate_layout;
    state->second_third_candidate_keys = (CassotisSecondThirdCandidateKeys)second_third_candidate_keys;
    state->select_character_keys = (CassotisSelectCharacterKeys)select_character_keys;
    state->candidate_page_key_scheme =
        (CassotisCandidatePageKeyScheme)candidate_page_key_scheme;
    state->one_key_completion_key =
        (CassotisOneKeyCompletionKey)one_key_completion_key;
    state->debug_mode =
        (flags & CASSOTIS_STATE_FLAG_DEBUG_MODE) != 0;
    cassotis_resolve_candidate_keys(state);
    if (state->select_character_keys != select_character_keys ||
        state->second_third_candidate_keys != second_third_candidate_keys)
        return set_reader_error(&reader, "conflicting candidate key pairs");
    return TRUE;
}

gboolean cassotis_protocol_decode_error(const guint8 *payload,
                                        gsize payload_length,
                                        guint32 *error_code,
                                        gchar **error_text,
                                        GError **error)
{
    PayloadReader reader = {payload, payload_length, 0, error};
    *error_code = 0;
    *error_text = NULL;
    if (!reader_header(&reader) || !reader_u32(&reader, error_code) ||
        !reader_string(&reader, error_text))
        return FALSE;
    if (reader.offset != reader.length) {
        g_free(*error_text);
        *error_text = NULL;
        return set_reader_error(&reader, "trailing bytes in error payload");
    }
    return TRUE;
}
