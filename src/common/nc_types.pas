unit nc_types;

{$codepage utf8}
{$mode delphiunicode}
{$modeswitch typehelpers}
{$H+}

interface

uses
    SysUtils;

const
    c_markdown_punctuation_ascii_symbols = '-#*+_=`~[]<>|@';
    c_max_program_list_bytes = 1024;
    c_default_english_programs = '@terminal,gnome-terminal,gnome-terminal-server,gnome-console,kgx,' +
        'org.gnome.Console,ptyxis,konsole,xfce4-terminal,xterm,kitty,alacritty,wezterm-gui,foot,ghostty';
    c_nc_shortcut_config_signature = $4E435348;
    c_default_candidate_font_name = 'Noto Sans CJK SC';
    c_min_candidate_font_size = 7;
    c_default_candidate_font_size = 12;
    c_max_candidate_font_size = 18;
    c_candidate_font_layout_reference_size = 10;
    c_candidate_font_size_level_count = 11;
    c_default_candidate_font_size_level = 5;
    c_candidate_font_size_levels: array[0..c_candidate_font_size_level_count - 1]
        of Integer = (7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18);
    c_invalid_context_id: QWord = 0;
    c_default_candidate_page_size = 9;
    c_min_candidate_page_size = 3;
    c_max_candidate_page_size = 9;
    c_default_candidate_color_scheme = 0;
    c_min_candidate_color_scheme = 0;
    c_max_candidate_color_scheme = 5;
    // Catalogue coverage is selectable by exact input, not predictive evidence.
    c_completion_layer_exact_only_specialist = 4;

