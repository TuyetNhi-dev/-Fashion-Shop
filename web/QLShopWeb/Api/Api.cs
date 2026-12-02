/* =====================================================================
   REST API (JSON) cho website bán online, đường dẫn gốc /api.
   Dùng chung CSDL, stored procedure và session với các trang Razor:
   đăng nhập qua API cũng là đăng nhập trên web và ngược lại (cookie .AspNetCore.Session).
   Tài liệu và thử trực tiếp: http://localhost:5080/api.html

   Lỗi trả JSON { "loi": "..." }:
     400 dữ liệu sai / lỗi nghiệp vụ từ CSDL (THROW 50xxx)
     401 chưa đăng nhập, 404 không tìm thấy, 500 lỗi CSDL khác.
   Chống CSRF: mọi POST/PUT nhận body JSON (application/json), trình duyệt không gửi
   loại này chéo trang nếu không qua CORS preflight, và API không bật CORS.
   ===================================================================== */
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb;

public record DangKyReq(string HoTen, string SoDienThoai, string? Email, string MatKhau, string NhapLaiMatKhau);
public record DangNhapReq(string SoDienThoai, string MatKhau);
public record ThemGioReq(int MaBT, int SoLuong);
public record SuaGioReq(int SoLuong);
public record ThanhToanReq(string PhuongThuc, string? MaCode, int DiemSuDung);

public record BienTheRes(int MaBT, string SKU, string Mau, string KichCo, decimal GiaBan, decimal GiaHienTai,
                         int SoLuongTon, string TinhTrang, string? Anh);
public record SanPhamRes(int MaSP, string TenSP, string DanhMuc, string ThuongHieu, decimal GiaThapNhat, decimal GiaCaoNhat,
                         bool DangSale, string? TenSale, int SoLuongDaBan, bool BestSeller, string? Anh,
                         List<BienTheRes> BienThe);
public record DonHangRes(DonHang DonHang, List<DongDon> ChiTiet);

public static class Api
{
    internal static IResult Loi(int ma, string thongBao) => Results.Json(new { loi = thongBao }, statusCode: ma);

    /// <summary>Lỗi CSDL của mọi API trong nhóm: nghiệp vụ (THROW 50xxx), CHECK/FK (547), trùng (2601/2627)
    /// -> 400 kèm lời giải thích tiếng Việt; lỗi khác -> 500.</summary>
    internal static RouteGroupBuilder BatLoiCsdl(this RouteGroupBuilder nhom) => nhom.AddEndpointFilter(async (ctx, next) =>
    {
        try { return await next(ctx); }
        catch (SqlException ex) { return Loi(ex.Number is >= 50000 or 547 or 2601 or 2627 ? 400 : 500, ThongBao(ex)); }
    });

    private static SanPhamRes TaoSanPham(IGrouping<int, BienThe> g, Dictionary<int, int> banChay, HashSet<int> top)
    {
        var dau = g.First();
        var sale = g.FirstOrDefault(b => b.DangSale);
        return new SanPhamRes(g.Key, dau.TenSP, dau.TenDM, dau.TenTH,
            g.Min(b => b.GiaHienTai), g.Max(b => b.GiaHienTai), sale is not null, sale?.TenSale,
            banChay.GetValueOrDefault(g.Key), top.Contains(g.Key), dau.DuongDanAnh,
            g.Select(b => new BienTheRes(b.MaBT, b.SKU, b.TenMau, b.TenKichCo, b.GiaBan, b.GiaHienTai,
                                         b.SoLuongTon, b.TinhTrang, b.DuongDanAnh)).ToList());
    }

