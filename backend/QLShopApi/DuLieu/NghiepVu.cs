using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb;

/// <summary>Các thao tác dùng chung cho trang Razor và API (/api), để hai bên luôn cùng một quy tắc.</summary>
public static class NghiepVu
{
    // ---------- Sản phẩm, khuyến mãi ----------

    public static Task<List<SanPhamWeb>> LaySanPhamAsync(this Db db) => db.SelectAsync(
        """
        SELECT MaSP, SKU, MaSPDaiDien, TenSP, TenDM, TenTH, TenMau, TenKichCo, GiaBan, GiaHienTai, TenSale,
               SoLuongTon, TinhTrang, DuongDanAnh
        FROM dbo.vw_Web_SanPham
        WHERE DangKinhDoanh = 1
        ORDER BY TenDM, TenSP, TenMau, ThuTuKichCo
        """, SanPhamWeb.Doc);

    /// <summary>MaSP đại diện của mẫu -> số lượng đã bán (vw_Web_BanChay, file 18).</summary>
    public static async Task<Dictionary<int, int>> LayBanChayAsync(this Db db)
        => (await db.SelectAsync("SELECT MaSP, SoLuongBan FROM dbo.vw_Web_BanChay",
                                 r => (MaSP: r.GetInt32(0), SoLuong: r.GetInt32(1))))
           .ToDictionary(x => x.MaSP, x => x.SoLuong);

    public static Task<List<KhuyenMai>> LayKhuyenMaiAsync(this Db db) => db.SelectAsync(
        """
        SELECT MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayKetThuc
        FROM dbo.KhuyenMai
        WHERE TrangThai = 1 AND SYSDATETIME() BETWEEN NgayBatDau AND NgayKetThuc
          AND SoLuotDaDung < SoLuotToiDa
        ORDER BY NgayKetThuc
        """, KhuyenMai.Doc);

    /// <summary>MaSP của 4 sản phẩm bán chạy nhất (nhãn Best Seller).</summary>
    public static HashSet<int> Top4(Dictionary<int, int> banChay)
        => banChay.OrderByDescending(x => x.Value).Take(4).Select(x => x.Key).ToHashSet();

    /// <summary>Nhóm các màu/size theo mẫu (MaSPDaiDien), lọc và sắp theo tab: null = mới, "banchay", "sale".</summary>
    public static List<IGrouping<int, SanPhamWeb>> NhomTheoTab(IEnumerable<SanPhamWeb> ds, string? tab, Dictionary<int, int> banChay)
    {
        var nhom = ds.GroupBy(b => b.MaSPDaiDien);
        return (tab switch
        {
            "banchay" => nhom.OrderByDescending(g => banChay.GetValueOrDefault(g.Key)),
            "sale"    => nhom.Where(g => g.Any(b => b.DangSale)).OrderBy(g => g.Key),
            _         => nhom.OrderByDescending(g => g.Key)  // MaSP tăng theo ngày thêm: mã đại diện lớn = mẫu mới
        }).ToList();
    }

    // ---------- Tài khoản ----------

    // Băm giả để SĐT không tồn tại vẫn tốn thời gian như SĐT có thật (không dò được SĐT nào đã đăng ký)
    public static readonly string BamGia = MatKhau.Bam(Guid.NewGuid().ToString());

    /// <summary>Đăng ký (sp_Web_DangKy, file 17). Trả null nếu thành công, ngược lại trả lý do lỗi.</summary>
    public static async Task<string?> DangKyAsync(this Db db, string hoTen, string soDienThoai, string? email,
                                                  string matKhau, string nhapLaiMatKhau)
    {
        var loi = MatKhau.LoiDoManh(matKhau, soDienThoai)
                  ?? (matKhau != nhapLaiMatKhau ? "Mật khẩu nhập lại không khớp." : null);
        if (loi is not null) return loi;
        try
        {
            await db.ChayAsync("dbo.sp_Web_DangKy",
                P("@HoTen", hoTen), P("@SoDienThoai", soDienThoai), P("@Email", email),
                P("@MatKhauHash", MatKhau.Bam(matKhau)), PRa("@MaKH"));
            return null;
        }
        catch (SqlException ex)
        {
            return ThongBao(ex);
        }
    }

    /// <summary>Kiểm tra SĐT + mật khẩu; đúng thì ghi khách vào phiên. Trả họ tên, sai trả null.</summary>
    public static async Task<string?> DangNhapAsync(this Db db, HttpContext http, string soDienThoai, string matKhau)
    {
        var kq = await db.ProcAsync("dbo.sp_Web_LayMatKhau",
            r => (MaKH: r.GetInt32(0), HoTen: r.GetString(1), Bam: r.GetString(2)),
            P("@SoDienThoai", soDienThoai));
        var dung = MatKhau.Dung(matKhau, kq.Count == 1 ? kq[0].Bam : BamGia);
        if (kq.Count != 1 || !dung) return null;

        var (maKH, hoTen, _) = kq[0];
        http.Session.Clear();  // bỏ dữ liệu phiên cũ (kể cả phiên nhân viên)
        http.Session.DangNhap(maKH, soDienThoai, hoTen);
        var gio = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", maKH));
        http.Session.DatSoMonGio(gio.Sum(d => d.SoLuong));
        return hoTen;
    }

