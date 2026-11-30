# PTC letter numbering - double-click "دریافت شماره.bat"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Indicator = Join-Path $PSScriptRoot 'PTC-Indicator.xlsx'
$SheetPass = 'ptc'
$DataDir   = Join-Path $env:APPDATA 'PTC'
$NameFile  = Join-Path $DataDir 'name.txt'
$HistFile  = Join-Path $DataDir 'history.txt'
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null

function Get-JalaliToday {
    $pc = New-Object System.Globalization.PersianCalendar
    $d = Get-Date
    '{0}/{1:00}/{2:00}' -f $pc.GetYear($d), $pc.GetMonth($d), $pc.GetDayOfMonth($d)
}

# ---------------- form ----------------
$font  = New-Object System.Drawing.Font('Tahoma', 11)
$form  = New-Object System.Windows.Forms.Form
$form.Text = 'دریافت شماره نامه PTC'
$form.RightToLeft = 'Yes'; $form.RightToLeftLayout = $true
$form.Size = New-Object System.Drawing.Size(560, 600)
$form.StartPosition = 'CenterScreen'; $form.Font = $font
$form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false

function Add-Field($label, $top, $height) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $label; $l.Location = New-Object System.Drawing.Point(20, ($top + 4)); $l.Size = New-Object System.Drawing.Size(110, 26)
    $form.Controls.Add($l)
    $t = New-Object System.Windows.Forms.TextBox
    $t.Location = New-Object System.Drawing.Point(135, $top); $t.Size = New-Object System.Drawing.Size(380, $height)
    if ($height -gt 30) { $t.Multiline = $true }
    $form.Controls.Add($t)
    return $t
}
$tName = Add-Field 'اسم شما:'     20 28
$tSubj = Add-Field 'موضوع نامه:'  60 28
$tTo   = Add-Field 'خطاب به:'     100 28
$tNote = Add-Field 'توضیحات:'     140 50
if (Test-Path $NameFile) { $tName.Text = (Get-Content $NameFile -Encoding UTF8 -Raw).Trim() }

$btn = New-Object System.Windows.Forms.Button
$btn.Text = 'دریافت شماره'; $btn.Location = New-Object System.Drawing.Point(135, 205); $btn.Size = New-Object System.Drawing.Size(380, 45)
$btn.BackColor = [System.Drawing.Color]::FromArgb(31, 56, 100); $btn.ForeColor = 'White'
$btn.Font = New-Object System.Drawing.Font('Tahoma', 13, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btn)

