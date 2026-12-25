unit nc_engine_service;

{$codepage utf8}
{$mode delphiunicode}
{$H+}

interface

uses
    nc_types,
    nc_engine_contract,
    nc_program_mode,
    nc_symbol_picker,
    nc_engine_context,
    nc_engine_intf,
    nc_dictionary_sqlite,
    nc_user_dictionary,
    nc_user_word_import,
    nc_lm_repair_host,
    nc_local_completion_host,
    nc_char_lm,
    nc_char_lm_traditional,
    nc_char_lm_host,
    nc_one_key_rerank_host;

const
    c_engine_error_unknown_context = 1;
    c_engine_error_stale_generation = 2;
    c_engine_error_not_implemented = 3;
    c_engine_error_dictionary_unavailable = 4;
    c_engine_error_dictionary_query = 5;

type
    TncEngineService = class(TncEngineCore)
    private
        FContexts: TncEngineContextRegistry;
        FEngine: TncEngine;
        FProgramModes: TncProgramModeTracker;
        FSymbols: TncSymbolPicker;
        FStateStore: TncUserDictionary;
        FState: TncEngineState;
        FConfig: TncEngineConfig;
        FLocalRepair: IncLongLocalRepair;
        FLocalCompletionHost: TncLocalCompletionHost;
        FCharLm: IncCharLm;
        FBackgroundCharLm: IncCharLm;
        FOneKeyRerankHost: TncOneKeyRerankHost;
        FLoadedContextId: QWord;
        FDictionaryError: string;
        procedure Initialize(const dictionary_path: string;
            const traditional_dictionary_path: string;
            const user_dictionary_path: string);
        function PrepareContext(const context_id: QWord;
            const generation_id: QWord; out context: TncEngineContext): Cardinal;
        procedure ApplyStateToConfig(const state: TncEngineState;
            var config: TncEngineConfig);
        function PersistentStateChanged(const old_state: TncEngineState;
            const new_state: TncEngineState): Boolean;
        function SavePersistentState(const state: TncEngineState): Boolean;
        procedure SyncStateFromEngine;
        procedure RefreshBackgroundCharLm;
        procedure SetEngineLeftContext(const context: TncEngineContext);
        function ActivateContext(const context: TncEngineContext): Boolean;
        function KeyEventToVirtualKey(const key_event: TncKeyEvent;
            out key_code: Word; out key_state: TncKeyState): Boolean;
        procedure SyncContext(const context: TncEngineContext);
        procedure PopulateResult(const context: TncEngineContext;
            var engine_result: TncEngineResult);
        function QueueLongNeuralCompletion(
            const context: TncEngineContext): Boolean;
        function QueueOneKeyRerank(const context: TncEngineContext): Boolean;
        function RemoveCandidate(const context: TncEngineContext;
            const candidate_index: Integer): Boolean;
    public
        constructor Create; overload;
        constructor Create(const dictionary_path: string); overload;
        constructor Create(const dictionary_path: string;
            const user_dictionary_path: string); overload;
        constructor Create(const dictionary_path: string;
            const traditional_dictionary_path: string;
            const user_dictionary_path: string); overload;
        destructor Destroy; override;
        {$ifdef NC_ENGINE_TEST_ACCESS}
        property TestEngine: TncEngine read FEngine;
        {$endif}
        function CreateContext(const context_id: QWord): Boolean; override;
        function DestroyContext(const context_id: QWord): Boolean; override;
        function ResetContext(const context_id: QWord;
            const generation_id: QWord): Boolean; override;
        function SetActive(const context_id: QWord; const active: Boolean;
            const generation_id: QWord; const program_name: string = ''): Boolean; override;
        function SetSurrounding(const context_id: QWord; const text: string;
            const cursor_offset: Integer; const generation_id: QWord): Boolean;
            override;
        function GetState(out state: TncEngineState): Boolean; override;
        function SetState(const state: TncEngineState): Boolean; override;
        function ClearUserDictionary: Boolean; override;
        function ImportUserWords(const path: string; out entries, imported: Integer): Boolean; override;
        function ExportUserWords(const path: string; out count: Integer): Boolean; override;
        function ForgetUserWords(const path: string; out entries, removed: Integer): Boolean; override;
        function ProcessKey(const context_id: QWord; const generation_id: QWord;
            const key_event: TncKeyEvent): TncEngineResult; override;
        function PollResult(const context_id: QWord;
            const generation_id: QWord): TncEngineResult; override;
        function ContextCount: Integer;
        procedure ClearContexts;
        procedure ReleaseIdleMemory;
        function DictionaryReady: Boolean;
        function UserDictionaryReady: Boolean;
        function RemoveUserCandidate(const context_id: QWord;
            const generation_id: QWord;
            const candidate_index: Integer): Boolean;
        property DictionaryError: string read FDictionaryError;
    end;

implementation

uses
    SysUtils,
    Math,
    nc_config,
    nc_custom_phrases,
    nc_pinyin_input_diagnostics,
    nc_platform_compat,
    nc_shortcut;

constructor TncEngineService.Create;
begin
    inherited Create;
    Initialize('', '', '');
end;

constructor TncEngineService.Create(const dictionary_path: string);
begin
    inherited Create;
    Initialize(dictionary_path, get_default_dictionary_path_traditional, '');
end;

constructor TncEngineService.Create(const dictionary_path: string;
    const user_dictionary_path: string);
begin
    inherited Create;
    Initialize(dictionary_path, get_default_dictionary_path_traditional,
        user_dictionary_path);
end;

constructor TncEngineService.Create(const dictionary_path: string;
    const traditional_dictionary_path: string;
    const user_dictionary_path: string);
begin
    inherited Create;
    Initialize(dictionary_path, traditional_dictionary_path,
        user_dictionary_path);
end;

procedure TncEngineService.Initialize(const dictionary_path: string;
    const traditional_dictionary_path: string;
    const user_dictionary_path: string);
var
    provider: TncSqliteDictionary;
    active_dictionary_path: string;
    runtime_directory: string;
    char_lm_host: TncCharLmHost;
