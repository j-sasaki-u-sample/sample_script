; ==============================================================
;  BackupWatcherMini.ahk  (AutoHotkey v2)
;  外付け SSD をつないだら BunBackup を自動で動かし、結果をトースト通知で知らせる
;
;  準備
;    1. バックアップ先の外付けのいちばん上に「BACKUP_TARGET.txt」を置く (中身は空でよい)
;    2. BunBackup でバックアップ設定を作り「名前を付けて保存」で .lbk を保存する
;    3. 下の「設定」を自分の環境に書き換える
;    4. このファイルをダブルクリックで起動 (スタートアップに入れておくと常駐する)
;
;  ・起動した時点でつながっている外付けは対象外 (後からつないだ時だけ動く)
;  ・トレイアイコンの右クリック →「今すぐバックアップ」で手動実行もできる
; ==============================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; ---------------- 設定 ----------------
BUN_EXE := "C:\Tools\BunBackup\BunBackup.exe"   ; BunBackup 本体
BUN_LBK := "C:\Tools\BunBackup\PCBackup.lbk"    ; BunBackup の設定ファイル
BUN_LOG := ""        ; BunBackup のログファイル (空なら結果の判定をしない)
MARKER  := "BACKUP_TARGET.txt"                  ; バックアップ先の目印
; --------------------------------------

global known := ReadyDrives()       ; 今つながっているドライブ
global running := false

A_IconTip := "BackupWatcherMini"
A_TrayMenu.Insert("1&", "今すぐバックアップ", (*) => (d := FindTarget()) ? RunBackup(d) : Toast("バックアップ先の外付けが見つかりません", true))
A_TrayMenu.Insert("2&")
SetTimer(CheckDrives, 3000)          ; 3 秒ごとに新しいドライブを調べる

; 新しくつながったドライブに目印があればバックアップ
CheckDrives() {
    global known
    now := ReadyDrives()
    for L in StrSplit(now)
        if !InStr(known, L) && FileExist(L ":\" MARKER) {
            known := now
            RunBackup(L)
            return
        }
    known := now
}

RunBackup(L) {
    global running
    if running
        return
    if !FileExist(BUN_EXE) || !FileExist(BUN_LBK)
        return Toast("BunBackup か設定ファイル (.lbk) が見つかりません。設定を確認してください", true)
    if ProcessExist("BunBackup.exe")    ; 起動中の BunBackup がいると /AUTO が正しく終わりを待てない
        return Toast("BunBackup が起動中です。終了してから「今すぐバックアップ」を選んでください", true)

    running := true
    start := A_Now
    Toast("外付け (" L ":) を検出しました。バックアップを開始します")
    try RunWait('"' BUN_EXE '" /AUTO:"' BUN_LBK '"', , "Min")
    catch as e {
        running := false
        return Toast("BunBackup を起動できません: " e.Message, true)
    }
    running := false

    min := DateDiff(A_Now, start, "Minutes")
    errors := CountErrors(start)
    if (errors = "")
        Toast("バックアップが終わりました (" min " 分)。安全な取り外しをしてから外してください")
    else if (errors = 0)
        Toast("バックアップ完了 (" min " 分)。安全な取り外しをしてから外してください")
    else
        Toast("バックアップでエラーが " errors " 件ありました。BunBackup のログを確認してください", true)
}

; BunBackup のログから今回のエラー件数を読む ("" = 判定できない)
;   ログの 1 回分: 【2026/12/06 18:17:46】 … の後に「エラーファイル<TAB>件数」がある
CountErrors(start) {
    if (BUN_LOG = "" || !FileExist(BUN_LOG))
        return ""
    text := FileRead(BUN_LOG)
    pos := 0, last := ""
    while (p := RegExMatch(text, "【(\d{4})/(\d\d)/(\d\d) (\d\d):(\d\d):(\d\d)】", &m, pos + 1))
        pos := p, last := m
    if !last
        return ""
    t := last[1] last[2] last[3] last[4] last[5] last[6]
    if (DateDiff(t, start, "Seconds") < -10)     ; 最後の記録が今回より前 = ログが書かれていない
        return ""
    return RegExMatch(SubStr(text, pos), "エラーファイル\t(\d+)", &e) ? Integer(e[1]) : ""
}

FindTarget() {
    for L in StrSplit(ReadyDrives())
        if FileExist(L ":\" MARKER)
            return L
    return ""
}

ReadyDrives() {
    s := ""
    for L in StrSplit(DriveGetList())
        try if (DriveGetStatus(L ":\") = "Ready")
            s .= L
    return s
}

; Windows 10/11 では TrayTip がトースト通知として表示される
Toast(msg, isError := false) => TrayTip(msg, "バックアップ", isError ? "Iconx" : "Iconi")