type
    TncStringHelper = type helper for UnicodeString
    public
        function StartsWith(const prefix: string;
            const ignore_case: Boolean = False): Boolean;
        function EndsWith(const suffix: string): Boolean;
        function Split(const separators: array of Char): TArray<string>;
            overload;
        function Split(const separators: array of Char;
            const options: TStringSplitOptions): TArray<string>; overload;
    end;

    TncFuzzyPinyinRule = (
        fpr_z_zh,
        fpr_c_ch,
        fpr_s_sh,
        fpr_l_n,
        fpr_f_h,
        fpr_r_l,
        fpr_an_ang,
        fpr_en_eng,
        fpr_in_ing,
        fpr_ian_iang,
        fpr_uan_uang
    );
    TncFuzzyPinyinRules = set of TncFuzzyPinyinRule;

    // cs_wubi: an entry of the Wubi 86 code table (the Wubi/pinyin mixed
    // scheme); it commits as typed and teaches nothing. cs_emoji: an emoji
    // after its word (nc_emoji), the same; the window draws it in colour.
    TncCandidateSource = (cs_rule, cs_user, cs_quick_input, cs_wubi, cs_emoji,
        cs_custom_phrase);
    TncCandidateDisplayKind = (cdk_default, cdk_lm_compound, cdk_sentence_prefix);
    TncCandidateSelectionKind = (csk_digits, csk_letters, csk_unlabelled);
    TncInputMode = (im_chinese, im_english);
    TncDictionaryVariant = (dv_simplified, dv_traditional);
    TncPinyinInputScheme = (
        pis_full_pinyin,
        pis_microsoft_shuangpin,
        pis_xiaohe_shuangpin,
        pis_ziranma_shuangpin,
        pis_sogou_shuangpin,
        pis_ziguang_shuangpin,
        pis_pinyinjiajia_shuangpin,
        pis_zhinengabc_shuangpin
    );
    TncCandidatePageKeyScheme = (
        cpks_minus_plus,
        cpks_brackets,
        cpks_comma_period,
        cpks_shift_tab,
        cpks_semicolon_quote
    );
    TncOneKeyCompletionKey = (ock_tab, ock_backtick);
    TncSecondThirdCandidateKeys = (stck_none, stck_semicolon_quote, stck_minus_plus,
        stck_brackets, stck_comma_period);
    TncSelectCharacterKeys = (sck_none, sck_brackets, sck_minus_plus,
        sck_comma_period, sck_semicolon_quote);
    TncCandidateKeyPair = (ckp_none, ckp_minus_plus, ckp_brackets,
        ckp_comma_period, ckp_semicolon_quote);
    TncCandidateLayout = (cl_auto, cl_vertical, cl_horizontal);
    TncShortcutAction = (
        sa_input_mode_toggle,
        sa_punctuation_toggle,
        sa_dictionary_variant_toggle,
        sa_full_width_toggle,
        sa_open_settings
    );

    TncShortcut = record
        disabled: Boolean;
        key_code: Word;
        shift_down: Boolean;
        ctrl_down: Boolean;
        alt_down: Boolean;
    end;

    TncShortcutConfig = record
        signature: Cardinal;
        input_mode_toggle: TncShortcut;
        punctuation_toggle: TncShortcut;
        dictionary_variant_toggle: TncShortcut;
        full_width_toggle: TncShortcut;
        open_settings: TncShortcut;
    end;

    TncCustomPhrase = record
        shortcut: string;
        text: string;
        as_candidate: Boolean;
    end;
    TncCustomPhraseList = TArray<TncCustomPhrase>;

    TncEngineState = record
        input_mode: TncInputMode;
        dictionary_variant: TncDictionaryVariant;
        pinyin_scheme: TncPinyinInputScheme;
        wubi_mixed, wubi_context_order, tab_memory: Boolean;
        emoji_candidates, shuangpin_full_pinyin: Boolean;
        wubi_auto_commit, candidate_reading_hint, remember_program_mode: Boolean;
        english_programs: string;
        fuzzy_pinyin_enabled: Boolean;
        fuzzy_pinyin_rules: TncFuzzyPinyinRules;
        full_width_mode: Boolean;
        punctuation_full_width: Boolean;
        decimal_period_after_digit: Boolean;
        punctuation_ascii_symbols: string;
        auto_english: Boolean;
        custom_phrases: TncCustomPhraseList;
        candidate_page_size: Integer;
        candidate_layout: TncCandidateLayout;
        candidate_page_key_scheme: TncCandidatePageKeyScheme;
        one_key_completion_key: TncOneKeyCompletionKey;
        second_third_candidate_keys: TncSecondThirdCandidateKeys;
        select_character_keys: TncSelectCharacterKeys;
        debug_mode: Boolean;
        shortcuts: TncShortcutConfig;
    end;

    TncEngineConfig = record
        input_mode: TncInputMode;
        pinyin_input_scheme: TncPinyinInputScheme;
        fuzzy_pinyin_enabled: Boolean;
        fuzzy_pinyin_rules: TncFuzzyPinyinRules;
        max_candidates: Integer;
        enable_ctrl_space_toggle: Boolean;
        enable_shift_space_full_width_toggle: Boolean;
        enable_ctrl_period_punct_toggle: Boolean;
        full_width_mode: Boolean;
        punctuation_full_width: Boolean;
        decimal_period_after_digit: Boolean;
        punctuation_ascii_symbols: string;
        auto_english: Boolean;
        custom_phrases: TncCustomPhraseList;
        enable_segment_candidates: Boolean;
        segment_head_only_multi_syllable: Boolean;
        candidate_font_name: string;
        candidate_font_size: Integer;
        candidate_page_size: Integer;
        candidate_expand_on_paging: Boolean;
        candidate_reading_hint: Boolean;
        candidate_page_key_scheme: TncCandidatePageKeyScheme;
        one_key_completion_key: TncOneKeyCompletionKey;
        second_third_candidate_keys: TncSecondThirdCandidateKeys;
        select_character_keys: TncSelectCharacterKeys;
        candidate_color_scheme: Integer;
        shuangpin_full_pinyin: Boolean;
        debug_mode: Boolean;
        dictionary_variant: TncDictionaryVariant;
        shortcuts: TncShortcutConfig;
        // The Wubi/pinyin mixed scheme (Wubi 86 with full pinyin). The pinyin
        // side is full pinyin and the variant simplified while it is on.
        wubi_mixed: Boolean;
        // In that scheme, a code's entries are ordered by the text before the
        // input; off keeps the table's order.
        wubi_context_order: Boolean;
        // In that scheme, a unique code of four keys commits itself and the
        // key after four keys commits the code's entry. Off, a code waits for
        // Space, a digit or a mark, and the keys go on in the composition, so
        // that an English word typed in Chinese mode (bitcoin, whose bitc is a
        // code of one character) reaches the English letters.
        wubi_auto_commit: Boolean;
        // The Tab area continues with what the user typed before: what was
        // typed twice is kept and counted in the user dictionary, what went
        // on the same way three times is offered (nc_typed_memory). Off,
        // nothing is kept and nothing kept is used.
        tab_memory: Boolean;
        // Emoji after the words that have one (nc_emoji): two on a page at
        // most.
        emoji_candidates: Boolean;
    end;

    TncCandidate = record
        text: string;
        comment: string;
        score: Integer;
        source: TncCandidateSource;
        has_dict_weight: Boolean;
        dict_weight: Integer;
        fuzzy_cost: Integer;
        fuzzy_rules: TncFuzzyPinyinRules;
        display_kind: TncCandidateDisplayKind;
        deletable: Boolean;
    end;
    TncCandidateList = array of TncCandidate;

    // Where the text before the input that ranks the candidates comes from
    // (shown in debug mode): a prefix of this input already chosen, the text
    // before the caret that the application reports, or text this session
    // committed.
    TncLeftContextSource = (
        lcs_none,
        lcs_segment,
        lcs_document,
        lcs_session
    );

    TncOneKeyCompletionSource = (
        okcs_none,
        okcs_user_exact,
        okcs_base_exact,
        okcs_transition,
        okcs_long_transition,
        okcs_long_neural,
        okcs_document_copy,
        okcs_exact_tail_fallback,
        okcs_custom_phrase,
        // A word of the Wubi table whose code goes on from the keys typed
        // (the Wubi/pinyin mixed scheme). Appended last.
        okcs_wubi,
        // An address being typed completed with a common mail domain or host
        // suffix (nc_address_input). Appended last.
        okcs_address,
        // What the user typed before goes on from the text typed
        // (nc_typed_memory). Appended last.
        okcs_typed_memory,
        // A syllable still being typed: the character the language model
        // takes its letters for, and what follows it. Appended last.
        okcs_syllable_completion,
        // The Tab area of u mode opening the symbol picker (an action, no text).
        // Appended last; name it in tests/nc_tab_typing_runner.dpr as well.
        okcs_symbol_panel
    );

    TncOneKeyCompletion = record
        text: string;
        full_pinyin: string;
        path_text: string;
        weight: Integer;
        popularity_prior: Integer;
        corpus_score: Integer;
        document_score: Integer;
        source_count: Integer;
        path_score: Integer;
        vertical_penalty: Integer;
        vertical_layer_kind: Integer;
        has_popularity_prior: Boolean;
        feedback_count: Integer;
        feedback_reject_count: Integer;
        prefix_anchored: Boolean;
        anchor_text: string;
        suffix_text: string;
        anchor_path: string;
        source: TncOneKeyCompletionSource;
        // A Tab answer that goes on from a phrase the short-phrase gate kept
        // off the page: it gives way to a word of the dictionary's.
        pieced: Boolean;
    end;
    TncOneKeyCompletionList = array of TncOneKeyCompletion;

    TncLongOneKeyCompletion = record
        anchor_text: string;
        anchor_path: string;
        suffix_pinyin: string;
        suffix_text: string;
        suffix_path: string;
        evidence: Integer;
        source_count: Integer;
        feedback_count: Integer;
        feedback_reject_count: Integer;
    end;
    TncLongOneKeyCompletionList = array of TncLongOneKeyCompletion;

    TncExactTextPath = record
        valid: Boolean;
        text: string;
        full_pinyin: string;
        path_text: string;
        weight: Integer;
        segment_count: Integer;
        unit_count: Integer;
    end;

    TncOneKeyCompletionCompetitionEvidence = record
        context_width: Integer;
        text: string;
        full_pinyin: string;
        evidence_score: Integer;
        occurrence_count: Integer;
        source_count: Integer;
    end;
    TncOneKeyCompletionCompetitionEvidenceList =
        array of TncOneKeyCompletionCompetitionEvidence;

    TncOneKeyCompletionPairAudit = record
        available: Boolean;
        context_width: Integer;
        decision: Integer;
        keep_count: Integer;
        switch_count: Integer;
        confidence_milli: Integer;
    end;

    TncPairPathEvidence = record
        encoded_path: string;
        query_path_weight: Integer;
        lm_transition_weight: Integer;
    end;
    TncPairPathEvidenceList = array of TncPairPathEvidence;

    TncKeyState = record
        shift_down: Boolean;
        ctrl_down: Boolean;
        alt_down: Boolean;
        caps_lock: Boolean;
    end;

    TncKeyModifier = (
        km_shift,
        km_control,
        km_alt,
        km_super,
        km_caps_lock,
        km_num_lock
    );
    TncKeyModifiers = set of TncKeyModifier;

    TncSpecialKey = (
        sk_none,
        sk_backspace,
        sk_delete,
        sk_enter,
        sk_escape,
        sk_space,
        sk_tab,
        sk_left,
        sk_right,
        sk_up,
        sk_down,
        sk_home,
        sk_end,
        sk_page_up,
        sk_page_down,
        sk_numpad_multiply,
        sk_numpad_add,
        sk_numpad_subtract,
        sk_numpad_decimal,
        sk_numpad_divide,
        sk_shift,
        sk_control,
        sk_alt,
        sk_super,
        sk_f1,
        sk_f2,
        sk_f3,
        sk_f4,
        sk_f5,
        sk_f6,
        sk_f7,
        sk_f8,
        sk_f9,
        sk_f10,
        sk_f11,
        sk_f12,
        sk_f13,
        sk_f14,
        sk_f15,
        sk_f16,
        sk_f17,
        sk_f18,
        sk_f19,
        sk_f20,
        sk_f21,
        sk_f22,
        sk_f23,
        sk_f24,
        sk_select_raw_input,
        sk_select_unlabelled_row,
        sk_symbol_panel
    );

    TncKeyEvent = record
        text: string;
        special_key: TncSpecialKey;
        modifiers: TncKeyModifiers;
        scan_code: Cardinal;
        is_release: Boolean;
        is_repeat: Boolean;
        timestamp_ms: QWord;
    end;

    TncEngineResult = record
        handled: Boolean;
        selection_kind: TncCandidateSelectionKind;
        async_pending: Boolean;
        completion_is_exact_tail: Boolean;
        first_has_wubi_hint: Boolean;
        symbol_panel: Boolean;
        reading_hint_mask: Word;
        raw_input_candidate: string;
        raw_input_selected: Boolean;
        commit_text: string;
        preedit_text: string;
        preedit_caret: Integer; // Character offset, -1 for the end.
        query_text: string;
        candidates: TncCandidateList;
        selected_index: Integer;
        page_index: Integer;
        page_count: Integer;
        completion_text: string;
        error_code: Cardinal;
        error_text: string;
    end;

