using System.Data;
using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using QLShopWeb;
using static QLShopWeb.Db;

namespace QLShopMvc.Controllers;

public record Truong(string Ten, string Nhan, string Loai = "text", string? Goi = null, string? Gt = null);
public record FormVM(string TieuDe, string Action, Truong[] Truongs, string? GhiChu = null);
public record BangVM(string TieuDe, List<Dictionary<string, object?>> Dong, string? GhiChu = null, string? Bang = null, string? Khoa = null,
                     string? LinkSua = null, string? LinkThem = null);
public record BaoCaoVM(DateTime Tu, DateTime Den, List<List<Dictionary<string, object?>>> Bang, string? Loi);
public record DoiTraVM(int? MaHD, List<Dictionary<string, object?>> Dong, List<Dictionary<string, object?>> Doi);
/// <summary>Một bảng sửa được qua trang quản trị. Tên bảng/cột là hằng trong mã (không lấy từ người dùng); giá trị luôn đi qua tham số.</summary>
public record Cot(string Ten, string Nhan, string Loai = "text", bool ChiThem = false);
public record BangCfg(string Bang, string Khoa, string TieuDe, string Sql, bool Sua, Cot[] Cot);

/// <summary>Dữ liệu nhập sai do web tự phát hiện (không phải lỗi từ CSDL); <c>Chay</c> hiện nó thành thông báo lỗi.</summary>
public class LoiNhap(string thongBao) : Exception(thongBao);

/// <summary>Đăng nhập cookie, dùng chung cho 2 cổng. Vai trò lưu trong Claim Role.</summary>
public abstract class CoSo(Db db) : Controller
{
    protected readonly Db db = db;
    // MaVaiTro trong bảng VaiTro -> tên vai trò dùng trong [Authorize(Roles = "...")]
    protected static readonly Dictionary<int, string> VaiTro = new()
    {
        [1] = "Admin", [2] = "QuanLy", [3] = "ThuNgan", [4] = "ThuKho", [5] = "KeToan",
        [6] = "CSKH", [7] = "Marketing", [8] = "TuVan", [9] = "BaoVe", [10] = "GiaoHang",
    };

    protected Task DangNhap(int id, string ten, string vaiTro, string? sdt = null) => HttpContext.SignInAsync(
        CookieAuthenticationDefaults.AuthenticationScheme,
        new ClaimsPrincipal(new ClaimsIdentity(
            [new Claim(ClaimTypes.NameIdentifier, id.ToString()), new Claim(ClaimTypes.Name, ten), new Claim(ClaimTypes.Role, vaiTro),
             new Claim("uid", Guid.NewGuid().ToString()), new Claim("sdt", sdt ?? "")],
            CookieAuthenticationDefaults.AuthenticationScheme)));

    /// <summary>Kiểm tra nhân viên; nhân viên nghỉ việc (TrangThai = 0) bị loại ngay trong câu truy vấn. Đúng thì đăng nhập cookie.</summary>
    protected async Task<bool> DangNhapNhanVien(string tenDangNhap, string matKhau)
    {
        var kq = await db.BangAsync(
            """
            SELECT nv.MaNV, nv.HoTen, nv.MaVaiTro, tk.MatKhauHash
            FROM dbo.TaiKhoanNhanVien tk
            JOIN dbo.NhanVien nv ON nv.MaNV = tk.MaNV
            JOIN dbo.VaiTro vt ON vt.MaVaiTro = nv.MaVaiTro
            WHERE nv.TenDangNhap = @u AND nv.TrangThai = 1
            """, P("@u", tenDangNhap));
        var dung = MatKhau.Dung(matKhau, kq.Count == 1 ? (string)kq[0]["MatKhauHash"]! : NghiepVu.BamGia);
        if (kq.Count != 1 || !dung) return false;
        await DangNhap((int)kq[0]["MaNV"]!, (string)kq[0]["HoTen"]!, VaiTro[(int)kq[0]["MaVaiTro"]!]);
        return true;
    }

    protected int MaDangNhap => int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    protected IActionResult Bang(string tieuDe, List<Dictionary<string, object?>> dong, string? ghiChu = null, string? bang = null, string? khoa = null,
                                 string? linkSua = null, string? linkThem = null)
        => View("~/Views/Shared/Bang.cshtml", new BangVM(tieuDe, dong, ghiChu, bang, khoa, linkSua, linkThem));

    /// <summary>Gom các ô sl_{MaSP} (và dg_{MaSP} khi nhập hàng) của trang chọn hàng thành bảng cho TVP; ô trống / 0 bị bỏ qua.</summary>
    protected DataTable Chon(bool coGia)
    {
        var t = new DataTable();
        t.Columns.Add("MaSP", typeof(int)); t.Columns.Add("SoLuong", typeof(int));
        if (coGia) t.Columns.Add("DonGiaNhap", typeof(int));
        foreach (var k in Request.Form.Keys.Where(k => k.StartsWith("sl_")))
        {
            if (!int.TryParse(Request.Form[k], out var n) || n <= 0) continue;
            var id = int.Parse(k[3..]);
            var r = t.NewRow(); r[0] = id; r[1] = n;
            if (coGia) r[2] = int.Parse(Request.Form["dg_" + id].ToString());
            t.Rows.Add(r);
        }
        if (t.Rows.Count == 0) throw new FormatException();
        return t;
    }

    protected async Task<List<Dictionary<string, object?>>> DsHang() => await db.BangAsync(
        "SELECT MaSP, SKU, TenSP, TenMau, TenKichCo, GiaBan, SoLuongTon FROM dbo.vw_TonKho WHERE DangKinhDoanh = 1 ORDER BY TenSP, TenMau, ThuTuKichCo");

    protected IActionResult Form(string tieuDe, string action, string? ghiChu, params Truong[] t)
        => View("~/Views/Shared/Form.cshtml", new FormVM(tieuDe, action, t, ghiChu));

    /// <summary>Chạy một thao tác ghi; lỗi nghiệp vụ của CSDL hiện lên thanh thông báo, rồi quay về trang <paramref name="quayLai"/>.</summary>
    protected async Task<IActionResult> Chay(Func<Task<string>> thaoTac, string quayLai)
    {
        try { TempData["Msg"] = await thaoTac(); }
        catch (SqlException ex) { TempData["Err"] = ThongBao(ex); }
        catch (LoiNhap ex) { TempData["Err"] = ex.Message; }
        catch (FormatException) { TempData["Err"] = "Dữ liệu nhập không hợp lệ, hoặc chưa chọn món nào."; }
        return RedirectToAction(quayLai);
    }

    protected string? F(string k) => Request.Form[k].ToString() is { Length: > 0 } s ? s.Trim() : null;
    protected int? FInt(string k) => F(k) is { } s ? int.Parse(s) : null;
}

