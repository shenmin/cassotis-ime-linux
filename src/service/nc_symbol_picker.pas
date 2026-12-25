unit nc_symbol_picker;

{$mode delphiunicode}
{$codepage utf8}
{$H+}

interface

uses
    nc_types;

type
    TncSymbolGroup = (sg_recent, sg_special, sg_number, sg_math, sg_arrow,
        sg_unit, sg_mark, sg_greek, sg_pinyin, sg_line);

    // The framework renders a page of symbols without transferring focus.
    TncSymbolPicker = class
    private
        m_active, m_traditional: Boolean;
        m_titles: array[TncSymbolGroup] of string;
        m_symbols: array[TncSymbolGroup] of TArray<string>;
        m_recent: TArray<string>;
        m_group: TncSymbolGroup;
        m_index, m_page_size: Integer;
        procedure build_groups;
        procedure select_group(group: TncSymbolGroup);
        function adjacent_group(back: Boolean): TncSymbolGroup;
    public
        procedure open(const state: TncEngineState);
        procedure close;
        procedure remember(const text: string);
        function process(const event: TncKeyEvent; out value: string): Boolean;
        procedure render(var output: TncEngineResult);
        property active: Boolean read m_active;
    end;

implementation

uses
    Math, SysUtils, nc_quick_input;

const
    c_symbol_cells = 48;


procedure TncSymbolPicker.build_groups;
var
    menu, items: TncCandidateList;
    g: TncSymbolGroup;
    i: Integer;

    procedure append(const group: TncSymbolGroup; const extra: string);
    var ch: Char;
    begin
        for ch in extra do
            m_symbols[group] := m_symbols[group] + [UnicodeString(ch)];
    end;

begin
    // Reuse the menu's labels, command keys, order and multi-character items.
    menu := nc_quick_input_candidates('u', m_traditional, Now);
    for g := sg_special to High(TncSymbolGroup) do m_symbols[g] := nil;
    for g := sg_special to sg_mark do
    begin
        i := Ord(g) - Ord(sg_special);
        m_titles[g] := menu[i].comment;
        items := nc_quick_input_candidates(menu[i].text, m_traditional, Now);
        SetLength(m_symbols[g], Length(items));
        for i := 0 to High(items) do m_symbols[g][i] := items[i].text;
    end;
    append(sg_special, '♥♡♠♣♦♩♪♫♬☀☁☂☏☎☑☒✦✧✿');
    append(sg_number, 'ⅪⅫ');
    append(sg_math, '∝∽≌≮≯⊃⊇∮∟⊿∧∨∓¹');
    append(sg_arrow, '↤↦↥↧↰↱↲↳↴↵↶↷↺↻⇄⇆⇅⇵⇋⇌⇠⇢⇡⇣⇦⇨⇧⇩➔➜➝');
    m_symbols[sg_unit] := m_symbols[sg_unit] + ['¥','₩','₽','₹','₫','฿','₱','₿',
        'mm','cm','km','m²','m³','mg','kg','mL/h','Hz','kHz','MHz','V','mA',
        'W','kW','Pa','MPa','mol','dB'];
    append(sg_mark, '～﹏‥‧•‖‵′″〃〆〖〗﹙﹚﹝﹞﹛﹜／');
    append(sg_greek, 'αβγδεζηθικλμνξοπρστυφχψωΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩ');
    append(sg_pinyin, 'āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜüêńňǹḿɑɡ');
    append(sg_line, '─│┌┐└┘├┤┬┴┼━┃┏┓┗┛┣┫┳┻╋═║╔╗╚╝╠╣╦╩╬╭╮╰╯╱╲╳┄┅┆┇░▒▓█');
    m_titles[sg_recent] := '最近使用';
    m_titles[sg_greek] := '希腊字母';
    m_titles[sg_pinyin] := '拼音音标';
    m_titles[sg_line] := '制表符号';
    if m_traditional then
    begin
        m_titles[sg_greek] := '希臘字母';
        m_titles[sg_pinyin] := '拼音音標';
        m_titles[sg_line] := '製表符號';
    end;
end;