begin
    FContexts := TncEngineContextRegistry.Create;
    FEngine := nil;
    FProgramModes := TncProgramModeTracker.Create;
    FSymbols := TncSymbolPicker.Create;
    FStateStore := nil;
    FLocalRepair := nil;
    FLocalCompletionHost := nil;
    FLoadedContextId := c_invalid_context_id;
    FDictionaryError := '';
    nc_initialize_engine_state(FState);

    if user_dictionary_path <> '' then
    begin
        FStateStore := TncUserDictionary.Create(user_dictionary_path);
        if not FStateStore.Open then
        begin
            FDictionaryError := 'user dictionary open failed: ' +
                FStateStore.ErrorMessage;
            FreeAndNil(FStateStore);
        end
        else if not FStateStore.LoadEngineState(FState) then
            FDictionaryError := 'user state load failed: ' +
                FStateStore.ErrorMessage;
    end;

    FConfig := nc_default_engine_config;
    ApplyStateToConfig(FState, FConfig);
    FEngine := TncEngine.Create(FConfig, False, True, False);
    FEngine.configure_dictionary_paths(dictionary_path,
        traditional_dictionary_path, user_dictionary_path);

    if (dictionary_path = '') and (traditional_dictionary_path = '') and
        (user_dictionary_path = '') then
        Exit;

    if FState.dictionary_variant = dv_traditional then
        active_dictionary_path := traditional_dictionary_path
    else
        active_dictionary_path := dictionary_path;

    provider := TncSqliteDictionary.Create(active_dictionary_path,
        user_dictionary_path);
    // Opening can prune legacy rows, so select their display script first.
    provider.set_user_dictionary_variant(FState.dictionary_variant);
    if not provider.Open then
    begin
        provider.Free;
        if FDictionaryError = '' then
            FDictionaryError := 'unable to open dictionary database';
        Exit;
    end;
    if (active_dictionary_path <> '') and not provider.base_ready then
    begin
        provider.Free;
        if FDictionaryError = '' then
            FDictionaryError := 'unable to open base dictionary: ' +
                active_dictionary_path;
        Exit;
    end;

    FEngine.set_dictionary_provider(provider);
    FEngine.prewarm_dictionary_caches;
    runtime_directory := ExtractFileDir(ParamStr(0));
    FLocalRepair := TncLmRepairHost.Create(
        runtime_directory, True);
    FEngine.set_long_local_repair(FLocalRepair);
    FLocalCompletionHost := TncLocalCompletionHost.Create;
    char_lm_host := TncCharLmHost.Create(runtime_directory, True);
    FCharLm := char_lm_host;
    FEngine.set_char_lm(FCharLm, True, True);
    FBackgroundCharLm := char_lm_host.background_view;
    FOneKeyRerankHost := TncOneKeyRerankHost.Create;
    RefreshBackgroundCharLm;
end;

procedure TncEngineService.RefreshBackgroundCharLm;
var view: IncCharLm;
begin
    view := FBackgroundCharLm;
    if FConfig.dictionary_variant = dv_traditional then
        view := nc_traditional_char_lm(view);
    if FLocalCompletionHost <> nil then FLocalCompletionHost.set_char_lm(view);
    if FOneKeyRerankHost <> nil then FOneKeyRerankHost.set_char_lm(view);
end;

destructor TncEngineService.Destroy;
begin
    FOneKeyRerankHost.Free;
    FLocalCompletionHost.Free;
    FEngine.Free;
    FSymbols.Free;
    FProgramModes.Free;
    FBackgroundCharLm := nil;
    FCharLm := nil;
    FLocalRepair := nil;
    FStateStore.Free;
    FContexts.Free;
    inherited Destroy;
end;

procedure TncEngineService.ApplyStateToConfig(const state: TncEngineState;
    var config: TncEngineConfig);
begin
    config.input_mode := state.input_mode;
    config.dictionary_variant := state.dictionary_variant;
    config.pinyin_input_scheme := state.pinyin_scheme;
    config.wubi_mixed := state.wubi_mixed;
    config.wubi_context_order := state.wubi_context_order;
    config.wubi_auto_commit := state.wubi_auto_commit;
    config.candidate_reading_hint := state.candidate_reading_hint;
    config.tab_memory := state.tab_memory;
    config.emoji_candidates := state.emoji_candidates;
    config.shuangpin_full_pinyin := state.shuangpin_full_pinyin;
    nc_normalize_wubi_mixed_config(config);
    config.fuzzy_pinyin_enabled := state.fuzzy_pinyin_enabled;
    config.fuzzy_pinyin_rules := state.fuzzy_pinyin_rules;
    config.full_width_mode := state.full_width_mode;
    config.punctuation_full_width := state.punctuation_full_width;
    config.decimal_period_after_digit := state.decimal_period_after_digit;
    config.punctuation_ascii_symbols := state.punctuation_ascii_symbols;
    config.auto_english := state.auto_english;
    config.custom_phrases := Copy(state.custom_phrases);
    config.candidate_page_size := state.candidate_page_size;
    config.candidate_page_key_scheme :=
        state.candidate_page_key_scheme;
    config.one_key_completion_key := state.one_key_completion_key;
    config.second_third_candidate_keys := nc_resolve_second_third_candidate_keys(
        state.second_third_candidate_keys, state.candidate_page_key_scheme);
    config.select_character_keys := nc_resolve_select_character_keys(
        state.select_character_keys, state.candidate_page_key_scheme, config.second_third_candidate_keys);
    config.debug_mode := state.debug_mode;
    config.shortcuts := state.shortcuts;
end;

function TncEngineService.PersistentStateChanged(
    const old_state: TncEngineState;
    const new_state: TncEngineState): Boolean;
begin
    Result :=
        (old_state.dictionary_variant <> new_state.dictionary_variant) or
        (old_state.pinyin_scheme <> new_state.pinyin_scheme) or
        (old_state.wubi_mixed <> new_state.wubi_mixed) or
        (old_state.wubi_context_order <> new_state.wubi_context_order) or
        (old_state.wubi_auto_commit <> new_state.wubi_auto_commit) or
        (old_state.candidate_reading_hint <> new_state.candidate_reading_hint) or
        (old_state.remember_program_mode <> new_state.remember_program_mode) or
        (old_state.english_programs <> new_state.english_programs) or
        (old_state.tab_memory <> new_state.tab_memory) or
        (old_state.emoji_candidates <> new_state.emoji_candidates) or
        (old_state.shuangpin_full_pinyin <> new_state.shuangpin_full_pinyin) or
        (old_state.fuzzy_pinyin_enabled <>
        new_state.fuzzy_pinyin_enabled) or
        (old_state.fuzzy_pinyin_rules <> new_state.fuzzy_pinyin_rules) or
        (old_state.full_width_mode <> new_state.full_width_mode) or
        (old_state.punctuation_full_width <>
        new_state.punctuation_full_width) or
        (old_state.decimal_period_after_digit <>
        new_state.decimal_period_after_digit) or
        (old_state.punctuation_ascii_symbols <> new_state.punctuation_ascii_symbols) or
        (old_state.auto_english <> new_state.auto_english) or
        (not nc_custom_phrases_equal(old_state.custom_phrases, new_state.custom_phrases)) or
        (old_state.candidate_page_size <>
        new_state.candidate_page_size) or
        (old_state.candidate_layout <> new_state.candidate_layout) or
        (old_state.candidate_page_key_scheme <>
        new_state.candidate_page_key_scheme) or
        (old_state.one_key_completion_key <>
        new_state.one_key_completion_key) or
        (old_state.second_third_candidate_keys <> new_state.second_third_candidate_keys) or
        (old_state.select_character_keys <> new_state.select_character_keys) or
        (old_state.debug_mode <> new_state.debug_mode) or
        (not nc_shortcut_equal(old_state.shortcuts.input_mode_toggle,
        new_state.shortcuts.input_mode_toggle)) or
        (not nc_shortcut_equal(old_state.shortcuts.punctuation_toggle,
        new_state.shortcuts.punctuation_toggle)) or
        (not nc_shortcut_equal(
        old_state.shortcuts.dictionary_variant_toggle,
        new_state.shortcuts.dictionary_variant_toggle)) or
        (not nc_shortcut_equal(old_state.shortcuts.full_width_toggle,
        new_state.shortcuts.full_width_toggle)) or
        (not nc_shortcut_equal(old_state.shortcuts.open_settings,
        new_state.shortcuts.open_settings));