public class HomeController(Db db) : CoSo(db)
{
    [Route("Home/Forbidden")]
    public IActionResult Forbidden() { Response.StatusCode = 403; return View(); }

    [Route("Home/Loi")]
    public IActionResult Loi(int ma) { Response.StatusCode = ma; return View(ma == 403 ? "Forbidden" : "Loi", ma); }
}

// ===================== Cổng khách hàng =====================
public class AccountController(Db db) : CoSo(db)
{
    [HttpGet] public IActionResult Login() => View();

    [HttpPost]
    public async Task<IActionResult> Login(string soDienThoai, string matKhau, string? returnUrl)
    {
        soDienThoai = soDienThoai.Trim();
        // có @ = email khách: đổi ra số điện thoại rồi đăng nhập như thường.
        // KhachHang.Email không có ràng buộc duy nhất, nên chỉ nhận khi khớp đúng một tài khoản web.
        if (soDienThoai.Contains('@'))
        {
            var kh = await db.BangAsync(
                "SELECT kh.SoDienThoai FROM dbo.KhachHang kh JOIN dbo.TaiKhoanWeb tw ON tw.MaKH = kh.MaKH WHERE kh.Email = @e",
                P("@e", soDienThoai));
            if (kh.Count != 1)
            {
                MatKhau.Dung(matKhau, NghiepVu.BamGia);  // tốn thời gian như khi kiểm tra thật
                ViewBag.Loi = kh.Count > 1 ? "Email này gắn với nhiều tài khoản, vui lòng đăng nhập bằng số điện thoại."
                                           : "Tài khoản hoặc mật khẩu không đúng.";
                return View();
            }
            soDienThoai = (string)kh[0]["SoDienThoai"]!;
        }
        // có chữ cái = tên đăng nhập nhân viên (như trang đăng nhập cũ): vào luôn trang quản trị
        if (!soDienThoai.All(char.IsAsciiDigit))
        {
            if (await DangNhapNhanVien(soDienThoai, matKhau)) return RedirectToAction("Index", "Admin");
            ViewBag.Loi = "Tài khoản hoặc mật khẩu không đúng."; return View();
        }
        var kq = await db.ProcAsync("dbo.sp_Web_LayMatKhau", r => (MaKH: r.GetInt32(0), HoTen: r.GetString(1), Bam: r.GetString(2)),
                                    P("@SoDienThoai", soDienThoai));
        var dung = MatKhau.Dung(matKhau, kq.Count == 1 ? kq[0].Bam : NghiepVu.BamGia);
        if (kq.Count != 1 || !dung) { ViewBag.Loi = "Tài khoản hoặc mật khẩu không đúng."; return View(); }
        await DangNhap(kq[0].MaKH, kq[0].HoTen, "KhachHang", soDienThoai);
        TempData["Msg"] = $"Xin chào {kq[0].HoTen}!";
        return Url.IsLocalUrl(returnUrl) ? Redirect(returnUrl) : Redirect("/");
    }

    [HttpGet] public IActionResult Register() => View();

    [HttpPost]
    public async Task<IActionResult> Register(string hoTen, string soDienThoai, string? email, string matKhau, string nhapLai)
    {
        // KhachHang + TaiKhoanWeb(MaKH, MatKhauHash, NgayTao) được thêm trong sp_Web_DangKy; mật khẩu băm PBKDF2
        var loi = await db.DangKyAsync(hoTen, soDienThoai, string.IsNullOrWhiteSpace(email) ? null : email, matKhau, nhapLai);
        if (loi is not null) { ViewBag.Loi = loi; return View(); }
        TempData["Msg"] = "Đăng ký thành công, mời đăng nhập.";
        return RedirectToAction(nameof(Login));
    }

    public async Task<IActionResult> Logout()
    {
        await HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        HttpContext.Session.Clear();
        return Redirect("/");
    }
}

// ===================== Cổng nhân viên =====================
[Route("Admin/[action]")]
public class AdminController(Db db, IWebHostEnvironment env) : CoSo(db)
{
    const string Chung = "Admin,QuanLy,ThuNgan,ThuKho,KeToan,CSKH,Marketing,TuVan,BaoVe,GiaoHang";

    [HttpGet] public IActionResult Login() => View();

    [HttpPost]
    public async Task<IActionResult> Login(string tenDangNhap, string matKhau)
    {
        if (!await DangNhapNhanVien(tenDangNhap, matKhau)) { ViewBag.Loi = "Tên đăng nhập hoặc mật khẩu không đúng, hoặc tài khoản đã bị khóa."; return View(); }
        return RedirectToAction(nameof(Index));
    }

    public async Task<IActionResult> Logout()
    {
        await HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        HttpContext.Session.Clear();
        return RedirectToAction(nameof(Login));
    }

    [Authorize(Roles = Chung)]
    // MAX_GRANT_PERCENT: câu này xin 22 MB RAM mà chỉ dùng 3 MB; máy thiếu RAM thì chờ cấp tới quá 30 giây (lỗi 500)
    public async Task<IActionResult> Index() => View(
        User.IsInRole("Admin") || User.IsInRole("QuanLy")
            ? await db.BangAsync("SELECT TOP 12 Nam, Thang, SoHoaDon, DoanhThuBan, TienHoan, DoanhThuThuan FROM dbo.vw_DoanhThuThang ORDER BY Nam DESC, Thang DESC OPTION (MAX_GRANT_PERCENT = 1)")
            : new List<Dictionary<string, object?>>());

    // ---------- Admin: cấp tài khoản nhân viên; chỉ khóa / mở lại, KHÔNG xóa ----------
    async Task<string> DsVaiTro() => string.Join(";", (await db.BangAsync("SELECT MaVaiTro, TenVaiTro FROM dbo.VaiTro ORDER BY MaVaiTro"))
        .Select(r => $"{r["MaVaiTro"]}={r["TenVaiTro"]}"));

    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> NhanVien() => View(await db.BangAsync(
        """
        SELECT nv.MaNV, nv.HoTen, nv.TenDangNhap, nv.SoDienThoai, vt.TenVaiTro, nv.TrangThai, nv.NgayVaoLam,
               CAST(IIF(EXISTS (SELECT 1 FROM dbo.TaiKhoanNhanVien tk WHERE tk.MaNV = nv.MaNV), 1, 0) AS BIT) AS CoTaiKhoan
        FROM dbo.NhanVien nv JOIN dbo.VaiTro vt ON vt.MaVaiTro = nv.MaVaiTro ORDER BY nv.TrangThai DESC, nv.MaNV
        """));

