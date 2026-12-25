unit nc_program_mode;

{$codepage utf8}
{$mode delphiunicode}
{$H+}

interface

uses
    SysUtils, Generics.Collections, nc_types;

type
    // Only one engine service holds the modes, even when clients reuse an
    // input context. Neither program identities nor their modes go to disk.
    TncProgramModeTracker = class
    private
        FCurrent: string;
        FListed, FHaveFocus: Boolean;
        FShared: TncInputMode;
        FModes: TDictionary<string, TncInputMode>;
    public
        constructor Create;
        destructor Destroy; override;
        function Focus(const program_name: string; const state: TncEngineState): TncInputMode;
        procedure ClearRememberedModes;
    end;

function nc_program_list_valid(const value: string): Boolean;
function nc_program_list_contains(const value, name: string): Boolean;

implementation

function nc_program_list_valid(const value: string): Boolean;
var
    ch: Char;
begin
    if Length(UTF8Encode(value)) > c_max_program_list_bytes then Exit(False);
    for ch in value do
        if Ord(ch) < 32 then Exit(False);
    Result := True;
end;

function program_id(const value: string): string;
begin
    Result := LowerCase(Trim(ExtractFileName(Trim(value))));
end;

function nc_program_list_contains(const value, name: string): Boolean;
var
    part: string;
begin
    if name = '' then Exit(False);
    for part in value.Split([',', ';', #$3001, #$FF0C, #$FF1B]) do
        if program_id(part) = name then Exit(True);
    Result := False;
end;

constructor TncProgramModeTracker.Create;
begin
    inherited Create;
    FModes := TDictionary<string, TncInputMode>.Create;
end;

destructor TncProgramModeTracker.Destroy;
begin
    FModes.Free;
    inherited;
end;

procedure TncProgramModeTracker.ClearRememberedModes;
begin
    // FListed describes the program on entry, even if the list was edited
    // while it was active. Its temporary mode must not replace FShared.
    FModes.Clear;
end;

function TncProgramModeTracker.Focus(const program_name: string;
    const state: TncEngineState): TncInputMode;
var
    name: string;
begin
    name := program_id(program_name);
    Result := state.input_mode;
    if FHaveFocus and (name = FCurrent) then Exit;
    // An anonymous client shares the ordinary mode but never acquires an
    // entry of its own. In particular it must not inherit a terminal override.
    if FHaveFocus and state.remember_program_mode and (FCurrent <> '') then
    begin
        if FModes.Count >= 512 then FModes.Clear;
        FModes.AddOrSetValue(FCurrent, state.input_mode);
    end;
    if not FListed then FShared := state.input_mode;
    FHaveFocus := True;
    FCurrent := name;
    FListed := nc_program_list_contains(state.english_programs, name);
    if state.remember_program_mode and (name <> '') and FModes.TryGetValue(name, Result) then Exit;
    if FListed then Result := im_english else Result := FShared;
end;

end.
