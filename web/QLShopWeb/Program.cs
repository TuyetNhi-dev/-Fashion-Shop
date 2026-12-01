/* =====================================================================
   QLShopWeb: website bán online của shop thời trang (ASP.NET Core Razor Pages)
   Kết nối SQL Server bằng login web.shop (role r_WebApp, mục 7.1 báo cáo):
   chỉ gọi procedure và đọc vw_TonKho, KhuyenMai; mọi quy tắc nghiệp vụ nằm trong CSDL.

   CÁCH CHẠY
     1. SSMS: đã chạy 01 -> 05, 09, 12 -> 16, rồi 11, 17 (mật khẩu khách), 18 (bán chạy),
        19 (tài khoản nhân viên, mật khẩu mẫu NhanVien@2026).
     2. Bật Mixed Mode (SQL Server and Windows Authentication) như ghi ở đầu file 09,
        restart dịch vụ SQL Server (SQLEXPRESS). Login web.shop mới đăng nhập được.
     3. Mở terminal ở thư mục web/QLShopWeb:   dotnet run
        rồi mở trình duyệt: http://localhost:5080          (bán hàng cho khách)
                            http://localhost:5080/quanly/  (quản trị cho nhân viên)
                            http://localhost:5080/api.html (tài liệu + thử REST API)
     Đổi server hoặc mật khẩu: sửa ConnectionStrings:QLShop trong appsettings.json
     (máy cá nhân: appsettings.Development.json, file này không đưa lên git).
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
builder.Services.AddOpenApi();
// JSON giữ nguyên tiếng Việt có dấu (không thoát thành \uXXXX); khóa của bảng đọc từ CSDL cũng viết camelCase
builder.Services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.Encoder = System.Text.Encodings.Web.JavaScriptEncoder.Create(System.Text.Unicode.UnicodeRanges.All);
    o.SerializerOptions.DictionaryKeyPolicy = System.Text.Json.JsonNamingPolicy.CamelCase;
});
var ketNoiWeb = builder.Configuration.GetConnectionString("QLShop")
    ?? throw new InvalidOperationException("Thiếu ConnectionStrings:QLShop trong appsettings.json");
builder.Services.AddSingleton(new Db(ketNoiWeb));
// Trang quản trị (ApiQuanLy.cs) cần quyền rộng hơn web.shop: đặt ConnectionStrings:QLShopNoiBo, không có thì dùng chung
builder.Services.AddKeyedSingleton("noibo", new Db(builder.Configuration.GetConnectionString("QLShopNoiBo") ?? ketNoiWeb));

var app = builder.Build();

app.UseDefaultFiles();  // /quanly/ -> wwwroot/quanly/index.html
app.UseStaticFiles();
app.UseRouting();
app.UseSession();
app.MapRazorPages();
app.MapApi();          // REST API /api/... cho khách hàng (Api.cs)
app.MapApiQuanLy();    // REST API /api/admin/... cho nhân viên (ApiQuanLy.cs), giao diện /quanly/
app.MapOpenApi();      // mô tả API: /openapi/v1.json, xem tại /api.html

app.Run();