procedure nc_initialize_engine_result(out value: TncEngineResult);
procedure nc_initialize_engine_state(out value: TncEngineState);
function nc_fuzzy_pinyin_rules_to_mask(
    const rules: TncFuzzyPinyinRules): Cardinal;
function nc_fuzzy_pinyin_rules_from_mask(
    const mask: Cardinal): TncFuzzyPinyinRules;
function nc_fuzzy_pinyin_rules_mask_is_valid(const mask: Cardinal): Boolean;
function nc_engine_states_equal(const left_value: TncEngineState;
    const right_value: TncEngineState): Boolean;
function nc_join_strings(const separator: string;
    const values: array of string): string;

implementation

function TncStringHelper.StartsWith(const prefix: string;
    const ignore_case: Boolean): Boolean;
begin
    if Length(prefix) > Length(Self) then
    begin
        Exit(False);
    end;
    if ignore_case then
    begin
        Result := CompareText(Copy(Self, 1, Length(prefix)), prefix) = 0;
    end
    else
    begin
        Result := Copy(Self, 1, Length(prefix)) = prefix;
    end;
end;

function TncStringHelper.EndsWith(const suffix: string): Boolean;
begin
    Result := (Length(suffix) <= Length(Self)) and
        (Copy(Self, Length(Self) - Length(suffix) + 1, Length(suffix)) = suffix);