    [Authorize(Roles = "Admin"), HttpGet]
    public async Task<IActionResult> CapTaiKhoan() => Form("Cấp tài khoản nhân viên", "CapTaiKhoan",
        "Tạo nhân viên mới kèm tài khoản đăng nhập. Tên đăng nhập phải có chữ cái (chỉ gồm chữ, số, dấu chấm, gạch dưới). Mật khẩu ban đầu: 8-64 ký tự, có chữ hoa, chữ thường, số, ký tự đặc biệt; nhân viên nên đổi sau.",
        new("HoTen", "Họ tên"), new("TenDangNhap", "Tên đăng nhập"), new("MatKhau", "Mật khẩu ban đầu", "password"),
        new("MaVaiTro", "Vai trò", "select", await DsVaiTro(), "3"), new("NgaySinh", "Ngày sinh (đủ 18 tuổi)", "date"),
        new("GioiTinh", "Giới tính", "select", "Nam=Nam;Nữ=Nữ", "Nam"), new("SoDienThoai", "Số điện thoại (10-11 chữ số)"),
        new("Email", "Email (không bắt buộc)", "email"), new("LuongCoBan", "Lương cơ bản", "number", null, "0"));

    [Authorize(Roles = "Admin"), HttpPost]
    public Task<IActionResult> CapTaiKhoan(IFormCollection _) => Chay(async () =>
    {
        var ten = F("TenDangNhap") ?? "";
        if (!System.Text.RegularExpressions.Regex.IsMatch(ten, @"^(?=.*[A-Za-z])[A-Za-z0-9_.]{3,50}$"))
            throw new LoiNhap("Tên đăng nhập 3-50 ký tự, gồm chữ, số, dấu chấm, gạch dưới và phải có ít nhất một chữ cái.");
        var loi = MatKhau.LoiDoManh(F("MatKhau") ?? "", F("SoDienThoai") ?? "");
        if (loi is not null) throw new LoiNhap(loi);
        await db.LenhAsync(
            """
            SET XACT_ABORT ON; BEGIN TRAN;
            INSERT dbo.NhanVien (HoTen, NgaySinh, GioiTinh, SoDienThoai, Email, TenDangNhap, LuongCoBan, MaVaiTro)
            VALUES (@hoten, @ns, @gt, @sdt, @email, @ten, @luong, @vt);
            INSERT dbo.TaiKhoanNhanVien (MaNV, MatKhauHash) VALUES (SCOPE_IDENTITY(), @hash);
            COMMIT; SELECT 1;
            """, P("@hoten", F("HoTen")), P("@ns", DateTime.Parse(F("NgaySinh") ?? throw new FormatException())), P("@gt", F("GioiTinh")),
                 P("@sdt", F("SoDienThoai")), P("@email", F("Email")), P("@ten", ten), P("@luong", decimal.Parse(F("LuongCoBan") ?? "0")),
                 P("@vt", FInt("MaVaiTro")), P("@hash", MatKhau.Bam(F("MatKhau")!)));
        return $"Đã cấp tài khoản '{ten}'.";
    }, nameof(NhanVien));

    /// <summary>Khóa (bat = 0) hoặc mở lại (bat = 1) tài khoản. Không có thao tác xóa tài khoản nhân viên.</summary>
    [Authorize(Roles = "Admin"), HttpPost]
    public Task<IActionResult> DoiTrangThai(int id, int bat) => Chay(async () =>
    {
        if (bat == 0 && id == MaDangNhap) throw new LoiNhap("Không thể tự khóa tài khoản đang đăng nhập.");
        if (bat == 0)
        {
            var conLai = await db.LenhAsync(
                "SELECT COUNT(*) FROM dbo.NhanVien WHERE MaVaiTro = 1 AND TrangThai = 1 AND MaNV <> @id", P("@id", id));
            var laAdmin = await db.LenhAsync("SELECT COUNT(*) FROM dbo.NhanVien WHERE MaNV = @id AND MaVaiTro = 1 AND TrangThai = 1", P("@id", id));
            if (laAdmin == 1 && conLai == 0) throw new LoiNhap("Phải còn ít nhất một Admin đang hoạt động.");
        }
        if (await db.LenhAsync("UPDATE dbo.NhanVien SET TrangThai = @b WHERE MaNV = @id; SELECT @@ROWCOUNT", P("@b", bat == 1), P("@id", id)) == 0)
            throw new LoiNhap("Không tìm thấy tài khoản nhân viên này.");
        return bat == 1 ? "Đã mở lại tài khoản." : "Đã khóa tài khoản (nhân viên không đăng nhập được, dữ liệu vẫn giữ).";
    }, nameof(NhanVien));

    [Authorize(Roles = "Admin"), HttpGet]
    public async Task<IActionResult> SuaNV(int id)
    {
        var nv = await db.BangAsync("SELECT HoTen, TenDangNhap, MaVaiTro FROM dbo.NhanVien WHERE MaNV = @id", P("@id", id));
        if (nv.Count == 0) return NotFound();
        return Form($"Sửa tài khoản {nv[0]["TenDangNhap"]} ({nv[0]["HoTen"]})", $"SuaNV?id={id}",
            "Đổi vai trò và/hoặc đặt lại mật khẩu. Để trống mật khẩu thì giữ mật khẩu cũ.",
            new("MaVaiTro", "Vai trò", "select", await DsVaiTro(), nv[0]["MaVaiTro"]!.ToString()),
            new("MatKhauMoi", "Mật khẩu mới (không bắt buộc)", "password"));
    }

    [Authorize(Roles = "Admin"), HttpPost]
    public Task<IActionResult> SuaNV(int id, IFormCollection _) => Chay(async () =>
    {
        var vt = FInt("MaVaiTro") ?? throw new FormatException();
        if (id == MaDangNhap && vt != 1) throw new LoiNhap("Không thể tự bỏ vai trò Admin của chính mình.");
        if (F("MatKhauMoi") is { } mk && MatKhau.LoiDoManh(mk, "") is { } loi) throw new LoiNhap(loi);
        await db.LenhAsync("UPDATE dbo.NhanVien SET MaVaiTro = @vt WHERE MaNV = @id; SELECT @@ROWCOUNT", P("@vt", vt), P("@id", id));
        // Nhân viên chưa có dòng TaiKhoanNhanVien thì tạo mới, để mật khẩu đặt lại không bị bỏ qua
        if (F("MatKhauMoi") is { } mk2)
            await db.LenhAsync(
                """
                UPDATE dbo.TaiKhoanNhanVien SET MatKhauHash = @h, NgayDoiMK = SYSDATETIME() WHERE MaNV = @id;
                IF @@ROWCOUNT = 0 INSERT dbo.TaiKhoanNhanVien (MaNV, MatKhauHash) VALUES (@id, @h);
                SELECT 1
                """, P("@h", MatKhau.Bam(mk2)), P("@id", id));
        return "Đã cập nhật tài khoản.";
    }, nameof(NhanVien));

    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> VaiTroDs() => Bang("Vai trò", await db.BangAsync("SELECT MaVaiTro, TenVaiTro, MoTa FROM dbo.VaiTro ORDER BY MaVaiTro"));

    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> TaiKhoan() => Bang("Tài khoản", await db.BangAsync(
        """
        SELECT N'Nhân viên' AS Loai, nv.TenDangNhap AS DinhDanh, nv.HoTen, tk.NgayDoiMK AS Ngay FROM dbo.TaiKhoanNhanVien tk JOIN dbo.NhanVien nv ON nv.MaNV = tk.MaNV
        UNION ALL
        SELECT N'Khách hàng', kh.SoDienThoai, kh.HoTen, tw.NgayTao FROM dbo.TaiKhoanWeb tw JOIN dbo.KhachHang kh ON kh.MaKH = tw.MaKH
        ORDER BY 1, 2
        """));