procedure TncSymbolPicker.remember(const text: string);
var
    i: Integer;
begin
    for i := 0 to High(m_recent) do
        if m_recent[i] = text then
        begin
            Delete(m_recent, i, 1);
            Break;
        end;
    m_recent := [text] + m_recent;
    if Length(m_recent) > c_symbol_cells then SetLength(m_recent, c_symbol_cells);
end;

procedure TncSymbolPicker.select_group(group: TncSymbolGroup);
begin
    m_group := group;
    // Keep the visible order stable while the user repeats a selection.
    if group = sg_recent then m_symbols[group] := Copy(m_recent);
    m_index := 0;
end;

function TncSymbolPicker.adjacent_group(back: Boolean): TncSymbolGroup;
begin
    Result := m_group;
    repeat
        if back then
        begin
            if Result = Low(Result) then Result := High(Result) else Result := Pred(Result);
        end
        else if Result = High(Result) then Result := Low(Result) else Result := Succ(Result);
    until (Result <> sg_recent) or (Length(m_recent) > 0);
end;

procedure TncSymbolPicker.open(const state: TncEngineState);
begin
    m_traditional := state.dictionary_variant = dv_traditional;
    m_page_size := state.candidate_page_size;
    build_groups;
    if Length(m_recent) > 0 then select_group(sg_recent) else select_group(sg_special);
    m_active := True;
end;

procedure TncSymbolPicker.close;
begin
    m_active := False;
end;

function TncSymbolPicker.process(const event: TncKeyEvent; out value: string): Boolean;
var
    last, target: Integer;
begin
    value := '';
    if event.is_release or (event.special_key in [sk_shift, sk_control, sk_alt, sk_super]) then
        Exit(False);
    if event.modifiers * [km_control, km_alt, km_super] <> [] then
    begin
        close;
        Exit(False);
    end;
    Result := True;
    last := High(m_symbols[m_group]);
    case event.special_key of
        sk_escape, sk_backspace: close;
        sk_up: select_group(adjacent_group(True));
        sk_down, sk_tab: select_group(adjacent_group(km_shift in event.modifiers));
        sk_home: m_index := 0;
        sk_end: m_index := last;
        sk_left: m_index := Max(0, m_index - 1);
        sk_right: m_index := Min(last, m_index + 1);
        sk_page_up: m_index := Max(0, m_index - m_page_size);
        sk_page_down: m_index := Min(last, m_index + m_page_size);
        sk_space, sk_enter: value := m_symbols[m_group][m_index];
        sk_none:
            if event.text = '`' then select_group(adjacent_group(False))
            else if (Length(event.text) = 1) and (event.text[1] >= '1') and (event.text[1] <= '9') then
            begin
                target := Ord(event.text[1]) - Ord('1');
                if target >= m_page_size then Exit;
                Inc(target, (m_index div m_page_size) * m_page_size);
                if target <= last then
                begin
                    m_index := target;
                    value := m_symbols[m_group][target];
                end;
            end
            else
            begin
                close;
                Result := False;
            end;
        else
        begin
            close;
            Result := False;
        end;
    end;
end;

procedure TncSymbolPicker.render(var output: TncEngineResult);
var
    offset, i: Integer;
begin
    output.symbol_panel := True;
    output.page_index := m_index div m_page_size;
    output.page_count := (Length(m_symbols[m_group]) + m_page_size - 1) div m_page_size;
    offset := output.page_index * m_page_size;
    output.selected_index := m_index - offset;
    output.query_text := '↑↓ ' + m_titles[m_group] + '  ' +
        IntToStr(output.page_index + 1) + '/' + IntToStr(output.page_count) + '  PgUp/PgDn';
    SetLength(output.candidates, Min(m_page_size, Length(m_symbols[m_group]) - offset));
    for i := 0 to High(output.candidates) do
    begin
        output.candidates[i].source := cs_quick_input;
        output.candidates[i].text := m_symbols[m_group][offset + i];
    end;
    output.completion_text := '→ ' + m_titles[adjacent_group(False)];
    output.completion_is_exact_tail := True;
end;

end.