end;

function TncStringHelper.Split(
    const separators: array of Char): TArray<string>;
begin
    Result := Split(separators, TStringSplitOptions.None);
end;

function TncStringHelper.Split(const separators: array of Char;
    const options: TStringSplitOptions): TArray<string>;
var
    character_index: Integer;
    separator_index: Integer;
    token_start: Integer;
    token_length: Integer;
    result_count: Integer;
    is_separator: Boolean;

    procedure AppendToken(const start_index: Integer;
        const length_value: Integer);
    begin
        if (length_value = 0) and
            (options = TStringSplitOptions.ExcludeEmpty) then
        begin
            Exit;
        end;
        result_count := Length(Result);
        SetLength(Result, result_count + 1);
        Result[result_count] := Copy(Self, start_index, length_value);
    end;

begin
    Result := nil;
    token_start := 1;
    for character_index := 1 to Length(Self) do
    begin
        is_separator := False;
        for separator_index := Low(separators) to High(separators) do
        begin
            if Self[character_index] = separators[separator_index] then
            begin
                is_separator := True;
                Break;
            end;
        end;
        if not is_separator then
        begin
            Continue;
        end;
        token_length := character_index - token_start;
        AppendToken(token_start, token_length);
        token_start := character_index + 1;
    end;
    AppendToken(token_start, Length(Self) - token_start + 1);