    // ---------- Quản lý: danh mục, khuyến mãi, hạng ----------
    const string QL = "Admin,QuanLy";

    // ---------- Ảnh sản phẩm: tải lên từ web, lưu file vào wwwroot/images và ghi đường dẫn vào HinhAnh ----------
    // Ảnh gắn theo MaSP; các size cùng màu dùng chung ảnh, nên trang gom theo (tên, thương hiệu, màu)
    // và một lần tải làm ảnh chính cho mọi size của màu đó. MaSP trong form = MaSP nhỏ nhất của màu.
    [Authorize(Roles = QL), HttpGet]
    public async Task<IActionResult> AnhSanPham() => View(await db.BangAsync(
        """
        SELECT x.MaSP, x.TenSP, m.TenMau, x.SoSize, a.DuongDan
        FROM (SELECT MIN(MaSP) AS MaSP, TenSP, MaTH, MaMau, COUNT(*) AS SoSize FROM dbo.SanPham GROUP BY TenSP, MaTH, MaMau) x
        JOIN dbo.MauSac m ON m.MaMau = x.MaMau
        OUTER APPLY (SELECT TOP (1) h.DuongDan FROM dbo.HinhAnh h JOIN dbo.SanPham s ON s.MaSP = h.MaSP
                     WHERE s.TenSP = x.TenSP AND s.MaTH = x.MaTH AND s.MaMau = x.MaMau
                     ORDER BY h.LaAnhChinh DESC, h.ThuTu, h.MaSP) a
        ORDER BY x.TenSP, x.MaMau
        """));

    [Authorize(Roles = QL), HttpPost, RequestSizeLimit(6_000_000)]
    public async Task<IActionResult> AnhSanPham(int maSP, IFormFile? file)
    {
        string? Loi()
        {
            if (file is null || file.Length == 0) return "Chưa chọn file ảnh.";
            if (file.Length > 5_000_000) return "Ảnh tối đa 5 MB.";
            return null;
        }
        if (Loi() is { } l) { TempData["Err"] = l; return RedirectToAction(nameof(AnhSanPham)); }

        // đọc 12 byte đầu để nhận đúng định dạng thật của file, không tin phần đuôi tên file
        var dau = new byte[12];
        int doc;
        await using (var s = file!.OpenReadStream()) doc = await s.ReadAsync(dau);
        if (doc < 12) dau = new byte[12];
        var duoi = dau is [0xFF, 0xD8, 0xFF, ..] ? ".jpg"
                 : dau is [0x89, 0x50, 0x4E, 0x47, ..] ? ".png"
                 : dau is [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50] ? ".webp" : null;
        if (duoi is null) { TempData["Err"] = "Chỉ nhận ảnh JPG, PNG hoặc WEBP."; return RedirectToAction(nameof(AnhSanPham)); }

        // tên mới mỗi lần tải để trình duyệt không giữ ảnh cũ; tiền tố web- để phân biệt với ảnh mẫu (sp001-m01.jpg)
        var ten = $"web-sp{maSP:000}-{DateTime.Now:yyyyMMddHHmmss}{duoi}";
        var thuMuc = Path.Combine(env.WebRootPath, "images");
        Directory.CreateDirectory(thuMuc);
        var duongDan = "/images/" + ten;
        // các size cùng màu với @sp (cùng TenSP, thương hiệu, màu)
        const string CungMau = "SELECT s.MaSP FROM dbo.SanPham s JOIN dbo.SanPham g ON g.MaSP = @sp AND s.TenSP = g.TenSP AND s.MaTH = g.MaTH AND s.MaMau = g.MaMau";
        var cu = (await db.BangAsync($"SELECT DISTINCT DuongDan FROM dbo.HinhAnh WHERE LaAnhChinh = 1 AND MaSP IN ({CungMau})", P("@sp", maSP)))
                 .Select(r => (string)r["DuongDan"]!).ToList();
        await using (var f = System.IO.File.Create(Path.Combine(thuMuc, ten))) await file.CopyToAsync(f);
        try
        {
            var n = await db.LenhAsync(
                $"""
                SET XACT_ABORT ON;
                BEGIN TRAN;
                UPDATE dbo.HinhAnh SET DuongDan = @d WHERE LaAnhChinh = 1 AND MaSP IN ({CungMau});
                INSERT dbo.HinhAnh (MaSP, DuongDan, ThuTu, LaAnhChinh)
                SELECT c.MaSP, @d, ISNULL((SELECT MAX(h.ThuTu) FROM dbo.HinhAnh h WHERE h.MaSP = c.MaSP), 0) + 1, 1
                FROM ({CungMau}) c
                WHERE NOT EXISTS (SELECT 1 FROM dbo.HinhAnh h WHERE h.MaSP = c.MaSP AND h.LaAnhChinh = 1);
                COMMIT;
                SELECT COUNT(*) FROM ({CungMau}) c;
                """, P("@sp", maSP), P("@d", duongDan));
            if (n == 0) throw new InvalidOperationException();
        }
        catch (Exception ex) when (ex is SqlException or InvalidOperationException)
        {
            System.IO.File.Delete(Path.Combine(thuMuc, ten));
            TempData["Err"] = ex is SqlException sql ? ThongBao(sql) : "Không có sản phẩm này.";
            return RedirectToAction(nameof(AnhSanPham));
        }
        // xóa file ảnh cũ do web tải lên (không đụng ảnh mẫu); lỗi xóa không quan trọng
        foreach (var c in cu.Where(c => c.StartsWith("/images/web-")).Select(Path.GetFileName).OfType<string>().Where(c => c != ten))
            try { System.IO.File.Delete(Path.Combine(thuMuc, c)); } catch (IOException) { }
        TempData["Msg"] = "Đã lưu ảnh.";
        return RedirectToAction(nameof(AnhSanPham));
    }

