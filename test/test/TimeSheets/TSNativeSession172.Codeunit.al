/// <summary>Issue 172: background session that runs one TransferToJournal request, used by the two-session acceptance test.</summary>
codeunit 97133 "TS Native Session 172"
{
    TableNo = "Name/Value Buffer";

    trigger OnRun()
    var
        TempArgument: Record "Message Argument ori" temporary;
        MsgInterface: Interface "Msg Interface ori";
        Request: JsonObject;
    begin
        Request.ReadFrom(Rec.Value);
        TempArgument.Init();
        TempArgument.ID := CreateGuid();
        TempArgument."Type" := "Message Type ori"::"Projects.TimeSheet.TransferToJournal";
        TempArgument."Version" := TempArgument."Version"::"1.0";
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        MsgInterface := TempArgument.GetMessageTypeInterface();
        MsgInterface.ExecuteBifrostTask(TempArgument);
    end;
}
