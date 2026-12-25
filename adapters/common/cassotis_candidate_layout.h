#ifndef CASSOTIS_CANDIDATE_LAYOUT_H
#define CASSOTIS_CANDIDATE_LAYOUT_H

#include <glib.h>

#include "cassotis_protocol.h"

/*
 * Native panels do not consistently constrain a horizontal lookup table.
 * Keep ordinary short lists horizontal, but use a conservative cell budget
 * before asking the desktop framework to render the row vertically.
 */
#define CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET 72U
#define CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD 3U

static inline gchar cassotis_candidate_selection_key(
    CassotisCandidateSelectionKind kind, guint32 index)
{
    if (kind == CASSOTIS_SELECTION_UNLABELLED)
        return '\0';
    if (kind == CASSOTIS_SELECTION_LETTERS)
        return index < 4U ? (gchar)('a' + index) : '\0';
    return index < 9U ? (gchar)('1' + index) : '\0';
}

static inline guint32 cassotis_candidate_display_cells(const gchar *text)
{
    const gchar *cursor = text != NULL ? text : "";
    guint32 cells = 0;

    while (*cursor != '\0') {
        gunichar value = g_utf8_get_char_validated(cursor, -1);
        if (value == (gunichar)-1 || value == (gunichar)-2)
            return CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET + 1U;
        cells += g_unichar_iswide(value) ? 2U : 1U;
        if (cells > CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET)
            return cells;
        cursor = g_utf8_next_char(cursor);
    }
    return cells;
}

static inline gboolean cassotis_candidate_row_requires_vertical(
    const CassotisEngineResult *result)
{
    guint32 index;
    guint32 cells = 0;

    if (result == NULL)
        return FALSE;
    if (result->raw_input_candidate != NULL && result->raw_input_candidate[0] != '\0') {
        cells = cassotis_candidate_display_cells(result->raw_input_candidate) +
                CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD;
        if (cells > CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET)
            return TRUE;
    }
    for (index = 0; index < result->candidate_count; ++index) {
        guint32 item_cells = cassotis_candidate_display_cells(
            result->candidates[index].text);
        if (result->candidates[index].has_reading_hint)
            item_cells += 2 + cassotis_candidate_display_cells(result->candidates[index].comment);
        if (item_cells > CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET)
            return TRUE;
        if (cells > CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET -
                        CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD)
            return TRUE;
        cells += CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD;
        if (cells > CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET - item_cells)
            return TRUE;
        cells += item_cells;
    }
    return FALSE;
}

static inline gboolean cassotis_candidate_panel_requires_vertical(
    const CassotisEngineResult *result)
{
    if (result == NULL)
        return FALSE;
    if (result->completion_text != NULL && result->completion_text[0] != '\0')
        return TRUE;
    return cassotis_candidate_row_requires_vertical(result);
}

static inline gboolean cassotis_candidate_panel_is_vertical(
    const CassotisEngineResult *result, CassotisCandidateLayout layout)
{
    if (layout == CASSOTIS_LAYOUT_VERTICAL)
        return TRUE;
    if (layout == CASSOTIS_LAYOUT_HORIZONTAL)
        return FALSE;
    return cassotis_candidate_panel_requires_vertical(result);
}

/* Only the presentation is wrapped. Selection still addresses the engine's
 * original candidate, including raw input and the final completion item. */
static inline guint32 cassotis_candidate_wrap_cells(
    const CassotisEngineResult *result, CassotisCandidateLayout layout)
{
    guint32 count;
    guint32 item_cells;
    if (layout != CASSOTIS_LAYOUT_HORIZONTAL || result == NULL)
        return 0;
    count = result->candidate_count;
    if (result->page_index == 0 && result->raw_input_candidate != NULL &&
        result->raw_input_candidate[0] != '\0')
        ++count;
    if (result->completion_text != NULL && result->completion_text[0] != '\0')
        ++count;
    if (count == 0)
        return 0;
    item_cells = CASSOTIS_HORIZONTAL_CANDIDATE_CELL_BUDGET / count;
    if (item_cells <= CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD)
        return 2;
    return MAX(2U, item_cells - CASSOTIS_CANDIDATE_LABEL_CELL_OVERHEAD);
}

static inline gchar *cassotis_candidate_wrap_text(const gchar *text,
                                                 guint32 max_cells)
{
    gchar *valid;
    const gchar *cursor;
    GString *wrapped;
    guint32 cells = 0;
    gboolean join_next = FALSE;
    if (max_cells == 0)
        return g_strdup(text != NULL ? text : "");
    valid = g_utf8_make_valid(text != NULL ? text : "", -1);
    wrapped = g_string_new(NULL);
    for (cursor = valid; *cursor; cursor = g_utf8_next_char(cursor)) {
        gunichar value = g_utf8_get_char(cursor);
        gboolean continuation = g_unichar_ismark(value) || value == 0x200d;
        guint32 width = continuation ? 0U : (g_unichar_iswide(value) ? 2U : 1U);
        if (value == '\n' || value == '\r') {
            cells = 0;
        } else {
            if (value == '\t')
                width = 4;
            if (cells != 0 && cells + width > max_cells &&
                !continuation && !join_next) {
                g_string_append_c(wrapped, '\n');
                cells = 0;
            }
            cells += width;
        }
        g_string_append_len(wrapped, cursor, g_utf8_next_char(cursor) - cursor);
        join_next = value == 0x200d;
    }
    g_free(valid);
    return g_string_free(wrapped, FALSE);
}

#endif