    static readonly Dictionary<string, BangCfg> Cfg = new()
    {
        // Mỗi dòng một màu × một size. Tên, thương hiệu, màu, size, SKU chỉ nhập lúc thêm (đổi thì thành sản phẩm khác);
        // giá đổi bằng Đổi giá (TR3 ghi lịch sử); tồn chỉ đổi qua nhập / bán / kiểm kê.
        ["SanPham"] = new("SanPham", "MaSP", "Sản phẩm", "SELECT MaSP, SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, GiaBan, SoLuongTon, TonToiThieu, ChatLieu, DoiTuong, MoTa, TrangThai, NgayTao FROM dbo.SanPham ORDER BY MaSP", true,
            [new("SKU", "SKU", "text", true), new("TenSP", "Tên sản phẩm", "text", true), new("MaTH", "Mã thương hiệu", "number", true),
             new("MaMau", "Mã màu", "number", true), new("MaKichCo", "Mã kích cỡ", "number", true), new("GiaBan", "Giá bán (đổi sau bằng Đổi giá)", "number", true),
             new("MaDM", "Mã danh mục", "number"), new("ChatLieu", "Chất liệu"), new("DoiTuong", "Đối tượng (Nam/Nữ/Unisex/Trẻ em)"), new("MoTa", "Mô tả"),
             new("TonToiThieu", "Tồn tối thiểu", "number"), new("TrangThai", "Đang bán (1/0)", "number")]),
        ["KhuyenMai"] = new("KhuyenMai", "MaKM", "Khuyến mãi", "SELECT * FROM dbo.KhuyenMai ORDER BY MaKM DESC", true,
            [new("MaCode", "Mã code"), new("TenKM", "Tên khuyến mãi"), new("LoaiGiam", "Loại giảm (PHANTRAM/SOTIEN)"), new("GiaTriGiam", "Giá trị giảm", "number"),
             new("DonToiThieu", "Đơn tối thiểu", "number"), new("GiamToiDa", "Giảm tối đa", "number"), new("NgayBatDau", "Bắt đầu", "datetime-local"),
             new("NgayKetThuc", "Kết thúc", "datetime-local"), new("SoLuotToiDa", "Số lượt tối đa", "number"), new("TrangThai", "Đang chạy (1/0)", "number")]),
        ["Coupon"] = new("Coupon", "MaCoupon", "Coupon", "SELECT TOP 500 * FROM dbo.Coupon ORDER BY MaCoupon DESC", false,
            [new("MaCode", "Mã coupon"), new("MaKM", "Mã khuyến mãi", "number"), new("MaKH", "Mã khách hàng", "number"), new("NgayPhat", "Ngày phát", "datetime-local")]),
        ["HangThanhVien"] = new("HangThanhVien", "MaHang", "Hạng thành viên", "SELECT * FROM dbo.HangThanhVien ORDER BY ChiTieuToiThieu", true,
            [new("TenHang", "Tên hạng"), new("ChiTieuToiThieu", "Chi tiêu tối thiểu", "number"), new("TyLeGiam", "Tỷ lệ giảm (%)", "number")]),
    };

    async Task<IActionResult> Ds(string k) => Bang(Cfg[k].TieuDe, await db.BangAsync(Cfg[k].Sql), null, k, Cfg[k].Khoa);

    [Authorize(Roles = QL)] public Task<IActionResult> SanPham() => Ds("SanPham");
    [Authorize(Roles = QL)] public Task<IActionResult> KhuyenMai() => Ds("KhuyenMai");
    [Authorize(Roles = QL)] public Task<IActionResult> Coupon() => Ds("Coupon");
    [Authorize(Roles = QL)] public Task<IActionResult> HangThanhVien() => Ds("HangThanhVien");

    [Authorize(Roles = QL), HttpGet]
    public IActionResult Them(string bang) => Cfg.TryGetValue(bang, out var c)
        ? Form("Thêm " + c.TieuDe.ToLower(), "Them?bang=" + bang, null, c.Cot.Select(x => new Truong(x.Ten, x.Nhan, x.Loai)).ToArray())
        : NotFound();

    [Authorize(Roles = QL), HttpPost]
    public Task<IActionResult> Them(string bang, IFormCollection _) => !Cfg.ContainsKey(bang) ? Task.FromResult<IActionResult>(NotFound()) : Chay(async () =>
    {
        var c = Cfg[bang];
        var cot = c.Cot.Where(x => F(x.Ten) is not null).ToArray();  // ô trống: bỏ cột để CSDL dùng DEFAULT (vd. TonToiThieu = 5)
        if (cot.Length == 0) throw new FormatException();
        await db.LenhAsync($"INSERT dbo.{c.Bang} ({string.Join(", ", cot.Select(x => x.Ten))}) VALUES ({string.Join(", ", cot.Select((_, i) => "@p" + i))}); SELECT 1",
                           cot.Select((x, i) => P("@p" + i, GiaTri(x))).ToArray());
        return "Đã thêm.";
    }, bang);

    [Authorize(Roles = QL), HttpGet]
    public async Task<IActionResult> Sua(string bang, int id)
    {
        if (!Cfg.TryGetValue(bang, out var c) || !c.Sua) return NotFound();
        var cot = c.Cot.Where(x => !x.ChiThem).ToArray();
        var dong = await db.BangAsync($"SELECT {string.Join(", ", cot.Select(x => x.Ten))} FROM dbo.{c.Bang} WHERE {c.Khoa} = @id", P("@id", id));
        if (dong.Count == 0) return NotFound();
        return Form($"Sửa {c.TieuDe.ToLower()} số {id}", $"Sua?bang={bang}&id={id}", null,
            cot.Select(x => new Truong(x.Ten, x.Nhan, x.Loai, null, GiaTriHienThi(dong[0][x.Ten], x.Loai))).ToArray());
    }

    [Authorize(Roles = QL), HttpPost]
    public Task<IActionResult> Sua(string bang, int id, IFormCollection _) => !Cfg.ContainsKey(bang) ? Task.FromResult<IActionResult>(NotFound()) : Chay(async () =>
    {
        var c = Cfg[bang];
        var cot = c.Cot.Where(x => !x.ChiThem).ToArray();
        var n = await db.LenhAsync($"UPDATE dbo.{c.Bang} SET {string.Join(", ", cot.Select((x, i) => $"{x.Ten} = @p{i}"))} WHERE {c.Khoa} = @id; SELECT @@ROWCOUNT",
                                   cot.Select((x, i) => P("@p" + i, GiaTri(x))).Append(P("@id", id)).ToArray());
        return n == 0 ? throw new LoiNhap("Không tìm thấy dòng cần sửa.") : "Đã lưu.";
    }, bang);

    [Authorize(Roles = QL), HttpPost]
    public Task<IActionResult> Xoa(string bang, int id) => !Cfg.ContainsKey(bang) ? Task.FromResult<IActionResult>(NotFound()) : Chay(async () =>
    {
        var c = Cfg[bang];
        if (await db.LenhAsync($"DELETE dbo.{c.Bang} WHERE {c.Khoa} = @id; SELECT @@ROWCOUNT", P("@id", id)) == 0)
            throw new LoiNhap("Không tìm thấy dòng cần xóa.");
        return "Đã xóa.";
    }, bang);

