Attribute VB_Name = "PTCNumber"
Option Explicit
' PTC letter numbering - takes the next number from the shared indicator file.
' All Persian texts are read from the sheets, so this module is plain ASCII.

Private Const PWD As String = "ptc"        ' protection password of the indicator file
Private Const MAX_TRIES As Long = 20       ' seconds to wait if the file is busy

Public Sub GetLetterNumber()
    Dim req As Worksheet, cfg As Worksheet
    Set req = ThisWorkbook.Worksheets(1)
    Set cfg = ThisWorkbook.Worksheets(2)

    Dim path As String, who As String, subj As String, toWhom As String, note As String
    path = Trim$(CStr(cfg.Range("B2").Value))
    who = Trim$(CStr(req.Range("C4").Value))
    subj = Trim$(CStr(req.Range("C6").Value))
    toWhom = Trim$(CStr(req.Range("C7").Value))
    note = Trim$(CStr(req.Range("C8").Value))

    req.Range("C12").Value = ""
    If who = "" Then ShowStatus cfg.Range("B4").Value, True: Exit Sub
    If subj = "" Then ShowStatus cfg.Range("B5").Value, True: Exit Sub
    If Not FileExists(path) Then ShowStatus cfg.Range("B6").Value, True: Exit Sub
    If IsOpenHere(path) Then ShowStatus cfg.Range("B8").Value, True: Exit Sub

    Application.ScreenUpdating = False
    Application.DisplayAlerts = False
    Application.EnableEvents = False

    ' --- open the indicator for writing; only one PC can hold it at a time ---
    Dim wb As Workbook, tries As Long
    For tries = 1 To MAX_TRIES
        Set wb = Nothing
        On Error Resume Next
        Set wb = Workbooks.Open(Filename:=path, UpdateLinks:=0, ReadOnly:=False, _
                                Notify:=False, AddToMru:=False)
        On Error GoTo 0
        If Not wb Is Nothing Then
            If Not wb.ReadOnly Then Exit For
            wb.Close SaveChanges:=False
            Set wb = Nothing
        End If
        ShowStatus cfg.Range("B7").Value & " (" & tries & ")", False
        Application.ScreenUpdating = True: Application.ScreenUpdating = False
        WaitSeconds 1
    Next tries

    If wb Is Nothing Then
        RestoreApp
        ShowStatus cfg.Range("B8").Value, True
        Exit Sub
    End If

    ' --- compute next number and write the row ---
    Dim ws As Worksheet, st As Worksheet
    Set ws = wb.Worksheets(1)
    Set st = wb.Worksheets(2)

    Dim lastRow As Long, nextSerial As Long, num As String, r As Long
    lastRow = ws.Cells(ws.Rows.Count, 1).End(xlUp).Row
    If lastRow < 6 Then lastRow = 6
    If lastRow = 6 Then
        nextSerial = CLng(st.Range("B3").Value)
    Else
        nextSerial = CLng(Application.WorksheetFunction.Max(ws.Range("A7:A" & lastRow))) + 1
    End If
    num = CStr(st.Range("B2").Value) & CStr(nextSerial)
    r = lastRow + 1

    Dim ok As Boolean
    On Error GoTo SaveFailed
    ws.Unprotect PWD
    ws.Cells(r, 1).Value = nextSerial
    ws.Cells(r, 2).Value = num
    ws.Cells(r, 3).Value = who
    ws.Cells(r, 4).NumberFormat = "@"
    ws.Cells(r, 4).Value = JalaliToday()
    ws.Cells(r, 5).Value = subj
    ws.Cells(r, 6).Value = toWhom
    ws.Cells(r, 7).Value = note
    ws.Cells(r, 8).Value = st.Range("B4").Value
    ws.Cells(r, 10).Value = Now
    ws.Cells(r, 11).Value = Environ$("USERNAME")
    ws.Protect PWD, AllowFiltering:=True, AllowFormattingColumns:=True, AllowFormattingRows:=True
    wb.Save
    ok = True
CloseIt:
    On Error Resume Next
    wb.Close SaveChanges:=False
    On Error GoTo 0
    RestoreApp

    If Not ok Then ShowStatus cfg.Range("B9").Value, True: Exit Sub

    ' --- show result and keep a personal history ---
    req.Range("C12").Value = num
    Dim h As Long
    h = req.Cells(req.Rows.Count, 5).End(xlUp).Row + 1
    If h < 5 Then h = 5
    req.Cells(h, 5).Value = num
    req.Cells(h, 6).NumberFormat = "@"
    req.Cells(h, 6).Value = JalaliToday()
    req.Cells(h, 7).Value = subj
    req.Range("C6:C8").ClearContents
    ShowStatus cfg.Range("B3").Value, False
    ThisWorkbook.Save
    Exit Sub

SaveFailed:
    Resume CloseIt
End Sub

Private Sub ShowStatus(ByVal msg As String, ByVal isError As Boolean)
    With ThisWorkbook.Worksheets(1).Range("C13")
        .Value = msg
        If isError Then .Font.Color = RGB(192, 0, 0) Else .Font.Color = RGB(0, 128, 0)
    End With
End Sub

Private Sub RestoreApp()
    Application.DisplayAlerts = True
    Application.EnableEvents = True
    Application.ScreenUpdating = True
End Sub

Private Sub WaitSeconds(ByVal s As Single)
    Dim t As Single: t = Timer
    Do While Timer < t + s And Timer >= t
        DoEvents
    Loop
End Sub

Private Function FileExists(ByVal p As String) As Boolean
    On Error Resume Next
    FileExists = (Len(p) > 0) And (Len(Dir$(p)) > 0)
End Function

Private Function IsOpenHere(ByVal p As String) As Boolean
    Dim w As Workbook
    For Each w In Application.Workbooks
        If StrComp(w.FullName, p, vbTextCompare) = 0 Then IsOpenHere = True: Exit Function
    Next w
End Function

' Solar Hijri (Persian) date for today, e.g. 1405/09/09
Public Function JalaliToday() As String
    Dim gy As Long, gm As Long, gd As Long, gy2 As Long, days As Long
    Dim jy As Long, jm As Long, jd As Long, gdm As Variant
    gdm = Array(0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334)
    gy = Year(Date): gm = Month(Date): gd = Day(Date)
    If gm > 2 Then gy2 = gy + 1 Else gy2 = gy
    days = 355666 + 365 * gy + (gy2 + 3) \ 4 - (gy2 + 99) \ 100 + (gy2 + 399) \ 400 + gd + gdm(gm - 1)
    jy = -1595 + 33 * (days \ 12053)
    days = days Mod 12053
    jy = jy + 4 * (days \ 1461)
    days = days Mod 1461
    If days > 365 Then
        jy = jy + (days - 1) \ 365
        days = (days - 1) Mod 365
    End If
    If days < 186 Then
        jm = 1 + days \ 31: jd = 1 + days Mod 31
    Else
        jm = 7 + (days - 186) \ 30: jd = 1 + (days - 186) Mod 30
    End If
    JalaliToday = jy & "/" & Format$(jm, "00") & "/" & Format$(jd, "00")
End Function