end;

function TncEngineService.SavePersistentState(
    const state: TncEngineState): Boolean;
begin
    Result := True;
    if FStateStore = nil then
        Exit;
    Result := FStateStore.SaveEngineState(state);
    if not Result then
        FDictionaryError := FStateStore.ErrorMessage;
end;

procedure TncEngineService.SyncStateFromEngine;
var
    next_state: TncEngineState;
    engine_config: TncEngineConfig;
begin
    if FEngine = nil then
        Exit;
    engine_config := FEngine.Config;
    next_state := FState;
    next_state.input_mode := engine_config.input_mode;
    next_state.dictionary_variant := engine_config.dictionary_variant;
    next_state.pinyin_scheme := engine_config.pinyin_input_scheme;
    next_state.wubi_mixed := engine_config.wubi_mixed;
    next_state.wubi_context_order := engine_config.wubi_context_order;
    next_state.wubi_auto_commit := engine_config.wubi_auto_commit;
    next_state.candidate_reading_hint := engine_config.candidate_reading_hint;
    next_state.tab_memory := engine_config.tab_memory;
    next_state.emoji_candidates := engine_config.emoji_candidates;
    next_state.shuangpin_full_pinyin := engine_config.shuangpin_full_pinyin;
    next_state.fuzzy_pinyin_enabled := engine_config.fuzzy_pinyin_enabled;
    next_state.fuzzy_pinyin_rules := engine_config.fuzzy_pinyin_rules;
    next_state.full_width_mode := engine_config.full_width_mode;
    next_state.punctuation_full_width :=
        engine_config.punctuation_full_width;
    next_state.decimal_period_after_digit :=
        engine_config.decimal_period_after_digit;
    next_state.punctuation_ascii_symbols := engine_config.punctuation_ascii_symbols;
    next_state.auto_english := engine_config.auto_english;
    next_state.custom_phrases := Copy(engine_config.custom_phrases);
    next_state.candidate_page_size := engine_config.candidate_page_size;
    next_state.candidate_page_key_scheme :=
        engine_config.candidate_page_key_scheme;
    next_state.one_key_completion_key :=
        engine_config.one_key_completion_key;
    next_state.second_third_candidate_keys := engine_config.second_third_candidate_keys;
    next_state.select_character_keys := engine_config.select_character_keys;
    next_state.debug_mode := engine_config.debug_mode;
    next_state.shortcuts := engine_config.shortcuts;
    if PersistentStateChanged(FState, next_state) then
        SavePersistentState(next_state);
    if FConfig.dictionary_variant <> engine_config.dictionary_variant then
    begin
        FConfig := engine_config;
        RefreshBackgroundCharLm;
    end;
    FState := next_state;
    FConfig := engine_config;
end;

function TncEngineService.PrepareContext(const context_id: QWord;
    const generation_id: QWord; out context: TncEngineContext): Cardinal;
begin
    context := FContexts.Find(context_id);
    if context = nil then
        Exit(c_engine_error_unknown_context);
    if not context.AdvanceGeneration(generation_id) then
        Exit(c_engine_error_stale_generation);
    Result := 0;
end;

procedure TncEngineService.SetEngineLeftContext(
    const context: TncEngineContext);
var
    left_context: string;
begin
    // A reported empty document and a client that cannot report text differ:
    // only the latter should fall back to what this session has committed.
    if (FEngine = nil) or (context = nil) or not context.HasSurrounding then
        Exit;
    left_context := Copy(context.SurroundingText, 1,
        context.CursorOffset);
    FEngine.set_external_left_context(left_context,
        IntToHex(context.Id, 16), left_context);
end;

function TncEngineService.KeyEventToVirtualKey(
    const key_event: TncKeyEvent; out key_code: Word;
    out key_state: TncKeyState): Boolean;
var
    value: WideChar;
    shifted_digit_index: Integer;