    /// <summary>Giá trị ô nhập theo kiểu cột; ô trống thành NULL.</summary>
    object? GiaTri(Cot c) => F(c.Ten) is not { } s ? null : c.Loai switch
    {
        "number" => decimal.Parse(s, System.Globalization.CultureInfo.InvariantCulture),
        "datetime-local" => DateTime.Parse(s, System.Globalization.CultureInfo.InvariantCulture),
        _ => s,
    };

    static string? GiaTriHienThi(object? v, string loai) => v switch
    {
        null => null,
        bool b => b ? "1" : "0",
        DateTime d => d.ToString("yyyy-MM-ddTHH:mm"),
        IFormattable f => f.ToString(null, System.Globalization.CultureInfo.InvariantCulture),
        _ => v.ToString(),
    };

    [Authorize(Roles = QL), HttpGet]
    public IActionResult DoiGia() => Form("Đổi giá bán", "DoiGia", "Nhập Mã SP và một trong hai: Giá mới (chỉ sản phẩm đó) hoặc % (ví dụ 10 hoặc -20: mọi màu, size cùng tên và thương hiệu).",
        new("MaSP", "Mã sản phẩm", "number"), new("GiaMoi", "Giá mới", "number"), new("PhanTram", "Phần trăm", "number"));

    [Authorize(Roles = QL), HttpPost]
    public Task<IActionResult> DoiGia(IFormCollection _) => Chay(async () =>
    {
        await db.ChayAsync("dbo.sp_CapNhatGiaBan", P("@MaSP", FInt("MaSP")), P("@GiaMoi", FInt("GiaMoi")), P("@PhanTram", FInt("PhanTram")));
        return "Đã đổi giá.";
    }, nameof(SanPham));

    /// <summary>Báo cáo doanh thu theo khoảng ngày: sp_BaoCaoDoanhThu trả 3 bảng (theo ngày, top 5 sản phẩm, theo thu ngân).
    /// Mặc định từ đầu tháng đến hôm nay.</summary>
    [Authorize(Roles = QL), HttpGet]
    public async Task<IActionResult> BaoCao(DateTime? tu, DateTime? den)
    {
        var d = den?.Date ?? DateTime.Today;
        var t = tu?.Date ?? new DateTime(d.Year, d.Month, 1);
        try { return View(new BaoCaoVM(t, d, await db.NhieuBangAsync("dbo.sp_BaoCaoDoanhThu", P("@Tu", t), P("@Den", d)), null)); }
        catch (SqlException ex) { return View(new BaoCaoVM(t, d, [], ThongBao(ex))); }
    }

    // ---------- Thu ngân ----------
    const string TN = "Admin,ThuNgan";

    [Authorize(Roles = "Admin,QuanLy,ThuNgan")]
    public async Task<IActionResult> KhachHang() => Bang("Khách hàng", await db.BangAsync(
        "SELECT MaKH, HoTen, SoDienThoai, Email, DiemTichLuy, TongChiTieu, MaHang FROM dbo.KhachHang ORDER BY MaKH DESC"));

    [Authorize(Roles = TN), HttpGet]
    public IActionResult ThemKhach() => Form("Thêm khách hàng", "ThemKhach", null,
        new("HoTen", "Họ tên"), new("SoDienThoai", "Số điện thoại"), new("Email", "Email", "email"),
        new("NgaySinh", "Ngày sinh", "date"), new("GioiTinh", "Giới tính (Nam/Nữ)"), new("DiaChi", "Địa chỉ"));

    [Authorize(Roles = TN), HttpPost]
    public Task<IActionResult> ThemKhach(IFormCollection _) => Chay(async () =>
    {
        var ma = PRa("@MaKH");
        await db.ChayAsync("dbo.sp_ThemKhachHang", P("@HoTen", F("HoTen")), P("@SoDienThoai", F("SoDienThoai")), P("@Email", F("Email")),
                           P("@NgaySinh", F("NgaySinh") is { } d ? DateTime.Parse(d) : null), P("@GioiTinh", F("GioiTinh")), P("@DiaChi", F("DiaChi")),
                           P("@NgayDangKy", DateTime.Today), ma);
        return $"Đã thêm khách hàng, mã {ma.Value}.";
    }, nameof(KhachHang));

    [Authorize(Roles = TN), HttpGet]
    public async Task<IActionResult> BanHang() => View(await DsHang());

    [Authorize(Roles = TN), HttpPost]
    public Task<IActionResult> BanHang(IFormCollection _) => Chay(async () =>
    {
        var pt = F("PhuongThuc") ?? "TIENMAT";
        // Khách thành viên: mã khách nếu có, không thì tra theo số điện thoại; cả hai trống = khách lẻ
        var maKH = FInt("MaKH");
        if (maKH is null && F("SoDienThoai") is { } sdt)
        {
            var kh = await db.BangAsync("SELECT MaKH FROM dbo.KhachHang WHERE SoDienThoai = @s", P("@s", sdt));
            if (kh.Count == 0) throw new LoiNhap($"Không có khách hàng nào có số điện thoại {sdt}. Thêm khách trước, hoặc để trống để bán cho khách lẻ.");
            maKH = (int)kh[0]["MaKH"]!;
        }
        // Mã giao dịch thật (số chuẩn chi, mã ví) nếu thu ngân nhập; để trống thì tự sinh. Tiền mặt không có mã.
        var maGD = pt == "TIENMAT" ? null : F("MaGiaoDich") ?? $"POS-{pt}-{DateTime.Now:yyyyMMddHHmmssfff}";
        var maHD = PRa("@MaHD");
        await db.ChayAsync("dbo.sp_BanHang", P("@MaNV", MaDangNhap), P("@MaKH", maKH),
                           PBang("@DanhSach", "dbo.KieuDanhSachHang", Chon(false)),
                           P("@MaCode", F("MaCode")?.ToUpperInvariant()), P("@DiemSuDung", FInt("DiemSuDung") ?? 0), P("@KenhBan", "TAIQUAY"),
                           P("@PhuongThuc", pt), P("@MaGiaoDich", maGD), maHD);
        return $"Đã lập hóa đơn số {maHD.Value}.";
    }, nameof(BanHang));

