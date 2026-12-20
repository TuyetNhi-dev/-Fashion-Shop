/* QLShopMvc: web ASP.NET Core MVC (.NET 10) cho QLShopThoiTrang.
   Đăng nhập Cookie, 2 cổng: nhân viên /Admin/Login, khách /Account/Login. Phân quyền [Authorize(Roles=...)].
   Dùng lại lớp Db (tham số hóa), MatKhau (PBKDF2) của QLShopApi. Chạy: dotnet run --urls http://localhost:5090 */
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using QLShopWeb;

var b = WebApplication.CreateBuilder(args);
b.Services.AddControllersWithViews();
b.Services.AddRazorPages();
// JSON giữ nguyên tiếng Việt có dấu; khóa của bảng đọc từ CSDL viết camelCase (cho site.js)
b.Services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.Encoder = System.Text.Encodings.Web.JavaScriptEncoder.Create(System.Text.Unicode.UnicodeRanges.All);
    o.SerializerOptions.DictionaryKeyPolicy = System.Text.Json.JsonNamingPolicy.CamelCase;
});           // trang bán hàng kiểu cũ (Pages/), dùng chung đăng nhập Cookie
b.Services.AddDistributedMemoryCache();
b.Services.AddSession(o => { o.IdleTimeout = TimeSpan.FromHours(8); o.Cookie.HttpOnly = true; o.Cookie.IsEssential = true; });
b.Services.AddSingleton(new Db(b.Configuration.GetConnectionString("QLShop")
    ?? throw new InvalidOperationException("Thiếu ConnectionStrings:QLShop")));
b.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme).AddCookie(o =>
{
    o.LoginPath = "/Account/Login";
    o.AccessDeniedPath = "/Home/Forbidden";
    o.ExpireTimeSpan = TimeSpan.FromHours(8);
    // nhân viên bị khóa (TrangThai = 0) mất quyền ngay ở request kế tiếp, không đợi cookie hết hạn
    o.Events.OnValidatePrincipal = async c =>
    {
        if (c.Principal?.IsInRole("KhachHang") != false) return;
        var id = c.Principal.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
        var con = await c.HttpContext.RequestServices.GetRequiredService<Db>()
            .BangAsync("SELECT 1 AS Ok FROM dbo.NhanVien WHERE MaNV = @id AND TrangThai = 1", Db.P("@id", int.Parse(id ?? "0")));
        if (con.Count == 0) { c.RejectPrincipal(); await c.HttpContext.SignOutAsync(); }
    };
    // vào /Admin/* khi chưa đăng nhập -> cổng nhân viên
    o.Events.OnRedirectToLogin = c =>
    {
        c.Response.Redirect(c.Request.Path.StartsWithSegments("/Admin") ? "/Admin/Login" : c.RedirectUri);
        return Task.CompletedTask;
    };
});
var app = b.Build();
app.UseStatusCodePagesWithReExecute("/Home/Loi", "?ma={0}");
app.UseStaticFiles();
app.UseRouting();
app.UseSession();
app.UseAuthentication();
// Cookie là nguồn đăng nhập duy nhất; các trang Pages/ đọc người dùng từ session nên đồng bộ session theo claim mỗi request
app.Use(async (ctx, next) =>
{
    var u = ctx.User;
    if (u.Identity?.IsAuthenticated == true && u.FindFirst("uid")?.Value != ctx.Session.GetString("uid"))
    {
        ctx.Session.Clear();
        ctx.Session.SetString("uid", u.FindFirst("uid")!.Value);
        var id = int.Parse(u.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
        var ten = u.Identity.Name ?? "";
        if (u.IsInRole("KhachHang")) ctx.Session.DangNhap(id, u.FindFirst("sdt")?.Value ?? "", ten);
        else ctx.Session.DangNhapNhanVien(id, 0, ten, u.FindFirst(System.Security.Claims.ClaimTypes.Role)?.Value ?? "", "");
    }
    await next();
});
app.UseAuthorization();
app.MapRazorPages();
app.MapApi();   // /api/giohang... cho site.js (thêm giỏ, sửa giỏ, thanh toán)
app.MapControllerRoute("default", "{controller=Home}/{action=Index}/{id?}");
app.Run();