end;

procedure nc_initialize_engine_result(out value: TncEngineResult);
begin
    value.selection_kind := csk_digits;
    value.handled := False;
    value.async_pending := False;
    value.completion_is_exact_tail := False;
    value.first_has_wubi_hint := False;
    value.symbol_panel := False;
    value.reading_hint_mask := 0;
    value.raw_input_candidate := '';
    value.raw_input_selected := False;
    value.commit_text := '';
    value.preedit_text := '';
    value.preedit_caret := -1;
    value.query_text := '';
    SetLength(value.candidates, 0);
    value.selected_index := -1;
    value.page_index := 0;
    value.page_count := 0;
    value.completion_text := '';
    value.error_code := 0;
    value.error_text := '';
end;

procedure nc_initialize_engine_state(out value: TncEngineState);
begin
    value := Default(TncEngineState);
    value.input_mode := im_chinese;
    value.dictionary_variant := dv_simplified;
    value.pinyin_scheme := pis_full_pinyin;
    value.wubi_context_order := True;
    value.tab_memory := True;
    value.emoji_candidates := True;
    value.shuangpin_full_pinyin := False;
    value.wubi_auto_commit := True;
    value.candidate_reading_hint := True;
    value.english_programs := c_default_english_programs;
    value.fuzzy_pinyin_enabled := False;
    value.fuzzy_pinyin_rules := [];
    value.full_width_mode := False;
    value.punctuation_full_width := True;
    value.decimal_period_after_digit := True;
    value.punctuation_ascii_symbols := c_markdown_punctuation_ascii_symbols;
    value.auto_english := True;
    value.candidate_page_size := c_default_candidate_page_size;
    value.candidate_layout := cl_auto;
    value.candidate_page_key_scheme := cpks_minus_plus;
    value.one_key_completion_key := ock_tab;
    value.second_third_candidate_keys := stck_none;
    value.select_character_keys := sck_none;
    value.debug_mode := False;
    value.shortcuts.signature := c_nc_shortcut_config_signature;
    value.shortcuts.input_mode_toggle.key_code := $10;
    value.shortcuts.input_mode_toggle.shift_down := False;
    value.shortcuts.input_mode_toggle.ctrl_down := False;
    value.shortcuts.input_mode_toggle.alt_down := False;
    value.shortcuts.punctuation_toggle.key_code := $BE;
    value.shortcuts.punctuation_toggle.shift_down := False;
    value.shortcuts.punctuation_toggle.ctrl_down := True;
    value.shortcuts.punctuation_toggle.alt_down := False;
    value.shortcuts.dictionary_variant_toggle.key_code := Ord('T');
    value.shortcuts.dictionary_variant_toggle.shift_down := True;
    value.shortcuts.dictionary_variant_toggle.ctrl_down := True;
    value.shortcuts.dictionary_variant_toggle.alt_down := False;
    value.shortcuts.full_width_toggle.key_code := $20;
    value.shortcuts.full_width_toggle.shift_down := True;
    value.shortcuts.full_width_toggle.ctrl_down := False;
    value.shortcuts.full_width_toggle.alt_down := False;
    value.shortcuts.open_settings.key_code := $79;
    value.shortcuts.open_settings.shift_down := True;
    value.shortcuts.open_settings.ctrl_down := True;
    value.shortcuts.open_settings.alt_down := False;
end;

function nc_fuzzy_pinyin_rules_to_mask(
    const rules: TncFuzzyPinyinRules): Cardinal;
var
    rule: TncFuzzyPinyinRule;
begin
    Result := 0;
    for rule := Low(TncFuzzyPinyinRule) to High(TncFuzzyPinyinRule) do
        if rule in rules then
            Result := Result or (Cardinal(1) shl Ord(rule));
end;

function nc_fuzzy_pinyin_rules_from_mask(
    const mask: Cardinal): TncFuzzyPinyinRules;
var
    rule: TncFuzzyPinyinRule;
begin
    Result := [];
    for rule := Low(TncFuzzyPinyinRule) to High(TncFuzzyPinyinRule) do
        if (mask and (Cardinal(1) shl Ord(rule))) <> 0 then
            Include(Result, rule);
end;

function nc_fuzzy_pinyin_rules_mask_is_valid(
    const mask: Cardinal): Boolean;