    /// <summary>Bước 1: nhập mã hóa đơn. Bước 2 (có maHD): liệt kê món đã mua, số còn đổi trả được và các màu/size có thể đổi sang.</summary>
    [Authorize(Roles = TN), HttpGet]
    public async Task<IActionResult> DoiTra(int? maHD) => View(maHD is null ? new DoiTraVM(null, [], []) : new DoiTraVM(maHD,
        await db.BangAsync(
            """
            SELECT hd.NgayLap, hd.TrangThai, DATEDIFF(DAY, hd.NgayLap, SYSDATETIME()) AS SoNgay, ISNULL(kh.HoTen, N'Khách lẻ') AS TenKhach,
                   ct.MaSP, sp.TenSP, ms.TenMau, kc.TenKichCo, ct.DonGia, ct.SoLuong,
                   ct.SoLuong - ISNULL((SELECT SUM(d.SoLuong) FROM dbo.CT_DoiTra d JOIN dbo.PhieuDoiTra p ON p.MaPDT = d.MaPDT
                                        WHERE p.MaGH = ct.MaGH AND d.MaSP = ct.MaSP), 0) AS ConLai
            FROM dbo.HoaDon hd JOIN dbo.GioHang gh ON gh.MaGH = hd.MaGH LEFT JOIN dbo.KhachHang kh ON kh.MaKH = gh.MaKH
            JOIN dbo.CT_GioHang ct ON ct.MaGH = hd.MaGH JOIN dbo.SanPham sp ON sp.MaSP = ct.MaSP
            JOIN dbo.MauSac ms ON ms.MaMau = sp.MaMau JOIN dbo.KichCo kc ON kc.MaKichCo = sp.MaKichCo
            WHERE hd.MaHD = @hd ORDER BY ct.MaSP
            """, P("@hd", maHD)),
        await db.BangAsync(
            """
            SELECT ct.MaSP, doi.MaSP AS MaSPDoi, ms.TenMau, kc.TenKichCo, doi.SoLuongTon
            FROM dbo.HoaDon hd JOIN dbo.CT_GioHang ct ON ct.MaGH = hd.MaGH JOIN dbo.SanPham sp ON sp.MaSP = ct.MaSP
            JOIN dbo.SanPham doi ON doi.TenSP = sp.TenSP AND doi.MaTH = sp.MaTH AND doi.MaSP <> sp.MaSP AND doi.TrangThai = 1 AND doi.SoLuongTon > 0
            JOIN dbo.MauSac ms ON ms.MaMau = doi.MaMau JOIN dbo.KichCo kc ON kc.MaKichCo = doi.MaKichCo
            WHERE hd.MaHD = @hd ORDER BY ms.TenMau, kc.ThuTu
            """, P("@hd", maHD))));

    [Authorize(Roles = TN), HttpPost]
    public async Task<IActionResult> DoiTra(int maHD, IFormCollection f)
    {
        await Chay(async () =>
        {
            var doi = F("LoaiPhieu") == "DOI";
            var ds = new DataTable();
            foreach (var c in new[] { "MaSP", "SoLuong", "MaSPDoi" }) ds.Columns.Add(c, typeof(int));
            foreach (var k in f.Keys.Where(k => k.StartsWith("sl_")))
            {
                if (FInt(k) is not { } sl || sl == 0) continue;
                if (sl < 0) throw new LoiNhap("Số lượng không được âm.");
                var ma = k[3..];
                if (doi && F("doi_" + ma) is null) throw new LoiNhap("Hãy chọn màu, size đổi sang cho mọi món khách đổi.");
                ds.Rows.Add(int.Parse(ma), sl, doi ? FInt("doi_" + ma) : DBNull.Value);
            }
            if (ds.Rows.Count == 0) throw new LoiNhap("Hãy điền số lượng cho ít nhất một món.");
            var maPDT = PRa("@MaPDT");
            await db.ChayAsync("dbo.sp_DoiTraHang", P("@MaHD", maHD), P("@MaNV", MaDangNhap), P("@LoaiPhieu", F("LoaiPhieu")),
                               PBang("@DanhSach", "dbo.KieuDanhSachDoiTra", ds),
                               P("@LyDo", F("LyDo")), P("@NgayDoiTra", DateTime.Now), maPDT);
            return $"Đã lập phiếu {(doi ? "đổi" : "trả")} hàng số {maPDT.Value}.";
        }, nameof(DoiTra));
        return RedirectToAction(nameof(DoiTra), new { maHD });   // ở lại hóa đơn đang làm, kể cả khi lỗi
    }

    [Authorize(Roles = "Admin,QuanLy,ThuNgan")]
    public async Task<IActionResult> HoaDon() => Bang("Hóa đơn gần nhất", await db.BangAsync(
        "SELECT TOP 200 hd.MaHD, hd.NgayLap, hd.KenhBan, hd.MaGH, gh.MaKH, hd.TongTienHang, hd.ThanhTien, hd.PhuongThuc, hd.TrangThai FROM dbo.HoaDon hd JOIN dbo.GioHang gh ON gh.MaGH = hd.MaGH ORDER BY hd.MaHD DESC"));

    // ---------- Kho ----------
    const string Kho = "Admin,ThuKho";

    [Authorize(Roles = "Admin,QuanLy,ThuNgan,ThuKho")]
    public async Task<IActionResult> TonKho() => Bang("Tồn kho", await db.BangAsync(
        "SELECT MaSP, SKU, TenSP, TenMau, TenKichCo, GiaBan, SoLuongTon, TonToiThieu, TinhTrang FROM dbo.vw_TonKho ORDER BY TenSP, TenMau, ThuTuKichCo"));

    [Authorize(Roles = Kho)]
    public async Task<IActionResult> NhaCungCap() => Bang("Nhà cung cấp", await db.BangAsync(
        "SELECT MaNCC, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue FROM dbo.NhaCungCap ORDER BY TenNCC"), khoa: "MaNCC", linkSua: "/Admin/SuaNCC?id=", linkThem: "/Admin/ThemNCC");

    [Authorize(Roles = Kho), HttpGet]
    public async Task<IActionResult> SuaNCC(int id)
    {
        var r = await db.BangAsync("SELECT TenNCC, SoDienThoai, Email, DiaChi, MaSoThue FROM dbo.NhaCungCap WHERE MaNCC = @id", P("@id", id));
        if (r.Count == 0) return NotFound();
        string? G(string c) => r[0][c]?.ToString();
        return Form($"Sửa nhà cung cấp {G("TenNCC")}", $"SuaNCC?id={id}", null,
            new("TenNCC", "Tên nhà cung cấp", Gt: G("TenNCC")), new("SoDienThoai", "Số điện thoại", Gt: G("SoDienThoai")),
            new("Email", "Email", "email", Gt: G("Email")), new("DiaChi", "Địa chỉ", Gt: G("DiaChi")), new("MaSoThue", "Mã số thuế", Gt: G("MaSoThue")));
    }

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> SuaNCC(int id, IFormCollection _) => Chay(async () =>
    {
        var n = await db.LenhAsync(
            "UPDATE dbo.NhaCungCap SET TenNCC = @a, SoDienThoai = @b, Email = @c, DiaChi = @d, MaSoThue = @e WHERE MaNCC = @id; SELECT @@ROWCOUNT",
            P("@a", F("TenNCC")), P("@b", F("SoDienThoai")), P("@c", F("Email")), P("@d", F("DiaChi")), P("@e", F("MaSoThue")), P("@id", id));
        return n == 1 ? "Đã cập nhật nhà cung cấp." : throw new LoiNhap("Không tìm thấy nhà cung cấp.");
    }, nameof(NhaCungCap));

