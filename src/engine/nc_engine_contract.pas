unit nc_engine_contract;

{$codepage utf8}
{$mode delphiunicode}
{$H+}

interface

uses
    nc_types;

type
    TncEngineCore = class abstract
    public
        function CreateContext(const context_id: QWord): Boolean; virtual; abstract;
        function DestroyContext(const context_id: QWord): Boolean; virtual; abstract;
        function ResetContext(const context_id: QWord;
            const generation_id: QWord): Boolean; virtual; abstract;
        function SetActive(const context_id: QWord; const active: Boolean;
            const generation_id: QWord; const program_name: string = ''): Boolean; virtual; abstract;
        function SetSurrounding(const context_id: QWord; const text: string;
            const cursor_offset: Integer; const generation_id: QWord): Boolean;
            virtual; abstract;
        function GetState(out state: TncEngineState): Boolean;
            virtual; abstract;
        function SetState(const state: TncEngineState): Boolean;
            virtual; abstract;
        function ClearUserDictionary: Boolean; virtual; abstract;
        function ImportUserWords(const path: string; out entries, imported: Integer): Boolean; virtual;
        function ExportUserWords(const path: string; out count: Integer): Boolean; virtual;
        function ForgetUserWords(const path: string; out entries, removed: Integer): Boolean; virtual;
        function ProcessKey(const context_id: QWord; const generation_id: QWord;
            const key_event: TncKeyEvent): TncEngineResult; virtual; abstract;
        function PollResult(const context_id: QWord;
            const generation_id: QWord): TncEngineResult; virtual;
    end;

implementation

function TncEngineCore.ImportUserWords(const path: string; out entries, imported: Integer): Boolean;
begin
    entries := 0;
    imported := 0;
    Result := False;
end;

function TncEngineCore.ExportUserWords(const path: string; out count: Integer): Boolean;
begin
    count := 0;
    Result := False;
end;

function TncEngineCore.ForgetUserWords(const path: string; out entries, removed: Integer): Boolean;
begin
    entries := 0;
    removed := 0;
    Result := False;
end;

function TncEngineCore.PollResult(const context_id: QWord;
    const generation_id: QWord): TncEngineResult;
begin
    nc_initialize_engine_result(Result);
end;

end.
