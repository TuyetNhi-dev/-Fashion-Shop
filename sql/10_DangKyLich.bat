@echo off
rem =====================================================================
rem  Do an CSDL nang cao - QLShopThoiTrang
rem  10_DangKyLich.bat: dang ky 3 lich sao luu trong Task Scheduler (muc 7.2)
rem     FULL : Chu nhat 23:00
rem     DIFF : Thu 2 - Thu 7, 23:00
rem     LOG  : moi 15 phut
rem  Chay mot lan (chay lai thi ghi de nho /F). Truoc do nen chay file
rem  10_BackupRestore.sql de da co ban FULL dau tien (DIFF, LOG can co FULL).
rem
rem  /IT: tac vu chay duoi tai khoan Windows dang dung, chi khi tai khoan nay
rem       dang dang nhap, khong can luu mat khau. Tai khoan nay phai la sysadmin
rem       cua SQL Server (thuong la tai khoan da cai SQL Express).
rem  Muon chay ca khi khong ai dang nhap: thay /IT bang /RU SYSTEM (chay file nay
rem  bang "Run as administrator"), va cap quyen cho login NT AUTHORITY\SYSTEM:
rem  BACKUP can db_backupoperator trong QLShopThoiTrang, RESTORE VERIFYONLY can
rem  quyen CREATE DATABASE (role dbcreator).
rem
rem  Xem lich : schtasks /Query /TN "QLShop\SaoLuu_LOG" /V /FO LIST
rem  Chay thu : schtasks /Run /TN "QLShop\SaoLuu_FULL"
rem  Xoa lich : schtasks /Delete /TN "QLShop\SaoLuu_FULL" /F   (tuong tu DIFF, LOG)
rem =====================================================================
setlocal
set "BAT=%~dp010_SaoLuu_TheoLich.bat"

schtasks /Create /F /TN "QLShop\SaoLuu_FULL" /TR "\"%BAT%\" FULL" /SC WEEKLY /D SUN /ST 23:00 /IT
schtasks /Create /F /TN "QLShop\SaoLuu_DIFF" /TR "\"%BAT%\" DIFF" /SC WEEKLY /D MON,TUE,WED,THU,FRI,SAT /ST 23:00 /IT
schtasks /Create /F /TN "QLShop\SaoLuu_LOG"  /TR "\"%BAT%\" LOG"  /SC MINUTE /MO 15 /IT

echo.
schtasks /Query /TN "QLShop\SaoLuu_FULL"
schtasks /Query /TN "QLShop\SaoLuu_DIFF"
schtasks /Query /TN "QLShop\SaoLuu_LOG"
pause
