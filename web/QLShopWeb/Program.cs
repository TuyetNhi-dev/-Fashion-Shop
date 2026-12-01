/* =====================================================================
   QLShopWeb: website bán online của shop thời trang (ASP.NET Core Razor Pages)
   Kết nối SQL Server bằng login web.shop (role r_WebApp, mục 7.1 báo cáo):
   chỉ gọi procedure và đọc vw_TonKho, KhuyenMai; mọi quy tắc nghiệp vụ nằm trong CSDL.

   CÁCH CHẠY
     1. SSMS: đã chạy 01 -> 05, 09, rồi sql/11_Web.sql.
     2. Bật Mixed Mode (SQL Server and Windows Authentication) như ghi ở đầu file 09,
        restart dịch vụ SQL Server (SQLEXPRESS). Login web.shop mới đăng nhập được.
     3. Mở terminal ở thư mục web/QLShopWeb:   dotnet run
        rồi mở trình duyệt: http://localhost:5080
     Đổi server hoặc mật khẩu: sửa ConnectionStrings:QLShop trong appsettings.json.
   ===================================================================== */
using QLShopWeb;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddRazorPages();
builder.Services.AddDistributedMemoryCache();
builder.Services.AddSession(o =>
{
    o.IdleTimeout = TimeSpan.FromHours(2);
    o.Cookie.HttpOnly = true;
    o.Cookie.IsEssential = true;
});
builder.Services.AddSingleton(new Db(
    builder.Configuration.GetConnectionString("QLShop")
    ?? throw new InvalidOperationException("Thiếu ConnectionStrings:QLShop trong appsettings.json")));

var app = builder.Build();

app.UseStaticFiles();
app.UseRouting();
app.UseSession();
app.MapRazorPages();

app.Run();