$lNum = New-Object System.Windows.Forms.Label
$lNum.Location = New-Object System.Drawing.Point(20, 262); $lNum.Size = New-Object System.Drawing.Size(495, 50)
$lNum.TextAlign = 'MiddleCenter'; $lNum.BorderStyle = 'FixedSingle'
$lNum.BackColor = [System.Drawing.Color]::FromArgb(221, 235, 247)
$lNum.Font = New-Object System.Drawing.Font('Tahoma', 20, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($lNum)

$lMsg = New-Object System.Windows.Forms.Label
$lMsg.Location = New-Object System.Drawing.Point(20, 318); $lMsg.Size = New-Object System.Drawing.Size(495, 48)
$form.Controls.Add($lMsg)

$lH = New-Object System.Windows.Forms.Label
$lH.Text = 'شماره‌هایی که گرفته‌ام:'; $lH.Location = New-Object System.Drawing.Point(20, 370); $lH.Size = New-Object System.Drawing.Size(300, 24)
$form.Controls.Add($lH)
$list = New-Object System.Windows.Forms.ListBox
$list.Location = New-Object System.Drawing.Point(20, 396); $list.Size = New-Object System.Drawing.Size(495, 140)
$list.Font = New-Object System.Drawing.Font('Tahoma', 10)
$form.Controls.Add($list)
function Load-History {
    $list.Items.Clear()
    if (Test-Path $HistFile) {
        $lines = @(Get-Content $HistFile -Encoding UTF8)
        [array]::Reverse($lines)
        foreach ($l in $lines) { if ($l) { [void]$list.Items.Add($l) } }
    }
}
Load-History

function Show-Msg($text, $isError) {
    $lMsg.Text = $text
    $lMsg.ForeColor = $(if ($isError) { 'DarkRed' } else { 'DarkGreen' })
    [System.Windows.Forms.Application]::DoEvents()
}

# ---------------- main action ----------------
function Get-Number {
    $who = $tName.Text.Trim(); $subj = $tSubj.Text.Trim()
    $lNum.Text = ''
    if (-not $who)  { Show-Msg 'اول اسم خودتان را بنویسید.' $true; return }
    if (-not $subj) { Show-Msg 'موضوع نامه را بنویسید.' $true; return }
    if (-not (Test-Path $Indicator)) { Show-Msg 'فایل اندیکاتور پیدا نشد. شبکه یا روشن بودن کامپیوتر دفتر را بررسی کنید.' $true; return }
    Set-Content -Path $NameFile -Value $who -Encoding UTF8

    $btn.Enabled = $false; $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    Show-Msg 'در حال ثبت... چند ثانیه صبر کنید.' $false
    $m = [Type]::Missing
    $excel = $null; $wb = $null; $num = $null; $err = $null
    try {
        $excel = New-Object -ComObject Excel.Application
        $excel.Visible = $false; $excel.DisplayAlerts = $false; $excel.ScreenUpdating = $false
        for ($i = 1; $i -le 20; $i++) {
            # Open(Filename, UpdateLinks, ReadOnly, Format, Password, WriteResPassword, IgnoreReadOnlyRecommended, Origin, Delimiter, Editable, Notify)
            $wb = $excel.Workbooks.Open($Indicator, 0, $false, $m, $m, $m, $true, $m, $m, $false, $false)
            if (-not $wb.ReadOnly) { break }
            $wb.Close($false); $wb = $null
            Show-Msg "فایل اندیکاتور دست کس دیگری است، در حال تلاش دوباره... ($i)" $false
            Start-Sleep -Seconds 1
        }
        if (-not $wb) { $err = 'فایل اندیکاتور الان باز است (احتمالاً دست مسئول دفتر). یک دقیقه دیگر دوباره بزنید.' }
        else {
            $ws = $wb.Worksheets.Item(1); $st = $wb.Worksheets.Item(2)
            $last = $ws.Cells.Item($ws.Rows.Count, 1).End(-4162).Row   # xlUp
            if ($last -le 6) { $last = 6; $serial = [int]$st.Range('B3').Value2 }
            else { $serial = [int]$excel.WorksheetFunction.Max($ws.Range("A7:A$last")) + 1 }
            $num = '{0}{1}' -f $st.Range('B2').Value2, $serial
            $r = $last + 1
            $ws.Unprotect($SheetPass)
            $ws.Cells.Item($r, 1).Value2  = $serial
            $ws.Cells.Item($r, 2).Value2  = $num
            $ws.Cells.Item($r, 3).Value2  = $who
            $ws.Cells.Item($r, 4).NumberFormat = '@'
            $ws.Cells.Item($r, 4).Value2  = (Get-JalaliToday)
            $ws.Cells.Item($r, 5).Value2  = $subj
            $ws.Cells.Item($r, 6).Value2  = $tTo.Text.Trim()
            $ws.Cells.Item($r, 7).Value2  = $tNote.Text.Trim()
            $ws.Cells.Item($r, 8).Value2  = $st.Range('B4').Value2
            $ws.Cells.Item($r, 10).Value2 = (Get-Date).ToOADate()
            $ws.Cells.Item($r, 11).Value2 = $env:USERNAME
            # Protect(Password, DrawingObjects, Contents, Scenarios, UserInterfaceOnly, AllowFormattingCells, AllowFormattingColumns, AllowFormattingRows, ..., AllowFiltering)
            $ws.Protect($SheetPass, $true, $true, $true, $false, $false, $true, $true, $false, $false, $false, $false, $false, $false, $true)
            $wb.Save()
        }
    } catch {
        $num = $null
        $err = 'ثبت نشد و شماره‌ای گرفته نشد. دوباره امتحان کنید. (' + $_.Exception.Message + ')'
    } finally {
        if ($wb)    { try { $wb.Close($false) } catch {} }
        if ($excel) { try { $excel.Quit() } catch {}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($excel) }
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        $btn.Enabled = $true; $form.Cursor = [System.Windows.Forms.Cursors]::Default
    }

    if ($err) { Show-Msg $err $true; return }
    $lNum.Text = $num
    Add-Content -Path $HistFile -Value ('{0}  |  {1}  |  {2}' -f $num, (Get-JalaliToday), $subj) -Encoding UTF8
    Load-History
    $tSubj.Text = ''; $tTo.Text = ''; $tNote.Text = ''
    Show-Msg 'شماره ثبت شد. همین شماره را روی نامه بنویسید.' $false
}

$btn.Add_Click({ Get-Number })
[void]$form.ShowDialog()