const
    c_known_mask = (Cardinal(1) shl
        (Ord(High(TncFuzzyPinyinRule)) + 1)) - 1;
begin
    Result := (mask and not c_known_mask) = 0;
end;

function nc_engine_states_equal(const left_value: TncEngineState;
    const right_value: TncEngineState): Boolean;
var
    index: Integer;
    function ShortcutEqual(const left_shortcut: TncShortcut;
        const right_shortcut: TncShortcut): Boolean;
    begin
        Result := (left_shortcut.key_code = right_shortcut.key_code) and
            (left_shortcut.shift_down = right_shortcut.shift_down) and
            (left_shortcut.ctrl_down = right_shortcut.ctrl_down) and
            (left_shortcut.alt_down = right_shortcut.alt_down) and
            (left_shortcut.disabled = right_shortcut.disabled);
    end;
begin
    Result := (left_value.input_mode = right_value.input_mode) and
        (left_value.dictionary_variant = right_value.dictionary_variant) and
        (left_value.pinyin_scheme = right_value.pinyin_scheme) and
        (left_value.fuzzy_pinyin_enabled =
        right_value.fuzzy_pinyin_enabled) and
        (left_value.fuzzy_pinyin_rules = right_value.fuzzy_pinyin_rules) and
        (left_value.full_width_mode = right_value.full_width_mode) and
        (left_value.punctuation_full_width =
        right_value.punctuation_full_width) and
        (left_value.decimal_period_after_digit =
        right_value.decimal_period_after_digit) and
        (left_value.punctuation_ascii_symbols = right_value.punctuation_ascii_symbols) and
        (left_value.auto_english = right_value.auto_english) and
        (left_value.candidate_page_size =
        right_value.candidate_page_size) and
        (left_value.candidate_layout = right_value.candidate_layout) and
        (left_value.candidate_page_key_scheme =
        right_value.candidate_page_key_scheme) and
        (left_value.one_key_completion_key =
        right_value.one_key_completion_key) and
        (left_value.second_third_candidate_keys = right_value.second_third_candidate_keys) and
        (left_value.select_character_keys = right_value.select_character_keys) and
        (left_value.wubi_mixed = right_value.wubi_mixed) and
        (left_value.wubi_context_order = right_value.wubi_context_order) and
        (left_value.tab_memory = right_value.tab_memory) and
        (left_value.emoji_candidates = right_value.emoji_candidates) and
        (left_value.shuangpin_full_pinyin = right_value.shuangpin_full_pinyin) and
        (left_value.wubi_auto_commit = right_value.wubi_auto_commit) and
        (left_value.candidate_reading_hint = right_value.candidate_reading_hint) and
        (left_value.remember_program_mode = right_value.remember_program_mode) and
        (left_value.english_programs = right_value.english_programs) and
        (left_value.debug_mode = right_value.debug_mode) and
        (left_value.shortcuts.signature = right_value.shortcuts.signature) and
        ShortcutEqual(left_value.shortcuts.input_mode_toggle,
        right_value.shortcuts.input_mode_toggle) and
        ShortcutEqual(left_value.shortcuts.punctuation_toggle,
        right_value.shortcuts.punctuation_toggle) and
        ShortcutEqual(left_value.shortcuts.dictionary_variant_toggle,
        right_value.shortcuts.dictionary_variant_toggle) and
        ShortcutEqual(left_value.shortcuts.full_width_toggle,
        right_value.shortcuts.full_width_toggle) and
        ShortcutEqual(left_value.shortcuts.open_settings,
        right_value.shortcuts.open_settings);
    if not Result then Exit;
    Result := Length(left_value.custom_phrases) = Length(right_value.custom_phrases);
    if not Result then Exit;
    for index := 0 to High(left_value.custom_phrases) do
        if (left_value.custom_phrases[index].shortcut <>
            right_value.custom_phrases[index].shortcut) or
            (left_value.custom_phrases[index].as_candidate <>
            right_value.custom_phrases[index].as_candidate) or
            (left_value.custom_phrases[index].text <>
            right_value.custom_phrases[index].text) then Exit(False);
end;

function nc_join_strings(const separator: string;
    const values: array of string): string;
var
    index: Integer;
begin
    Result := '';
    for index := Low(values) to High(values) do
    begin
        if index > Low(values) then
        begin
            Result := Result + separator;
        end;
        Result := Result + values[index];
    end;
end;

end.