    public static void MapApi(this WebApplication app)
    {
        var api = app.MapGroup("/api").BatLoiCsdl();

        // ---------- Công khai: sản phẩm, danh mục, khuyến mãi ----------

        api.MapGet("/sanpham", async (Db db, string? dm, string? tab, string? q) =>
        {
            if (tab is not (null or "moi" or "banchay" or "sale"))
                return Loi(400, "tab phải là moi, banchay hoặc sale.");
            var ds = (await db.LayBienTheAsync()).AsEnumerable();
            if (dm is not null) ds = ds.Where(b => b.TenDM == dm);
            if (!string.IsNullOrWhiteSpace(q)) ds = ds.Where(b => b.TenSP.Contains(q.Trim(), StringComparison.CurrentCultureIgnoreCase));
            var banChay = await db.LayBanChayAsync();
            var top = NghiepVu.Top4(banChay);
            return Results.Ok(NghiepVu.NhomTheoTab(ds, tab, banChay).Select(g => TaoSanPham(g, banChay, top)));
        }).WithSummary("Danh sách sản phẩm (lọc ?dm=Áo thun, ?tab=moi|banchay|sale, ?q=từ khóa)");

        api.MapGet("/sanpham/{maSP:int}", async (Db db, int maSP) =>
        {
            var g = (await db.LayBienTheAsync()).Where(b => b.MaSP == maSP).GroupBy(b => b.MaSP).FirstOrDefault();
            if (g is null) return Loi(404, "Không có sản phẩm này hoặc đã ngừng bán.");
            var banChay = await db.LayBanChayAsync();
            return Results.Ok(TaoSanPham(g, banChay, NghiepVu.Top4(banChay)));
        }).WithSummary("Chi tiết một sản phẩm kèm các biến thể (màu, size, giá, tồn)");

        api.MapGet("/danhmuc", async (Db db) => Results.Ok((await db.LayBienTheAsync()).Select(b => b.TenDM).Distinct().Order()))
           .WithSummary("Các danh mục đang có hàng");

        api.MapGet("/khuyenmai", async (Db db) => Results.Ok(await db.LayKhuyenMaiAsync()))
           .WithSummary("Mã khuyến mãi đang dùng được");

        api.MapGet("/phuongthucthanhtoan", () =>
            Results.Ok(NghiepVu.DsPhuongThuc.Select(p => new { ma = p.Ma, ten = p.Ten })))
           .WithSummary("Các phương thức thanh toán");

        // ---------- Tài khoản ----------

        var tk = api.MapGroup("/taikhoan");

        tk.MapPost("/dangky", async (Db db, DangKyReq r) =>
        {
            var sdt = (r.SoDienThoai ?? "").Trim();
            var loi = await db.DangKyAsync((r.HoTen ?? "").Trim(), sdt,
                                           string.IsNullOrWhiteSpace(r.Email) ? null : r.Email.Trim(),
                                           r.MatKhau ?? "", r.NhapLaiMatKhau ?? "");
            return loi is null
                ? Results.Json(new { thongBao = "Đăng ký thành công. Vui lòng đăng nhập." }, statusCode: 201)
                : Loi(400, loi);
        }).WithSummary("Đăng ký (không tự đăng nhập). Mật khẩu 8–64 ký tự, có hoa, thường, số, ký tự đặc biệt");

        tk.MapPost("/dangnhap", async (Db db, HttpContext http, DangNhapReq r) =>
        {
            return await db.DangNhapAsync(http, (r.SoDienThoai ?? "").Trim(), r.MatKhau ?? "") is string hoTen
                ? Results.Ok(new { maKH = http.Session.MaKH(), hoTen })
                : Loi(401, "Số điện thoại hoặc mật khẩu không đúng.");
        }).WithSummary("Đăng nhập; trả cookie phiên dùng cho các API cần đăng nhập");

        tk.MapPost("/dangxuat", (HttpContext http) =>
        {
            http.Session.Clear();
            return Results.NoContent();
        }).WithSummary("Đăng xuất");

        // ---------- Cần đăng nhập ----------

        var can = api.MapGroup("").AddEndpointFilter(async (ctx, next) =>
            ctx.HttpContext.Session.MaKH() is null ? Loi(401, "Chưa đăng nhập.") : await next(ctx));
        static int MaKH(HttpContext http) => http.Session.MaKH()!.Value;

        can.MapGet("/taikhoan/toi", async (Db db, HttpContext http) =>
        {
            var kh = (await db.ProcAsync("dbo.sp_Web_TimKhachHang", KhachHangWeb.Doc,
                                         P("@SoDienThoai", http.Session.SoDienThoai()))).FirstOrDefault();
            return kh is null ? Loi(404, "Không tìm thấy khách hàng.") : Results.Ok(kh);
        }).WithSummary("Thông tin thành viên: điểm tích lũy, hạng, % giảm");

        can.MapGet("/giohang", async (Db db, HttpContext http) =>
        {
            var dong = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", MaKH(http)));
            http.Session.DatSoMonGio(dong.Sum(d => d.SoLuong));
            return Results.Ok(new { dong, soMon = dong.Sum(d => d.SoLuong), tamTinh = dong.Sum(d => d.ThanhTien),
                                    duHang = dong.All(d => d.DuHang) });
        }).WithSummary("Xem giỏ hàng (giá hiện tại, tồn kho, tạm tính)");

        can.MapPost("/giohang", async (Db db, HttpContext http, ThemGioReq r) =>
        {
            if (r.SoLuong < 1) return Loi(400, "Số lượng phải từ 1 trở lên.");
            var moi = await db.ThemVaoGioAsync(http.Session, MaKH(http), r.MaBT, r.SoLuong);
            return Results.Ok(new { maBT = r.MaBT, soLuong = moi });
        }).WithSummary("Thêm vào giỏ (cộng dồn với số đang có)");

        can.MapPut("/giohang/{maBT:int}", async (Db db, HttpContext http, int maBT, SuaGioReq r) =>
        {
            if (r.SoLuong < 0) return Loi(400, "Số lượng không được âm.");
            await db.ChayAsync("dbo.sp_ThemVaoGioHang", P("@MaKH", MaKH(http)), P("@MaBT", maBT), P("@SoLuong", r.SoLuong));
            return Results.Ok(new { maBT, soLuong = r.SoLuong });
        }).WithSummary("Đặt lại số lượng một món (0 = bỏ khỏi giỏ)");

        can.MapDelete("/giohang/{maBT:int}", async (Db db, HttpContext http, int maBT) =>
        {
            await db.ChayAsync("dbo.sp_ThemVaoGioHang", P("@MaKH", MaKH(http)), P("@MaBT", maBT), P("@SoLuong", 0));
            return Results.NoContent();
        }).WithSummary("Bỏ một món khỏi giỏ");

        can.MapPost("/giohang/thanhtoan", async (Db db, HttpContext http, ThanhToanReq r) =>
        {
            if (!NghiepVu.DsPhuongThuc.Any(p => p.Ma == r.PhuongThuc))
                return Loi(400, "Phương thức phải là TIENMAT, CHUYENKHOAN, THE hoặc VIDIENTU.");
            if (r.DiemSuDung < 0) return Loi(400, "Điểm sử dụng không được âm.");
            var maHD = await db.ThanhToanAsync(http.Session, MaKH(http), r.PhuongThuc, r.MaCode, r.DiemSuDung);
            return Results.Json(new { maHD, thongBao = $"Đặt hàng thành công. Mã hóa đơn: {maHD}." }, statusCode: 201);
        }).WithSummary("Thanh toán giỏ: tạo hóa đơn, trừ tồn, áp mã KM, dùng điểm (lỗi thì giỏ giữ nguyên)");

        can.MapGet("/goiy", async (Db db, HttpContext http, int? top) =>
            Results.Ok(await db.LayGoiYAsync(MaKH(http), Math.Clamp(top ?? 4, 1, 20))))
           .WithSummary("Gợi ý sản phẩm thường được mua cùng giỏ hàng / lịch sử mua (AI, file 22)");

        can.MapGet("/donhang", async (Db db, HttpContext http) =>
        {
            var don = await db.ProcAsync("dbo.sp_Web_DonHangCuaToi", DonHang.Doc, P("@MaKH", MaKH(http)));
            var ct = (await db.ProcAsync("dbo.sp_Web_ChiTietDonHang", DongDon.Doc, P("@MaKH", MaKH(http)))).ToLookup(d => d.MaHD);
            return Results.Ok(don.Select(d => new DonHangRes(d, ct[d.MaHD].ToList())));
        }).WithSummary("Các đơn hàng của tôi kèm chi tiết");

        can.MapGet("/donhang/{maHD:int}", async (Db db, HttpContext http, int maHD) =>
        {
            // Chỉ tìm trong đơn của chính khách: không xem được đơn người khác
            var don = (await db.ProcAsync("dbo.sp_Web_DonHangCuaToi", DonHang.Doc, P("@MaKH", MaKH(http))))
                      .FirstOrDefault(d => d.MaHD == maHD);
            if (don is null) return Loi(404, "Không có đơn hàng này trong tài khoản của bạn.");
            var ct = (await db.ProcAsync("dbo.sp_Web_ChiTietDonHang", DongDon.Doc, P("@MaKH", MaKH(http))))
                     .Where(d => d.MaHD == maHD).ToList();
            return Results.Ok(new DonHangRes(don, ct));
        }).WithSummary("Chi tiết một đơn hàng của tôi");
    }
}
