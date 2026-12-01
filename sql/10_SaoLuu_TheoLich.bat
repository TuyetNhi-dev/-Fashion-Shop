@echo off
rem =====================================================================
rem  Do an CSDL nang cao - QLShopThoiTrang
rem  10_SaoLuu_TheoLich.bat: thay cho job SQL Agent (ban Express khong co Agent)
rem  Cach dung:   10_SaoLuu_TheoLich.bat FULL ^| DIFF ^| LOG
rem  Task Scheduler goi file nay theo lich (dang ky bang 10_DangKyLich.bat).
rem   1. Goi sqlcmd chay 10_SaoLuu_TheoLich.sql: BACKUP ... WITH CHECKSUM
rem      roi RESTORE VERIFYONLY
rem   2. Xoa file cu: FULL (.bak) qua 28 ngay, DIFF (.dif) va LOG (.trn) qua 14 ngay
rem   3. Ghi nhat ky vao %THU%\SaoLuu.log
rem  File chi dung ky tu ASCII de cmd doc dung, khong phu thuoc code page.
rem =====================================================================
setlocal

set "SERVER=DESKTOP-Q39RSO5\SQLEXPRESS"
set "THU=D:\Backup\QLShop"
set "NHATKY=%THU%\SaoLuu.log"
set "LOAI=%~1"
set "DUOI="

if /I "%LOAI%"=="FULL" (set "DUOI=bak" & set "GIU=28")
if /I "%LOAI%"=="DIFF" (set "DUOI=dif" & set "GIU=14")
if /I "%LOAI%"=="LOG"  (set "DUOI=trn" & set "GIU=14")
if not defined DUOI (
    echo Tham so phai la FULL, DIFF hoac LOG.
    exit /b 2
)

if not exist "%THU%" mkdir "%THU%"

sqlcmd -S "%SERVER%" -E -b -f 65001 -v Loai=%LOAI% Thu="%THU%" -i "%~dp010_SaoLuu_TheoLich.sql" >> "%NHATKY%" 2>&1
if errorlevel 1 (
    echo %date% %time%  LOI khi sao luu %LOAI%, xem cac dong phia tren >> "%NHATKY%"
    exit /b 1
)

rem forfiles bao loi khi khong co file nao du cu, nen an thong bao do
forfiles /p "%THU%" /m *.%DUOI% /d -%GIU% /c "cmd /c del @path" >nul 2>&1

exit /b 0