begin
    key_code := 0;
    key_state := Default(TncKeyState);
    key_state.shift_down := km_shift in key_event.modifiers;
    key_state.ctrl_down := km_control in key_event.modifiers;
    key_state.alt_down := km_alt in key_event.modifiers;
    key_state.caps_lock := km_caps_lock in key_event.modifiers;

    if (key_event.special_key >= sk_f1) and
        (key_event.special_key <= sk_f24) then
    begin
        key_code := VK_F1 + Ord(key_event.special_key) - Ord(sk_f1);
        Exit(True);
    end;

    case key_event.special_key of
        sk_backspace: key_code := VK_BACK;
        sk_delete: key_code := VK_DELETE;
        sk_enter: key_code := VK_RETURN;
        sk_escape: key_code := VK_ESCAPE;
        sk_space, sk_select_raw_input, sk_select_unlabelled_row: key_code := VK_SPACE;
        sk_tab: key_code := VK_TAB;
        sk_left: key_code := VK_LEFT;
        sk_right: key_code := VK_RIGHT;
        sk_up: key_code := VK_UP;
        sk_down: key_code := VK_DOWN;
        sk_home: key_code := VK_HOME;
        sk_end: key_code := VK_END;
        sk_page_up: key_code := VK_PRIOR;
        sk_page_down: key_code := VK_NEXT;
        sk_numpad_multiply: key_code := VK_MULTIPLY;
        sk_numpad_add: key_code := VK_ADD;
        sk_numpad_subtract: key_code := VK_SUBTRACT;
        sk_numpad_decimal: key_code := VK_DECIMAL;
        sk_numpad_divide: key_code := VK_DIVIDE;
        sk_shift: key_code := VK_SHIFT;
        sk_control: key_code := VK_CONTROL;
        sk_alt: key_code := VK_MENU;
        sk_super: key_code := VK_LWIN;
    end;
    if key_code <> 0 then
        Exit(True);

    if key_event.special_key <> sk_none then
        Exit(False);
    if key_event.text = '' then
    begin
        if km_shift in key_event.modifiers then
            key_code := VK_SHIFT
        else if km_control in key_event.modifiers then
            key_code := VK_CONTROL
        else if km_alt in key_event.modifiers then
            key_code := VK_MENU;
        Exit(key_code <> 0);
    end;
    if Length(key_event.text) <> 1 then
        Exit(False);

    value := key_event.text[1];
    shifted_digit_index := Pos(value, '!@#$%^&*()');
    if shifted_digit_index > 0 then
    begin
        // Frameworks send resolved symbols; the engine expects digit + Shift.
        key_code := Ord('0') + (shifted_digit_index mod 10);
        key_state.shift_down := True;
        Exit(True);
    end;
    if ((value >= 'a') and (value <= 'z')) then
        key_code := Ord(value) - Ord('a') + Ord('A')
    else if ((value >= 'A') and (value <= 'Z')) or
        ((value >= '0') and (value <= '9')) then
        key_code := Ord(value)
    else
        case value of
            ';', ':': key_code := VK_OEM_1;
            '=', '+': key_code := VK_OEM_PLUS;
            ',', '<': key_code := VK_OEM_COMMA;
            '-', '_': key_code := VK_OEM_MINUS;
            '.', '>': key_code := VK_OEM_PERIOD;
            '/', '?': key_code := VK_OEM_2;
            '`', '~': key_code := VK_OEM_3;
            '[', '{': key_code := VK_OEM_4;
            '\', '|': key_code := VK_OEM_5;
            ']', '}': key_code := VK_OEM_6;
            '''', '"': key_code := VK_OEM_7;
        end;
    Result := key_code <> 0;
end;

function TncEngineService.ActivateContext(
    const context: TncEngineContext): Boolean;
var
    key_event: TncKeyEvent;
    key_state: TncKeyState;
    key_code: Word;
    index: Integer;
begin
    Result := (context <> nil) and (FEngine <> nil);
    if not Result then
        Exit;
    if FLoadedContextId = context.Id then
        Exit(True);

    FSymbols.close;
    FEngine.Reset;
    FEngine.end_document;
    SetEngineLeftContext(context);
    key_event := Default(TncKeyEvent);
    for index := 1 to Length(context.Composition) do
    begin
        key_event.text := context.Composition[index];
        // Reconstruct the resolved character, not just its unshifted virtual key.
        if ((context.Composition[index] >= 'A') and (context.Composition[index] <= 'Z')) or
            (Pos(context.Composition[index], '~!@#$%^&*()_+{}|:"<>?') > 0) then
            key_event.modifiers := [km_shift]
        else
            key_event.modifiers := [];
        if (not KeyEventToVirtualKey(key_event, key_code, key_state)) or
            (not FEngine.should_handle_key(key_code, key_state)) or
            (not FEngine.process_key(key_code, key_state)) then
        begin
            FEngine.Reset;
            context.ClearComposition;
            Break;
        end;
    end;
    FLoadedContextId := context.Id;
    SyncContext(context);
end;

procedure TncEngineService.SyncContext(const context: TncEngineContext);
var
    candidates: TncCandidateList;
    completion: TncOneKeyCompletion;
    query: string;
    index: Integer;
begin
    if (context = nil) or (FEngine = nil) then
        Exit;
    candidates := FEngine.get_candidates;
    query := FEngine.get_last_lookup_key;
    for index := 0 to High(candidates) do
    begin
        // Older candidate construction paths do not initialize metadata that
        // was appended to TncCandidate later. Keep valid metadata intact and
        // normalize only out-of-range values at the service boundary.
        if Ord(candidates[index].source) > Ord(High(TncCandidateSource)) then
            candidates[index].source := cs_rule;
        if Ord(candidates[index].display_kind) >
            Ord(High(TncCandidateDisplayKind)) then
            candidates[index].display_kind := cdk_default;
        candidates[index].deletable := False;
        if candidates[index].source = cs_user then
            candidates[index].deletable :=
                FEngine.is_user_or_literal_entry(query,
                candidates[index].text);
    end;
    context.SetComposition(FEngine.get_composition_text);
    context.SetCandidates(candidates);
    context.SelectCandidate(FEngine.get_selected_index);
    completion := FEngine.get_one_key_completion;
    if completion.source = okcs_custom_phrase then
        completion.text := nc_custom_phrase_preview(completion.text);
    context.SetCompletion(completion.full_pinyin, completion.text,
        completion.source in [okcs_exact_tail_fallback, okcs_symbol_panel]);
end;

procedure TncEngineService.PopulateResult(const context: TncEngineContext;
    var engine_result: TncEngineResult);
var
    code: string;
    diagnostics: TncPinyinInputDiagnostics;
    index: Integer;
begin
    if (context = nil) or (FEngine = nil) then
        Exit;
    SyncContext(context);
    engine_result.preedit_text := context.Composition;
    engine_result.preedit_caret := FEngine.preedit_caret;
    if FState.shuangpin_full_pinyin and (FState.pinyin_scheme <> pis_full_pinyin) and
        (context.Composition <> '') then
    begin
        diagnostics := TncPinyinInputDiagnostics.Create;
        try
            diagnostics.prepare(context.Composition, FState.pinyin_scheme,
                FEngine.quick_input_active, True, engine_result.preedit_text);
            if engine_result.preedit_caret >= 0 then
                engine_result.preedit_caret := diagnostics.display_caret(engine_result.preedit_caret);
        finally
            diagnostics.Free;
        end;
    end;
    engine_result.query_text := FEngine.get_last_lookup_key;
    engine_result.selection_kind := csk_digits;
    if FEngine.candidate_selection_keys = 'abcd' then
        engine_result.selection_kind := csk_letters
    else if FEngine.candidate_selection_keys = '' then
        engine_result.selection_kind := csk_unlabelled;
    engine_result.candidates := context.Candidates;
    engine_result.first_has_wubi_hint := False;
    engine_result.selected_index := context.SelectedIndex;
    engine_result.page_index := FEngine.get_page_index;
    engine_result.page_count := FEngine.get_page_count;
    // Only the display copy carries the reverse code. Selection and learning
    // still see the original text and comment held by the engine context.
    if FState.wubi_mixed and (engine_result.page_index = 0) and
        (Length(engine_result.candidates) > 0) and
        (engine_result.candidates[0].source <> cs_wubi) and
        (engine_result.candidates[0].comment = '') then
    begin
        code := FEngine.wubi_code_hint(engine_result.candidates[0].text);
        if code <> '' then
        begin
            engine_result.candidates := Copy(context.Candidates, 0, Length(context.Candidates));
            engine_result.candidates[0].comment := code;
            engine_result.first_has_wubi_hint := True;
        end;
    end;
    engine_result.reading_hint_mask := 0;
    // Ordinary Pinyin needs no reverse lookup. Loading the shape index here
    // would stall its first key. Stroke/component results include their own hints.
    if FState.candidate_reading_hint and (FState.wubi_mixed or FState.fuzzy_pinyin_enabled) then
        for index := 0 to Min(High(engine_result.candidates), c_max_candidate_page_size - 1) do
        begin
            code := FEngine.candidate_reading_hint(engine_result.candidates[index]);
            if code = '' then Continue;
            if not engine_result.first_has_wubi_hint and (engine_result.reading_hint_mask = 0) then
                engine_result.candidates := Copy(context.Candidates);
            engine_result.candidates[index].comment := code;
            engine_result.reading_hint_mask := engine_result.reading_hint_mask or (1 shl index);
        end;
    engine_result.completion_text := context.CompletionText;
    engine_result.completion_is_exact_tail := context.CompletionIsExactTail;
    if engine_result.page_index = 0 then
    begin
        engine_result.raw_input_candidate := FEngine.raw_input_candidate;
        engine_result.raw_input_selected := FEngine.raw_input_selected;
    end;
end;

function TncEngineService.QueueLongNeuralCompletion(
    const context: TncEngineContext): Boolean;
var
    task: TncLocalCompletionTask;
begin
    Result := False;
    if (context = nil) or (FEngine = nil) or
        (FLocalCompletionHost = nil) or (not context.Active) or
        (context.Composition = '') then
        Exit;
    task := Default(TncLocalCompletionTask);
    // The engine owns source precedence: a visible exact-tail fallback may
    // still be refined asynchronously, whereas a lexical prediction may not.
    if not FEngine.get_long_neural_completion_request(task.request) then
        Exit;
    task.context_id := context.Id;
    task.generation_id := context.Generation;
    Result := FLocalCompletionHost.Enqueue(task);
end;

function TncEngineService.QueueOneKeyRerank(const context: TncEngineContext): Boolean;
var task: TncOneKeyRerankTask;
begin
    Result := False;
    if (context = nil) or (FEngine = nil) or (FOneKeyRerankHost = nil) or
        not context.Active or (context.Composition = '') then Exit;
    task := Default(TncOneKeyRerankTask);
    if not FEngine.get_one_key_rerank_request(task.request) then Exit;
    task.context_id := context.Id;
    task.generation_id := context.Generation;
    Result := FOneKeyRerankHost.Enqueue(task);
end;

function TncEngineService.RemoveCandidate(const context: TncEngineContext;
    const candidate_index: Integer): Boolean;
var
    candidate: TncCandidate;
    preserve_candidate: TncCandidate;
    preserve_index: Integer;
    has_preserve_candidate: Boolean;
    query: string;
begin
    Result := False;
    if (context = nil) or (FEngine = nil) or
        (candidate_index < 0) or
        (candidate_index >= Length(context.Candidates)) then
        Exit;
    candidate := context.Candidates[candidate_index];
    if not candidate.deletable then
        Exit;

    preserve_candidate := Default(TncCandidate);
    preserve_index := context.SelectedIndex;
    if (preserve_index < 0) or
        (preserve_index >= Length(context.Candidates)) then
        preserve_index := 0;
    has_preserve_candidate :=
        (preserve_index >= 0) and
        (preserve_index < Length(context.Candidates)) and
        (preserve_index <> candidate_index) and
        (Trim(context.Candidates[preserve_index].text) <> '') and
        (Trim(context.Candidates[preserve_index].text) <>
        Trim(candidate.text));
    if has_preserve_candidate then
        preserve_candidate := context.Candidates[preserve_index];

    query := FEngine.get_last_lookup_key;
    if query = '' then
        query := context.Composition;
    Result := FEngine.remove_user_candidate(query, candidate.text,
        preserve_candidate, has_preserve_candidate);
    if Result then
        SyncContext(context);
end;

function TncEngineService.CreateContext(const context_id: QWord): Boolean;
begin
    Result := FContexts.Add(context_id);
end;

function TncEngineService.DestroyContext(const context_id: QWord): Boolean;
begin
    if FLoadedContextId = context_id then
    begin
        FSymbols.close;
        FEngine.Reset;
        FLoadedContextId := c_invalid_context_id;
    end;
    Result := FContexts.Remove(context_id);
end;

function TncEngineService.ResetContext(const context_id: QWord;
    const generation_id: QWord): Boolean;
var
    context: TncEngineContext;
begin
    Result := PrepareContext(context_id, generation_id, context) = 0;
    if not Result then
        Exit;
    context.ClearModifierShortcut;
    context.ClearComposition;
    if FLoadedContextId = context_id then
    begin
        // Framework reset ends the current composition but keeps the same
        // input context alive. Preserve document-local completion evidence;
        // deactivation and context destruction still perform a full reset.
        FSymbols.close;
        FEngine.Reset(True);
        SetEngineLeftContext(context);
    end;
end;

function TncEngineService.SetActive(const context_id: QWord;
    const active: Boolean; const generation_id: QWord; const program_name: string): Boolean;
var
    context: TncEngineContext;
    next_state: TncEngineState;
begin
    Result := PrepareContext(context_id, generation_id, context) = 0;
    if not Result then
        Exit;
    context.Active := active;
    if active then
    begin
        next_state := FState;
        next_state.input_mode := FProgramModes.Focus(program_name, FState);
        if (next_state.input_mode <> FState.input_mode) and not SetState(next_state) then
            Exit(False);
        Result := ActivateContext(context);
    end
    else
    begin
        // IBus may reuse an engine across clients. An old document snapshot
        // is not evidence that the next client supports surrounding text.
        context.Reset;
        if FLoadedContextId = context_id then
        begin
            FSymbols.close;
            FEngine.Reset;
            FLoadedContextId := c_invalid_context_id;
        end;
    end;
end;

function TncEngineService.SetSurrounding(const context_id: QWord;
    const text: string; const cursor_offset: Integer;
    const generation_id: QWord): Boolean;
var
    context: TncEngineContext;
begin
    Result := PrepareContext(context_id, generation_id, context) = 0;
    if not Result then
        Exit;
    context.SetSurrounding(text, cursor_offset);
    if FLoadedContextId = context_id then
        SetEngineLeftContext(context);
end;

function TncEngineService.GetState(out state: TncEngineState): Boolean;
begin
    SyncStateFromEngine;
    state := FState;
    state.custom_phrases := Copy(FState.custom_phrases);
    Result := True;
end;

function TncEngineService.SetState(const state: TncEngineState): Boolean;
var
    action: TncShortcutAction;
    clear_compositions: Boolean;
    next_config: TncEngineConfig;
    previous_config: TncEngineConfig;
    previous_state: TncEngineState;
    dictionary_changed: Boolean;
    phrase: TncCustomPhrase;
begin
    if not nc_program_list_valid(state.english_programs) then Exit(False);
    if Length(state.custom_phrases) > c_custom_phrase_max_count then Exit(False);
    for phrase in state.custom_phrases do
        if (nc_custom_phrase_key(phrase.shortcut) = '') or
            not nc_custom_phrase_text_valid(phrase.text) then Exit(False);
    if (state.candidate_page_size < c_min_candidate_page_size) or
        (state.candidate_page_size > c_max_candidate_page_size) then
        Exit(False);
    if (Ord(state.candidate_layout) < Ord(Low(TncCandidateLayout))) or
        (Ord(state.candidate_layout) > Ord(High(TncCandidateLayout))) then
        Exit(False);
    if (Ord(state.second_third_candidate_keys) < Ord(Low(TncSecondThirdCandidateKeys))) or
        (Ord(state.second_third_candidate_keys) > Ord(High(TncSecondThirdCandidateKeys))) then
        Exit(False);
    if (Ord(state.select_character_keys) > Ord(High(TncSelectCharacterKeys))) or
        (nc_resolve_second_third_candidate_keys(state.second_third_candidate_keys,
            state.candidate_page_key_scheme) <> state.second_third_candidate_keys) or
        (nc_resolve_select_character_keys(state.select_character_keys,
            state.candidate_page_key_scheme, state.second_third_candidate_keys) <> state.select_character_keys) or
        (state.wubi_mixed and ((state.dictionary_variant <> dv_simplified) or
            (state.pinyin_scheme <> pis_full_pinyin))) then
        Exit(False);
    if nc_candidate_page_key_conflicts_with_one_key_completion(
        state.candidate_page_key_scheme, state.one_key_completion_key) or
        (state.shortcuts.signature <> c_nc_shortcut_config_signature) or
        nc_shortcut_config_has_duplicates(state.shortcuts) then
        Exit(False);
    for action := Low(TncShortcutAction) to High(TncShortcutAction) do
        if not nc_shortcut_valid_for_action(nc_shortcut_for_action(
            state.shortcuts, action), action) then
            Exit(False);
    clear_compositions :=
        (state.input_mode <> FState.input_mode) or
        (state.dictionary_variant <> FState.dictionary_variant) or
        (state.pinyin_scheme <> FState.pinyin_scheme) or
        (state.wubi_mixed <> FState.wubi_mixed) or
        (state.wubi_context_order <> FState.wubi_context_order) or
        (state.wubi_auto_commit <> FState.wubi_auto_commit) or
        (state.candidate_reading_hint <> FState.candidate_reading_hint) or
        (state.tab_memory <> FState.tab_memory) or
        (state.emoji_candidates <> FState.emoji_candidates) or
        (state.shuangpin_full_pinyin <> FState.shuangpin_full_pinyin) or
        (state.fuzzy_pinyin_enabled <> FState.fuzzy_pinyin_enabled) or
        (state.fuzzy_pinyin_rules <> FState.fuzzy_pinyin_rules);
    previous_state := FState;
    previous_config := FEngine.Config;
    dictionary_changed := state.dictionary_variant <>
        previous_state.dictionary_variant;
    next_config := FEngine.Config;
    ApplyStateToConfig(state, next_config);
    try
        FEngine.update_config(next_config);
    except
        on exception_value: Exception do
        begin
            FDictionaryError := UnicodeString(exception_value.Message);
            FEngine.update_config(previous_config);
            Exit(False);
        end;
    end;
    if dictionary_changed and not FEngine.dictionary_base_ready then
    begin
        FEngine.update_config(previous_config);
        FDictionaryError := 'requested dictionary variant is unavailable';
        Exit(False);
    end;
    if PersistentStateChanged(previous_state, state) and
        not SavePersistentState(state) then
    begin
        FEngine.update_config(previous_config);
        Exit(False);
    end;
    FConfig := FEngine.Config;
    if dictionary_changed then RefreshBackgroundCharLm;
    if state.remember_program_mode <> FState.remember_program_mode then
        FProgramModes.ClearRememberedModes;
    FState := state;
    FState.custom_phrases := Copy(state.custom_phrases);
    if clear_compositions then
    begin
        FContexts.ClearCompositions;
        FSymbols.close;
        FLoadedContextId := c_invalid_context_id;
    end;
    Result := True;
end;

function TncEngineService.ClearUserDictionary: Boolean;
begin
    Result := (FEngine <> nil) and FEngine.clear_user_dictionary;
    if not Result then
        Exit;
    FContexts.ClearCompositions;
    FLoadedContextId := c_invalid_context_id;
    FEngine.Reset;
end;

function TncEngineService.ImportUserWords(const path: string; out entries, imported: Integer): Boolean;
begin
    entries := 0;
    imported := 0;
    Result := (FEngine <> nil) and FEngine.import_user_words(path, entries, imported);
    if not Result then Exit;
    // Every context and pending result was built against the previous learning.
    FContexts.ClearCompositions;
    FLoadedContextId := c_invalid_context_id;
    FEngine.Reset;
end;

function TncEngineService.ExportUserWords(const path: string; out count: Integer): Boolean;
begin
    count := 0;
    Result := (FEngine <> nil) and FEngine.export_user_words(path, count);
end;

function TncEngineService.ForgetUserWords(const path: string; out entries, removed: Integer): Boolean;
var
    content: string;
    words: TncUserWordImportEntries;
    skipped: Integer;
begin
    entries := 0;
    removed := 0;
    if (FEngine = nil) or not nc_read_user_word_import_file(path, content) or
        not nc_parse_user_word_import(content, words, skipped) or (skipped <> 0) then Exit(False);
    entries := Length(words);
    Result := (entries > 0) and FEngine.forget_user_words(words, removed);
    if not Result or (removed = 0) then Exit;
    FContexts.ClearCompositions;
    FLoadedContextId := c_invalid_context_id;
    FEngine.Reset;
end;

// A client which supplies surrounding text (even an empty string) is
// authoritative. Otherwise keep only what a passed-through key can tell us.
procedure NoteDocumentKey(engine: TncEngine; const context: TncEngineContext;
    const event: TncKeyEvent; const key: Word);
begin
    if (engine = nil) or context.HasSurrounding or (context.Composition <> '') or
        event.is_release then Exit;
    case key of
        VK_SHIFT, VK_CONTROL, VK_MENU, VK_ESCAPE, VK_F1..VK_F24: Exit;
    end;
    if (km_super in event.modifiers) or
        (((km_control in event.modifiers) or (km_alt in event.modifiers)) and
        not ((km_control in event.modifiers) and (km_alt in event.modifiers) and
            (Length(event.text) = 1))) then
        engine.note_document_typed_text(#1)
    else
        case key of
            VK_BACK: engine.note_document_typed_text(#8);
            VK_RETURN: engine.note_document_typed_text(#10);
            VK_SPACE: engine.note_document_typed_text(' ');
            VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT,
            VK_DELETE, VK_INSERT, VK_TAB: engine.note_document_typed_text(#1);
        else
            if (Length(event.text) = 1) and (event.text[1] >= ' ') and
                (event.text[1] <> #127) then
                engine.note_document_typed_text(event.text);
        end;
end;

function TncEngineService.ProcessKey(const context_id: QWord;
    const generation_id: QWord;
    const key_event: TncKeyEvent): TncEngineResult;
var
    context: TncEngineContext;
    key_code: Word;
    key_state: TncKeyState;
    shortcut_action: TncShortcutAction;
    shortcut_value: TncShortcut;
    shortcut_matched: Boolean;
    normalized_key_code: Word;
    execute_modifier_shortcut: Boolean;
    modifier_release: Boolean;
    next_state: TncEngineState;
    raw_key_state: TncKeyState;
    raw_commit_text: string;
    engine_commit_text: string;
    preceding_digit: WideChar;
begin
    nc_initialize_engine_result(Result);
    Result.error_code := PrepareContext(context_id, generation_id, context);
    case Result.error_code of
        c_engine_error_unknown_context:
            Result.error_text := 'Unknown input context';
        c_engine_error_stale_generation:
            Result.error_text := 'Stale input generation';
    end;
    if Result.error_code <> 0 then
        Exit;
    if (key_event.special_key = sk_symbol_panel) and not key_event.is_release then
    begin
        if not context.Active or not ActivateContext(context) then Exit;
        context.CancelModifierShortcut;
        context.TypedDigit := #0;
        context.OneKeyRerankPending := False;
        context.LongCompletionPending := False;
        FSymbols.open(FState);
        Result.handled := True;
        FSymbols.render(Result);
        Exit;
    end;
    if (FLoadedContextId = context_id) and FSymbols.active then
    begin
        if key_event.is_release or (key_event.special_key in [sk_shift, sk_control, sk_alt, sk_super]) then
            Exit;
        if FSymbols.process(key_event, engine_commit_text) then
        begin
            Result.handled := True;
            if (engine_commit_text <> '') and FEngine.process_panel_symbol(engine_commit_text) then
            begin
                FSymbols.remember(engine_commit_text);
                FEngine.commit_text(Result.commit_text);
                SyncContext(context);
            end;
            if FSymbols.active then FSymbols.render(Result) else PopulateResult(context, Result);
            Exit;
        end;
    end;
    if (key_event.special_key = sk_select_unlabelled_row) and
        (key_event.is_release or key_event.is_repeat or (key_event.modifiers <> []) or
        (key_event.text <> '') or (FLoadedContextId <> context_id) or
        (key_event.scan_code >= Cardinal(Length(context.Candidates)))) then Exit;
    preceding_digit := context.TypedDigit;
    if not key_event.is_release then
        context.TypedDigit := #0;
    if not KeyEventToVirtualKey(key_event, key_code, key_state) then
    begin
        if not key_event.is_release then
            context.CancelModifierShortcut;
        Exit;
    end;

    normalized_key_code := nc_normalize_shortcut_key_code(key_code);
    modifier_release := False;
    shortcut_matched := False;
    if key_event.is_release then
    begin
        if not context.FinishModifierShortcut(normalized_key_code,
            shortcut_action, execute_modifier_shortcut) then
            Exit;
        if not execute_modifier_shortcut then
            Exit;
        modifier_release := True;
        shortcut_matched := True;
    end
    else
    begin
        if context.ModifierShortcutPending and
            (normalized_key_code <> context.ModifierShortcutKeyCode) then
            context.CancelModifierShortcut;
        if km_super in key_event.modifiers then
        begin
            if FLoadedContextId = context_id then
                NoteDocumentKey(FEngine, context, key_event, key_code);
            Exit;
        end;
        shortcut_matched := nc_find_shortcut_action(FEngine.Config.shortcuts,
            key_code, key_state, shortcut_action);
        if shortcut_matched then
        begin
            shortcut_value := nc_shortcut_for_action(FEngine.Config.shortcuts,
                shortcut_action);
            if nc_shortcut_is_modifier_only(shortcut_value) then
            begin
                if key_event.is_repeat then
                    Exit;
                if not context.ModifierShortcutPending then
                    context.BeginModifierShortcut(shortcut_action,
                        normalized_key_code);
                Exit;
            end;
        end;
    end;

    if shortcut_matched then
    begin
        if key_event.is_repeat then
            Exit;
        if shortcut_action = sa_dictionary_variant_toggle then
        begin
            if FState.wubi_mixed then
            begin
                Result.handled := True;
                Exit;
            end;
            next_state := FState;
            if next_state.dictionary_variant = dv_traditional then
                next_state.dictionary_variant := dv_simplified
            else
                next_state.dictionary_variant := dv_traditional;
            Result.handled := SetState(next_state);
            if not Result.handled then
            begin
                Result.error_code := c_engine_error_dictionary_unavailable;
                Result.error_text := FDictionaryError;
            end;
            Exit;
        end;
    end;

    if not DictionaryReady then
    begin
        Result.error_code := c_engine_error_dictionary_unavailable;
        Result.error_text := 'Input dictionary is unavailable';
        Exit;
    end;
    if not ActivateContext(context) then
    begin
        Result.error_code := c_engine_error_dictionary_unavailable;
        Result.error_text := 'Input engine is unavailable';
        Exit;
    end;

    FEngine.set_punctuation_preceding_char(preceding_digit);
    if (key_event.special_key = sk_delete) and key_state.ctrl_down and
        (not key_state.alt_down) then
    begin
        if not FEngine.raw_input_selected and (context.SelectedIndex >= 0) and
            (context.SelectedIndex < Length(context.Candidates)) and
            context.Candidates[context.SelectedIndex].deletable then
        begin
            Result.handled := RemoveCandidate(context, context.SelectedIndex);
            PopulateResult(context, Result);
        end;
        if not Result.handled then
            NoteDocumentKey(FEngine, context, key_event, key_code);
        Exit;
    end;

    try
        raw_commit_text := '';
        if (key_event.special_key = sk_select_unlabelled_row) and
            ((FEngine.candidate_selection_keys <> '') or
            not FEngine.activate_candidate_page(FEngine.get_page_index, Integer(key_event.scan_code))) then
        begin
            PopulateResult(context, Result);
            Exit;
        end;
        if key_event.special_key = sk_select_raw_input then
        begin
            if key_event.is_release or key_event.is_repeat or
                (key_event.modifiers <> []) or
                not FEngine.activate_raw_input_candidate then
            begin
                PopulateResult(context, Result);
                Exit;
            end;
        end;
        if modifier_release and (shortcut_action = sa_input_mode_toggle) and
            (FState.input_mode = im_chinese) and
            (context.Composition <> '') then
        begin
            raw_key_state := Default(TncKeyState);
            if FEngine.should_handle_key(VK_RETURN, raw_key_state) and
                FEngine.process_key(VK_RETURN, raw_key_state) then
                FEngine.commit_text(raw_commit_text);
        end;

        if not FEngine.should_handle_key(key_code, key_state) then
        begin
            NoteDocumentKey(FEngine, context, key_event, key_code);
            // Only directly typed digits arm the decimal rule, never a pasted
            // number or a digit used to select a candidate.
            if (context.Composition = '') and
                (Length(key_event.text) = 1) and
                (key_event.text[1] >= '0') and (key_event.text[1] <= '9') and
                not key_state.ctrl_down and not key_state.alt_down and
                not key_state.shift_down then
                context.TypedDigit := key_event.text[1];
            if raw_commit_text <> '' then
            begin
                Result.handled := True;
                Result.commit_text := raw_commit_text;
                SyncStateFromEngine;
                PopulateResult(context, Result);
            end;
            Exit;
        end;

        Result.handled := FEngine.process_key(key_code, key_state);
        if not Result.handled then
            NoteDocumentKey(FEngine, context, key_event, key_code);
        if Result.handled then
        begin
            engine_commit_text := '';
            FEngine.commit_text(engine_commit_text);
            if raw_commit_text <> '' then
                Result.commit_text := raw_commit_text
            else
                Result.commit_text := engine_commit_text;
        end;
        SyncStateFromEngine;
        if Result.handled and FEngine.symbol_panel_requested then
        begin
            context.OneKeyRerankPending := False;
            context.LongCompletionPending := False;
            SyncContext(context);
            FSymbols.open(FState);
            FSymbols.render(Result);
            Exit;
        end;
        PopulateResult(context, Result);
        context.LongCompletionPending := False;
        context.OneKeyRerankPending := QueueOneKeyRerank(context);
        if not context.OneKeyRerankPending then
            context.LongCompletionPending := QueueLongNeuralCompletion(context);
        Result.async_pending := context.LongCompletionPending or context.OneKeyRerankPending;
    except
        on exception_value: Exception do
        begin
            Result.handled := False;
            Result.error_code := c_engine_error_dictionary_query;
            Result.error_text := UnicodeString(exception_value.Message);
            FDictionaryError := UnicodeString(exception_value.Message);
        end;
    end;
end;

function TncEngineService.PollResult(const context_id: QWord;
    const generation_id: QWord): TncEngineResult;
var
    context: TncEngineContext;
    finished: TncLocalCompletionFinished;
    reranked: TncOneKeyRerankFinished;
begin
    nc_initialize_engine_result(Result);
    context := FContexts.Find(context_id);
    if (context = nil) or (context.Generation <> generation_id) or
        not context.Active or (FLoadedContextId <> context_id) then
        Exit;
    if context.LongCompletionPending and (FLocalCompletionHost <> nil) and
        FLocalCompletionHost.TryPopFinishedFor(context_id, finished) and
        (finished.task.generation_id = generation_id) then
    begin
        context.LongCompletionPending := False;
        if finished.accepted then
            FEngine.apply_long_neural_completion(finished.task.request,
                finished.completion_result);
        Result.handled := True;
    end;
    if context.OneKeyRerankPending and (FOneKeyRerankHost <> nil) and
        FOneKeyRerankHost.TryPopFinishedFor(context_id, reranked) and
        (reranked.task.generation_id = generation_id) then
    begin
        context.OneKeyRerankPending := False;
        if (reranked.chosen >= 0) and (reranked.chosen <> reranked.task.request.incumbent) then
            FEngine.apply_one_key_rerank(reranked.task.request, reranked.chosen);
        context.LongCompletionPending := QueueLongNeuralCompletion(context);
        Result.handled := True;
    end;
    if Result.handled then PopulateResult(context, Result);
    Result.async_pending := context.LongCompletionPending or context.OneKeyRerankPending;
end;

function TncEngineService.ContextCount: Integer;
begin
    Result := FContexts.Count;
end;

procedure TncEngineService.ReleaseIdleMemory;
begin
end;

procedure TncEngineService.ClearContexts;
begin
    FContexts.Clear;
    FEngine.Reset;
    FLoadedContextId := c_invalid_context_id;
end;

function TncEngineService.DictionaryReady: Boolean;
begin
    Result := (FEngine <> nil) and FEngine.dictionary_base_ready;
end;

function TncEngineService.UserDictionaryReady: Boolean;
begin
    Result := (FEngine <> nil) and FEngine.dictionary_user_ready;
end;

function TncEngineService.RemoveUserCandidate(const context_id: QWord;
    const generation_id: QWord; const candidate_index: Integer): Boolean;
var
    context: TncEngineContext;
begin
    Result := PrepareContext(context_id, generation_id, context) = 0;
    if not Result then
        Exit;
    Result := ActivateContext(context) and
        RemoveCandidate(context, candidate_index);
end;

end.