    [Authorize(Roles = Kho), HttpGet]
    public IActionResult ThemNCC() => Form("Thêm nhà cung cấp", "ThemNCC", null,
        new("TenNCC", "Tên nhà cung cấp"), new("SoDienThoai", "Số điện thoại"), new("Email", "Email", "email"), new("DiaChi", "Địa chỉ"), new("MaSoThue", "Mã số thuế"));

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> ThemNCC(IFormCollection _) => Chay(async () =>
    {
        await db.LenhAsync("INSERT dbo.NhaCungCap (TenNCC, SoDienThoai, Email, DiaChi, MaSoThue) VALUES (@a, @b, @c, @d, @e); SELECT SCOPE_IDENTITY()",
                           P("@a", F("TenNCC")), P("@b", F("SoDienThoai")), P("@c", F("Email")), P("@d", F("DiaChi")), P("@e", F("MaSoThue")));
        return "Đã thêm nhà cung cấp.";
    }, nameof(NhaCungCap));

    [Authorize(Roles = Kho), HttpGet]
    public async Task<IActionResult> NhapHang()
    {
        ViewBag.NCC = await db.BangAsync("SELECT MaNCC, TenNCC FROM dbo.NhaCungCap ORDER BY TenNCC");
        return View(await DsHang());
    }

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> NhapHang(IFormCollection _) => Chay(async () =>
    {
        var ma = PRa("@MaPN");
        await db.ChayAsync("dbo.sp_NhapHang", P("@MaNCC", FInt("MaNCC")), P("@MaNV", MaDangNhap),
                           PBang("@DanhSach", "dbo.KieuDanhSachNhap", Chon(true)),
                           P("@GhiChu", F("GhiChu")), P("@NgayNhap", DateTime.Now), ma);
        return $"Đã lập phiếu nhập số {ma.Value}.";
    }, nameof(NhaCungCap));

    [Authorize(Roles = Kho)]
    public async Task<IActionResult> KiemKe() => View(await db.BangAsync(
        """
        SELECT p.MaPKK, p.NgayKiemKe, p.TrangThai, p.NgayChot, p.GhiChu, nv.HoTen AS TenNV,
               (SELECT COUNT(*) FROM dbo.CT_KiemKe c WHERE c.MaPKK = p.MaPKK) AS SoDong,
               (SELECT ISNULL(SUM(c.ChenhLech), 0) FROM dbo.CT_KiemKe c WHERE c.MaPKK = p.MaPKK) AS TongChenhLech
        FROM dbo.PhieuKiemKe p JOIN dbo.NhanVien nv ON nv.MaNV = p.MaNV ORDER BY p.MaPKK DESC
        """));

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> MoKiemKe(IFormCollection _) => Chay(async () =>
    {
        var ma = await db.LenhAsync("INSERT dbo.PhieuKiemKe (MaNV, GhiChu) VALUES (@nv, @gc); SELECT CAST(SCOPE_IDENTITY() AS INT)", P("@nv", MaDangNhap), P("@gc", F("GhiChu")));
        return $"Đã mở phiếu kiểm kê số {ma}.";
    }, nameof(KiemKe));

    [Authorize(Roles = Kho)]
    public async Task<IActionResult> KiemKeChiTiet(int id)
    {
        var p = await db.BangAsync("SELECT TrangThai FROM dbo.PhieuKiemKe WHERE MaPKK = @id", P("@id", id));
        if (p.Count == 0) return NotFound();
        ViewBag.Ma = id; ViewBag.DangKiem = (string)p[0]["TrangThai"]! == "DANGKIEM";
        ViewBag.DsHang = await DsHang();
        return View(await db.BangAsync(
            "SELECT c.MaSP, sp.SKU, c.SoLuongHeThong, c.SoLuongThucTe, c.ChenhLech, c.LyDo FROM dbo.CT_KiemKe c JOIN dbo.SanPham sp ON sp.MaSP = c.MaSP WHERE c.MaPKK = @id ORDER BY c.MaSP", P("@id", id)));
    }

    [Authorize(Roles = Kho), HttpPost]
    public async Task<IActionResult> GhiKiemKe(int id, IFormCollection _)
    {
        try
        {
            // số hệ thống lấy đúng tồn lúc ghi; ghi lại dòng đã có thì cập nhật (có chênh lệch thì trigger bắt buộc lý do)
            var n = await db.LenhAsync(
                """
                IF EXISTS (SELECT 1 FROM dbo.CT_KiemKe WHERE MaPKK = @id AND MaSP = @sp)
                    UPDATE dbo.CT_KiemKe SET SoLuongHeThong = (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @sp), SoLuongThucTe = @tt, LyDo = @ld WHERE MaPKK = @id AND MaSP = @sp;
                ELSE
                    INSERT dbo.CT_KiemKe (MaPKK, MaSP, SoLuongHeThong, SoLuongThucTe, LyDo) SELECT @id, MaSP, SoLuongTon, @tt, @ld FROM dbo.SanPham WHERE MaSP = @sp;
                SELECT @@ROWCOUNT;
                """, P("@id", id), P("@sp", FInt("MaSP")), P("@tt", FInt("SoLuongThucTe")), P("@ld", F("LyDo")));
            TempData[n == 0 ? "Err" : "Msg"] = n == 0 ? "Không có sản phẩm này." : "Đã ghi số đếm.";
        }
        catch (SqlException ex) { TempData["Err"] = ThongBao(ex); }
        catch (FormatException) { TempData["Err"] = "Dữ liệu nhập không hợp lệ."; }
        return RedirectToAction(nameof(KiemKeChiTiet), new { id });
    }

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> ChotKiemKe(int id) => Chay(async () =>
        await db.LenhAsync("UPDATE dbo.PhieuKiemKe SET TrangThai = 'DACHOT', NgayChot = SYSDATETIME() WHERE MaPKK = @id AND TrangThai = 'DANGKIEM'; SELECT @@ROWCOUNT", P("@id", id)) == 0
            ? throw new LoiNhap("Không có phiếu đang kiểm này (đã chốt / đã hủy thì không đổi được).") : "Đã chốt phiếu: chênh lệch đã cộng vào tồn kho.", nameof(KiemKe));

    [Authorize(Roles = Kho), HttpPost]
    public Task<IActionResult> HuyKiemKe(int id) => Chay(async () =>
        await db.LenhAsync("UPDATE dbo.PhieuKiemKe SET TrangThai = 'DAHUY' WHERE MaPKK = @id AND TrangThai = 'DANGKIEM'; SELECT @@ROWCOUNT", P("@id", id)) == 0
            ? throw new LoiNhap("Không có phiếu đang kiểm này.") : "Đã hủy phiếu, tồn kho không đổi.", nameof(KiemKe));
}