    /// <summary>Kiểm tra tên đăng nhập nhân viên (đang làm, TrangThai = 1) + mật khẩu (file 19); đúng thì ghi nhân viên
    /// vào phiên. Trả họ tên, sai trả null. <paramref name="db"/> là kết nối nội bộ (đọc NhanVien).</summary>
    public static async Task<string?> DangNhapNhanVienAsync(this Db db, HttpContext http, string tenDangNhap, string matKhau)
    {
        var kq = await db.BangAsync(
            """
            SELECT nv.MaNV, nv.HoTen, nv.MaVaiTro, vt.TenVaiTro, tk.MatKhauHash
            FROM dbo.NhanVien nv
            JOIN dbo.VaiTro vt ON vt.MaVaiTro = nv.MaVaiTro
            JOIN dbo.TaiKhoanNhanVien tk ON tk.MaNV = nv.MaNV
            WHERE nv.TenDangNhap = @u AND nv.TrangThai = 1
            """, P("@u", tenDangNhap));
        var dung = MatKhau.Dung(matKhau, kq.Count == 1 ? (string)kq[0]["MatKhauHash"]! : BamGia);
        if (kq.Count != 1 || !dung) return null;

        var nv = kq[0];
        http.Session.Clear();  // bỏ dữ liệu phiên cũ (kể cả phiên khách hàng)
        http.Session.DangNhapNhanVien((int)nv["MaNV"]!, (int)nv["MaVaiTro"]!, (string)nv["HoTen"]!, (string)nv["TenVaiTro"]!, tenDangNhap);
        return (string)nv["HoTen"]!;
    }

    // ---------- Giỏ hàng ----------

    public static readonly (string Ma, string Ten)[] DsPhuongThuc =
    [
        ("TIENMAT", "Tiền mặt khi nhận hàng"),
        ("CHUYENKHOAN", "Chuyển khoản"),
        ("THE", "Thẻ ngân hàng"),
        ("VIDIENTU", "Ví điện tử"),
    ];

    /// <summary>Gợi ý "thường được mua cùng" cho khách (file 22): MaSP + lý do từ CSDL,
    /// giá và ảnh lấy từ vw_Web_SanPham (chỉ sản phẩm đang bán).</summary>
    public static async Task<List<GoiY>> LayGoiYAsync(this Db db, int maKH, int top = 4)
    {
        var goiY = await db.ProcAsync("dbo.sp_Web_GoiYMuaCung", r => (MaSP: r.GetInt32(0), LyDo: r.GetString(3)),
                                      P("@MaKH", maKH), P("@Top", top));
        var sp = (await db.LaySanPhamAsync()).ToLookup(b => b.MaSPDaiDien);
        return goiY.Where(g => sp[g.MaSP].Any()).Select(g =>
        {
            var ds = sp[g.MaSP];
            var dau = ds.First();
            return new GoiY(g.MaSP, dau.TenSP, dau.TenDM, ds.Min(b => b.GiaHienTai),
                            (ds.FirstOrDefault(b => b.SoLuongTon > 0) ?? dau).DuongDanAnh, g.LyDo);
        }).ToList();
    }

    /// <summary>Thêm vào giỏ: sp_ThemVaoGioHang nhận số lượng MỚI, nên cộng với số đang có. Trả số lượng mới của món.</summary>
    public static async Task<int> ThemVaoGioAsync(this Db db, ISession s, int maKH, int maSP, int soLuong)
    {
        var gio = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", maKH));
        var dangCo = gio.FirstOrDefault(d => d.MaSP == maSP)?.SoLuong ?? 0;
        await db.ChayAsync("dbo.sp_ThemVaoGioHang", P("@MaKH", maKH), P("@MaSP", maSP), P("@SoLuong", dangCo + soLuong));
        s.DatSoMonGio(gio.Sum(d => d.SoLuong) + soLuong);
        return dangCo + soLuong;
    }

    /// <summary>Thanh toán giỏ (sp_ThanhToanGioHang). Lỗi thì CSDL đã ROLLBACK, giỏ còn nguyên (QT-GH4).</summary>
    public static async Task<int> ThanhToanAsync(this Db db, ISession s, int maKH, string phuongThuc, string? maCode, int diemSuDung)
    {
        // Giả lập cổng thanh toán: thẻ, chuyển khoản, ví điện tử phải có mã giao dịch duy nhất (lỗi 50018 nếu thiếu).
        string? maGiaoDich = phuongThuc == "TIENMAT" ? null : $"WEB-{phuongThuc}-{DateTime.Now:yyyyMMddHHmmssfff}-{maKH}";
        var maHD = PRa("@MaHD");
        await db.ChayAsync("dbo.sp_ThanhToanGioHang",
            P("@MaKH", maKH), P("@PhuongThuc", phuongThuc), P("@MaGiaoDich", maGiaoDich),
            P("@MaCode", string.IsNullOrWhiteSpace(maCode) ? null : maCode.Trim().ToUpperInvariant()),
            P("@DiemSuDung", diemSuDung), maHD);
        s.DatSoMonGio(0);
        return (int)maHD.Value;
    }
}
