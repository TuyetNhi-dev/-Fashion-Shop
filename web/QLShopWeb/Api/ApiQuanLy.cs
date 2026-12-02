/* =====================================================================
   REST API cho nhân viên (trang quản trị /quanly), đường dẫn gốc /api/admin.
   Đăng nhập bằng NhanVien.TenDangNhap + mật khẩu (bảng TaiKhoanNhanVien, file 19).
   Quyền theo vai trò, bám ma trận file 09:
     Admin, Quản lý   mọi quyền
     Thu ngân         bán hàng, đổi trả, khách hàng, xem tồn kho, xem hóa đơn
     Thủ kho          nhập hàng, nhà cung cấp, tồn kho, kiểm kê
     Kế toán          công nợ NCC, thu chi, báo cáo, xem hóa đơn
     CSKH             khách hàng, giao hàng, xem hóa đơn
     Marketing        khuyến mãi, báo cáo
   Hủy hóa đơn, đổi giá bán, thêm danh mục: chỉ Admin, Quản lý (file 09 DENY sp_HuyHoaDon cho thu ngân).
   Mọi quy tắc nghiệp vụ vẫn nằm trong CSDL (procedure, trigger, CHECK); lỗi 50xxx trả 400 nguyên văn.

   shortcut: website dùng MỘT kết nối CSDL (ConnectionStrings:QLShopNoiBo, mặc định = QLShop)
   và tự kiểm quyền theo vai trò; muốn CSDL tự chặn theo từng người thì mỗi vai trò
   kết nối bằng login riêng của file 09.
   ===================================================================== */
using System.Data;
using static QLShopWeb.Db;

namespace QLShopWeb;

public record NvDangNhapReq(string TenDangNhap, string MatKhau);
public record DoiMatKhauReq(string MatKhauCu, string MatKhauMoi, string NhapLaiMatKhauMoi);
public record DongHangReq(int MaBT, int SoLuong);
public record BanHangReq(int? MaKH, List<DongHangReq> DanhSach, string? MaCode, int DiemSuDung, string PhuongThuc, string? MaGiaoDich);
public record DongDoiTraReq(int MaBT, int SoLuong, int? MaBTDoi);
public record DoiTraReq(int MaHD, string LoaiPhieu, string? LyDo, List<DongDoiTraReq> DanhSach);
public record DongNhapReq(int MaBT, int SoLuong, decimal DonGiaNhap);
public record NhapHangReq(int MaNCC, string? GhiChu, List<DongNhapReq> DanhSach);
public record GiaBanReq(int? MaBT, decimal? GiaMoi, int? MaSP, decimal? PhanTram);
public record KhachHangReq(string HoTen, string SoDienThoai, string? Email, DateTime? NgaySinh, string? GioiTinh, string? DiaChi);
public record KiemKeReq(string? GhiChu);
public record DongKiemKeReq(int MaBT, int SoLuongThucTe, string? LyDo);
public record GiaoHangReq(int MaHD, string TenNguoiNhan, string SoDienThoaiNhan, string DiaChiNhan, decimal PhiShip, string? GhiChu);
public record TrangThaiGiaoReq(string TrangThai, int? MaDVVC, string? MaVanDon, string? GhiChu);
public record TraNccReq(int MaPN, decimal SoTien, string PhuongThuc, string? MaGiaoDich, string? GhiChu);
public record PhieuThuChiReq(int MaQuy, int MaDMTC, decimal SoTien, string NoiDung);
public record KhuyenMaiReq(string MaCode, string TenKM, string LoaiGiam, decimal GiaTriGiam, decimal DonToiThieu,
                           decimal? GiamToiDa, DateTime NgayBatDau, DateTime NgayKetThuc, int SoLuotToiDa);
public record BatTatReq(bool TrangThai);
public record DanhMucReq(string TenDM, int? MaDMCha);
public record DongDanhMucReq(string? TenDM, string? TenDMCha);
public record NhapDanhMucReq(List<DongDanhMucReq> Dong);
public record HuanLuyenReq(int SoNgay, int SoHDToiThieu);

public static class ApiQuanLy
{
    // Quyền theo MaVaiTro (dữ liệu mẫu file 05: 1 Admin, 2 Quản lý, 3 Thu ngân, 4 Thủ kho, 5 Kế toán, 6 CSKH, 7 Marketing)
    public static readonly string[] TatCaQuyen =
        ["BAOCAO", "BANHANG", "HOADON", "HUYHOADON", "DOITRA", "KHACHHANG", "TONKHO", "NHAPHANG", "GIABAN",
         "KIEMKE", "GIAOHANG", "CONGNO", "THUCHI", "KHUYENMAI", "DANHMUC"];

    public static string[] QuyenCua(int maVaiTro) => maVaiTro switch
    {
        1 or 2 => TatCaQuyen,
        3 => ["BANHANG", "HOADON", "DOITRA", "KHACHHANG", "TONKHO"],
        4 => ["TONKHO", "NHAPHANG", "KIEMKE"],
        5 => ["CONGNO", "THUCHI", "BAOCAO", "HOADON"],
        6 => ["KHACHHANG", "GIAOHANG", "HOADON"],
        7 => ["KHUYENMAI", "BAOCAO"],
        _ => []
    };

    private static IResult Loi(int ma, string thongBao) => Api.Loi(ma, thongBao);
    private static int MaNV(HttpContext http) => http.Session.MaNV()!.Value;

    private static IResult NhanVienDangNhap(HttpContext http) => Results.Ok(new
    {
        maNV = http.Session.MaNV(), hoTen = http.Session.HoTenNV(), vaiTro = http.Session.TenVaiTro(),
        quyen = QuyenCua(http.Session.MaVaiTro())
    });
    private static string? Rong(string? s) => string.IsNullOrWhiteSpace(s) ? null : s.Trim();

    /// <summary>Chỉ nhân viên đăng nhập và có một trong các quyền <paramref name="quyen"/> mới gọi được.</summary>
    private static RouteHandlerBuilder Quyen(this RouteHandlerBuilder b, params string[] quyen) => b.AddEndpointFilter(async (ctx, next) =>
    {
        var s = ctx.HttpContext.Session;
        if (s.MaNV() is null) return Loi(401, "Chưa đăng nhập tài khoản nhân viên.");
        if (!quyen.Any(QuyenCua(s.MaVaiTro()).Contains)) return Loi(403, "Vai trò của bạn không có quyền này.");
        return await next(ctx);
    });

    private static DataTable Bang(params (string Ten, Type Kieu)[] cot)
    {
        var t = new DataTable();
        foreach (var (ten, kieu) in cot) t.Columns.Add(ten, kieu);
        return t;
    }

    public static void MapApiQuanLy(this WebApplication app)
    {
        var db = app.Services.GetRequiredKeyedService<Db>("noibo");
        var api = app.MapGroup("/api/admin").WithTags("Quản trị").BatLoiCsdl();

        // ===================== Tài khoản nhân viên =====================

        api.MapPost("/dangnhap", async (HttpContext http, NvDangNhapReq r) =>
            await db.DangNhapNhanVienAsync(http, (r.TenDangNhap ?? "").Trim(), r.MatKhau ?? "") is null
                ? Loi(401, "Tên đăng nhập hoặc mật khẩu không đúng.")
                : NhanVienDangNhap(http))
           .WithSummary("Nhân viên đăng nhập (mật khẩu mẫu: NhanVien@2026)");

        api.MapPost("/dangxuat", (HttpContext http) => { http.Session.Clear(); return Results.NoContent(); })
           .WithSummary("Nhân viên đăng xuất");

        api.MapGet("/toi", (HttpContext http) =>
            http.Session.MaNV() is null ? Loi(401, "Chưa đăng nhập tài khoản nhân viên.") : NhanVienDangNhap(http))
           .WithSummary("Nhân viên đang đăng nhập và danh sách quyền");

        api.MapPost("/doimatkhau", async (HttpContext http, DoiMatKhauReq r) =>
        {
            if (http.Session.MaNV() is not int maNV) return Loi(401, "Chưa đăng nhập tài khoản nhân viên.");
            var cu = await db.BangAsync("SELECT MatKhauHash FROM dbo.TaiKhoanNhanVien WHERE MaNV = @nv", P("@nv", maNV));
            if (cu.Count != 1 || !MatKhau.Dung(r.MatKhauCu ?? "", (string)cu[0]["MatKhauHash"]!))
                return Loi(400, "Mật khẩu hiện tại không đúng.");
            var loi = MatKhau.LoiDoManh(r.MatKhauMoi ?? "", http.Session.TenDangNhap() ?? "")
                      ?? (r.MatKhauMoi != r.NhapLaiMatKhauMoi ? "Mật khẩu nhập lại không khớp." : null)
                      ?? (r.MatKhauMoi == r.MatKhauCu ? "Mật khẩu mới phải khác mật khẩu cũ." : null);
            if (loi is not null) return Loi(400, loi);
            await db.LenhAsync("UPDATE dbo.TaiKhoanNhanVien SET MatKhauHash = @h, NgayDoiMK = SYSDATETIME() WHERE MaNV = @nv; SELECT @@ROWCOUNT;",
                               P("@h", MatKhau.Bam(r.MatKhauMoi!)), P("@nv", maNV));
            return Results.Ok(new { thongBao = "Đã đổi mật khẩu." });
        }).WithSummary("Đổi mật khẩu nhân viên");

        // ===================== Báo cáo =====================

        api.MapGet("/tongquan", async () => Results.Ok((await db.BangAsync(
            """
            DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
            SELECT
              (SELECT ISNULL(SUM(DoanhThuThuan), 0) FROM dbo.fn_DoanhThuTheoNgay(@HomNay, @HomNay)) AS DoanhThuHomNay,
              (SELECT ISNULL(SUM(DoanhThuThuan), 0) FROM dbo.fn_DoanhThuTheoNgay(DATEFROMPARTS(YEAR(@HomNay), MONTH(@HomNay), 1), @HomNay)) AS DoanhThuThangNay,
              (SELECT COUNT(*) FROM dbo.HoaDon WHERE NgayLap >= @HomNay AND TrangThai = 'HOANTHANH') AS SoDonHomNay,
              (SELECT COUNT(*) FROM dbo.vw_TonKho WHERE DangKinhDoanh = 1 AND SoLuongTon <= TonToiThieu) AS SoMauSapHet,
              (SELECT COUNT(*) FROM dbo.GiaoHang WHERE TrangThai = 'CHOXACNHAN') AS DonChoXacNhan,
              (SELECT ISNULL(SUM(ConNo), 0) FROM dbo.fn_CongNoPhieuNhap(SYSDATETIME())) AS TongCongNoNCC
            """))[0])).Quyen("BAOCAO").WithSummary("Số liệu tổng quan hôm nay / tháng này");

        api.MapGet("/baocao/doanhthu", async (DateTime tu, DateTime den) =>
            den < tu ? Loi(400, "Ngày kết thúc phải sau ngày bắt đầu.")
                     : Results.Ok(await db.BangAsync("SELECT * FROM dbo.fn_DoanhThuTheoNgay(@tu, @den) ORDER BY Ngay",
                                                     P("@tu", tu.Date), P("@den", den.Date))))
           .Quyen("BAOCAO").WithSummary("Doanh thu theo ngày (?tu=2026-11-01&den=2026-11-30)");

        api.MapGet("/baocao/thang", async () =>
            Results.Ok(await db.BangAsync("SELECT * FROM dbo.vw_DoanhThuThang ORDER BY Nam, Thang")))
           .Quyen("BAOCAO").WithSummary("Doanh thu theo tháng");

        api.MapGet("/baocao/topsanpham", async (DateTime tu, DateTime den, int? top) =>
            Results.Ok(await db.BangAsync("SELECT * FROM dbo.fn_TopSanPhamBanChay(@top, @tu, @den) ORDER BY SoLuongBan DESC",
                                          P("@top", Math.Clamp(top ?? 10, 1, 100)), P("@tu", tu.Date), P("@den", den.Date))))
           .Quyen("BAOCAO").WithSummary("Top sản phẩm bán chạy trong khoảng ngày");

        // ===================== AI: dự báo bán hàng, luật mua cùng (file 22) =====================

        api.MapGet("/ai/dubao", async (DateTime? thang, int? soThang, decimal? heSo) =>
            Results.Ok(await db.BangAsync("dbo.sp_AI_DuBaoNhapHang",
                P("@ThangDuBao", thang?.Date), P("@SoThang", soThang ?? 6), P("@HeSoAnToan", heSo ?? 1.2m))))
           .Quyen("BAOCAO", "NHAPHANG")
           .WithSummary("Dự báo số lượng bán tháng ?thang=2026-12-01 (hồi quy tuyến tính, ?soThang=6) và đề xuất nhập (?heSo=1.2)");

        api.MapGet("/ai/luat", async (int? top) => Results.Ok(new
        {
            lan = (await db.BangAsync("SELECT TOP (1) * FROM dbo.AI_LanHuanLuyen ORDER BY MaLan DESC")).FirstOrDefault(),
            luat = await db.BangAsync(
                """
                SELECT TOP (@top) l.MaSPA, a.TenSP AS TenSPA, l.MaSPB, b.TenSP AS TenSPB, l.SoHDCung, l.DoTinCay, l.DoNang
                FROM dbo.AI_LuatMuaCung AS l
                JOIN dbo.SanPham AS a ON a.MaSP = l.MaSPA
                JOIN dbo.SanPham AS b ON b.MaSP = l.MaSPB
                WHERE l.MaLan = (SELECT MAX(MaLan) FROM dbo.AI_LanHuanLuyen)
                ORDER BY l.DoNang DESC, l.DoTinCay DESC
                """, P("@top", Math.Clamp(top ?? 20, 1, 200)))
        })).Quyen("BAOCAO").WithSummary("Lần huấn luyện mới nhất và các luật mua cùng mạnh nhất (lift)");

        api.MapPost("/ai/huanluyen", async (HuanLuyenReq r) =>
        {
            var maLan = PRa("@MaLan");
            await db.ChayAsync("dbo.sp_AI_HuanLuyenGoiY", P("@SoNgay", r.SoNgay), P("@SoHDToiThieu", r.SoHDToiThieu), maLan);
            return Results.Ok(new { maLan = (int)maLan.Value, thongBao = $"Đã huấn luyện lần {maLan.Value}." });
        }).Quyen("BAOCAO").WithSummary("Huấn luyện lại luật mua cùng từ hóa đơn gần nhất");

        // ===================== Tồn kho, giá bán =====================

        api.MapGet("/tonkho", async (string? q, bool? sapHet) => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (300) tk.*, w.GiaHienTai
            FROM dbo.vw_TonKho tk
            LEFT JOIN dbo.vw_Web_SanPham w ON w.MaBT = tk.MaBT
            WHERE (@q IS NULL OR tk.TenSP LIKE N'%' + @q + N'%' OR tk.SKU LIKE @q + '%')
              AND (@sapHet = 0 OR (tk.DangKinhDoanh = 1 AND tk.SoLuongTon <= tk.TonToiThieu))
            ORDER BY tk.TenSP, tk.TenMau, tk.ThuTuKichCo
            """, P("@q", Rong(q)), P("@sapHet", sapHet == true))))
           .Quyen("TONKHO").WithSummary("Tồn kho theo biến thể (?q=tên/SKU, ?sapHet=true), kèm giá hiện tại (có sale)");

        api.MapPut("/giaban", async (GiaBanReq r) =>
        {
            await db.ChayAsync("dbo.sp_CapNhatGiaBan", P("@MaBT", r.MaBT), P("@GiaMoi", r.GiaMoi), P("@MaSP", r.MaSP), P("@PhanTram", r.PhanTram));
            return Results.Ok(new { thongBao = "Đã cập nhật giá (lịch sử giá được ghi tự động)." });
        }).Quyen("GIABAN").WithSummary("Đổi giá: {maBT, giaMoi} cho một biến thể, hoặc {maSP, phanTram} (+10 / -20) cho cả sản phẩm");

        // ===================== Khách hàng =====================

        api.MapGet("/khachhang", async (string? q) => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (100) * FROM dbo.vw_KhachHangThanhVien
            WHERE @q IS NULL OR SoDienThoai LIKE @q + '%' OR HoTen LIKE N'%' + @q + N'%'
            ORDER BY MaKH DESC
            """, P("@q", Rong(q)))))
           .Quyen("KHACHHANG").WithSummary("Tìm khách hàng thành viên (?q=SĐT hoặc tên)");

        api.MapPost("/khachhang", async (KhachHangReq r) =>
        {
            var maKH = PRa("@MaKH");
            await db.ChayAsync("dbo.sp_ThemKhachHang", P("@HoTen", r.HoTen), P("@SoDienThoai", r.SoDienThoai), P("@Email", Rong(r.Email)),
                               P("@NgaySinh", r.NgaySinh?.Date), P("@GioiTinh", Rong(r.GioiTinh)), P("@DiaChi", Rong(r.DiaChi)), maKH);
            return Results.Json(new { maKH = maKH.Value }, statusCode: 201);
        }).Quyen("KHACHHANG").WithSummary("Đăng ký thành viên tại quầy");

        // ===================== Bán hàng, hóa đơn, đổi trả =====================

        api.MapPost("/banhang", async (HttpContext http, BanHangReq r) =>
        {
            if (r.DanhSach is not { Count: > 0 }) return Loi(400, "Hóa đơn phải có ít nhất một món.");
            if (!NghiepVu.DsPhuongThuc.Any(p => p.Ma == r.PhuongThuc)) return Loi(400, "Phương thức phải là TIENMAT, CHUYENKHOAN, THE hoặc VIDIENTU.");
            var ds = Bang(("MaBT", typeof(int)), ("SoLuong", typeof(int)));
            foreach (var g in r.DanhSach.GroupBy(d => d.MaBT)) ds.Rows.Add(g.Key, g.Sum(d => d.SoLuong));
            // Thẻ / chuyển khoản / ví: thu ngân nhập mã giao dịch của máy POS; bỏ trống thì sinh mã để demo
            var maGD = r.PhuongThuc == "TIENMAT" ? null : Rong(r.MaGiaoDich) ?? $"POS-{r.PhuongThuc}-{DateTime.Now:yyyyMMddHHmmssfff}";
            var maHD = PRa("@MaHD");
            await db.ChayAsync("dbo.sp_BanHang", P("@MaNV", MaNV(http)), P("@MaKH", r.MaKH), PBang("@DanhSach", "dbo.KieuDanhSachHang", ds),
                               P("@MaCode", Rong(r.MaCode)?.ToUpperInvariant()), P("@DiemSuDung", r.DiemSuDung), P("@KenhBan", "TAIQUAY"),
                               P("@PhuongThuc", r.PhuongThuc), P("@MaGiaoDich", maGD), maHD);
            var hd = await db.BangAsync("SELECT MaHD, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc, ThanhTien FROM dbo.HoaDon WHERE MaHD = @id",
                                        P("@id", maHD.Value));
            return Results.Json(hd[0], statusCode: 201);
        }).Quyen("BANHANG").WithSummary("Bán hàng tại quầy (sp_BanHang): trừ tồn, áp KM, giảm hạng, tích/dùng điểm");

        api.MapGet("/hoadon", async (DateTime? tu, DateTime? den, string? kenh, string? q) => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (200) hd.MaHD, hd.NgayLap, hd.KenhBan, hd.TrangThai, hd.TongTienHang, hd.ThanhTien,
                   kh.HoTen AS TenKhachHang, kh.SoDienThoai, nv.HoTen AS ThuNgan
            FROM dbo.HoaDon hd
            LEFT JOIN dbo.KhachHang kh ON kh.MaKH = hd.MaKH
            LEFT JOIN dbo.NhanVien  nv ON nv.MaNV = hd.MaNV
            WHERE (@tu IS NULL OR hd.NgayLap >= @tu)
              AND (@den IS NULL OR hd.NgayLap < DATEADD(DAY, 1, @den))
              AND (@kenh IS NULL OR hd.KenhBan = @kenh)
              AND (@q IS NULL OR kh.SoDienThoai = @q OR CAST(hd.MaHD AS VARCHAR(12)) = @q)
            ORDER BY hd.MaHD DESC
            """, P("@tu", tu?.Date), P("@den", den?.Date), P("@kenh", Rong(kenh)), P("@q", Rong(q)))))
           .Quyen("HOADON").WithSummary("200 hóa đơn mới nhất (?tu, ?den, ?kenh=TAIQUAY|ONLINE, ?q=mã HĐ hoặc SĐT)");

        api.MapGet("/hoadon/{maHD:int}", async (int maHD) =>
        {
            var dong = await db.BangAsync("SELECT * FROM dbo.vw_ChiTietHoaDon WHERE MaHD = @id ORDER BY TenSP", P("@id", maHD));
            if (dong.Count == 0) return Loi(404, "Không có hóa đơn này.");
            var tt = await db.BangAsync("SELECT PhuongThuc, SoTien, MaGiaoDich, NgayThanhToan, TrangThai FROM dbo.ThanhToan WHERE MaHD = @id", P("@id", maHD));
            return Results.Ok(new { dong, thanhToan = tt });
        }).Quyen("HOADON").WithSummary("Chi tiết hóa đơn và các lần thanh toán");

        api.MapPost("/hoadon/{maHD:int}/huy", async (HttpContext http, int maHD) =>
        {
            await db.ChayAsync("dbo.sp_HuyHoaDon", P("@MaHD", maHD), P("@MaNV", MaNV(http)));
            return Results.Ok(new { thongBao = $"Đã hủy hóa đơn {maHD}: hoàn tồn, điểm, lượt khuyến mãi." });
        }).Quyen("HUYHOADON").WithSummary("Hủy hóa đơn (sp_HuyHoaDon)");

        api.MapGet("/doitra", async () => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (200) p.MaPDT, p.MaHD, p.NgayDoiTra, p.LoaiPhieu, p.LyDo, p.TongTienHoan, nv.HoTen AS TenNV
            FROM dbo.PhieuDoiTra p JOIN dbo.NhanVien nv ON nv.MaNV = p.MaNV
            ORDER BY p.MaPDT DESC
            """))).Quyen("DOITRA").WithSummary("Phiếu đổi trả gần nhất");

        api.MapPost("/doitra", async (HttpContext http, DoiTraReq r) =>
        {
            if (r.LoaiPhieu is not ("DOI" or "TRA")) return Loi(400, "Loại phiếu phải là DOI hoặc TRA.");
            if (r.DanhSach is not { Count: > 0 }) return Loi(400, "Phiếu phải có ít nhất một món.");
            var ds = Bang(("MaBT", typeof(int)), ("SoLuong", typeof(int)), ("MaBTDoi", typeof(int)));
            foreach (var d in r.DanhSach) ds.Rows.Add(d.MaBT, d.SoLuong, (object?)d.MaBTDoi ?? DBNull.Value);
            var maPDT = PRa("@MaPDT");
            await db.ChayAsync("dbo.sp_DoiTraHang", P("@MaHD", r.MaHD), P("@MaNV", MaNV(http)), P("@LoaiPhieu", r.LoaiPhieu),
                               PBang("@DanhSach", "dbo.KieuDanhSachDoiTra", ds), P("@LyDo", Rong(r.LyDo)), maPDT);
            return Results.Json(new { maPDT = maPDT.Value }, statusCode: 201);
        }).Quyen("DOITRA").WithSummary("Lập phiếu đổi (DOI, kèm maBTDoi) hoặc trả hàng (TRA, hoàn tiền)");

        // ===================== Nhập hàng, nhà cung cấp =====================

        api.MapGet("/nhacungcap", async () => Results.Ok(await db.BangAsync(
            "SELECT MaNCC, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue FROM dbo.NhaCungCap ORDER BY TenNCC")))
           .Quyen("NHAPHANG").WithSummary("Danh sách nhà cung cấp");

        api.MapGet("/phieunhap", async () => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (200) pn.MaPN, pn.NgayNhap, pn.TongTien, pn.GhiChu, ncc.TenNCC, nv.HoTen AS TenNV
            FROM dbo.PhieuNhap pn
            JOIN dbo.NhaCungCap ncc ON ncc.MaNCC = pn.MaNCC
            JOIN dbo.NhanVien nv ON nv.MaNV = pn.MaNV
            ORDER BY pn.MaPN DESC
            """))).Quyen("NHAPHANG").WithSummary("Phiếu nhập gần nhất");

        api.MapGet("/phieunhap/{maPN:int}", async (int maPN) => Results.Ok(await db.BangAsync(
            """
            SELECT ct.MaBT, tk.SKU, tk.TenSP, tk.TenMau, tk.TenKichCo, ct.SoLuong, ct.DonGiaNhap, ct.SoLuong * ct.DonGiaNhap AS ThanhTien
            FROM dbo.CT_PhieuNhap ct JOIN dbo.vw_TonKho tk ON tk.MaBT = ct.MaBT
            WHERE ct.MaPN = @id ORDER BY tk.TenSP
            """, P("@id", maPN)))).Quyen("NHAPHANG").WithSummary("Chi tiết phiếu nhập");

        api.MapPost("/phieunhap", async (HttpContext http, NhapHangReq r) =>
        {
            if (r.DanhSach is not { Count: > 0 }) return Loi(400, "Phiếu nhập phải có ít nhất một món.");
            var ds = Bang(("MaBT", typeof(int)), ("SoLuong", typeof(int)), ("DonGiaNhap", typeof(decimal)));
            foreach (var d in r.DanhSach) ds.Rows.Add(d.MaBT, d.SoLuong, d.DonGiaNhap);
            var maPN = PRa("@MaPN");
            await db.ChayAsync("dbo.sp_NhapHang", P("@MaNCC", r.MaNCC), P("@MaNV", MaNV(http)),
                               PBang("@DanhSach", "dbo.KieuDanhSachNhap", ds), P("@GhiChu", Rong(r.GhiChu)), maPN);
            return Results.Json(new { maPN = maPN.Value }, statusCode: 201);
        }).Quyen("NHAPHANG").WithSummary("Nhập hàng (sp_NhapHang): cộng tồn, giá nhập phải nhỏ hơn giá bán");

        // ===================== Kiểm kê (file 14) =====================

        api.MapGet("/kiemke", async () => Results.Ok(await db.BangAsync(
            """
            SELECT p.MaPKK, p.NgayKiemKe, p.TrangThai, p.NgayChot, p.GhiChu, nv.HoTen AS TenNV,
                   (SELECT COUNT(*) FROM dbo.CT_KiemKe c WHERE c.MaPKK = p.MaPKK) AS SoDong,
                   (SELECT ISNULL(SUM(c.ChenhLech), 0) FROM dbo.CT_KiemKe c WHERE c.MaPKK = p.MaPKK) AS TongChenhLech
            FROM dbo.PhieuKiemKe p JOIN dbo.NhanVien nv ON nv.MaNV = p.MaNV
            ORDER BY p.MaPKK DESC
            """))).Quyen("KIEMKE").WithSummary("Danh sách phiếu kiểm kê");

        api.MapGet("/kiemke/{maPKK:int}", async (int maPKK) => Results.Ok(await db.BangAsync(
            """
            SELECT c.MaBT, tk.SKU, tk.TenSP, tk.TenMau, tk.TenKichCo, c.SoLuongHeThong, c.SoLuongThucTe, c.ChenhLech, c.LyDo
            FROM dbo.CT_KiemKe c JOIN dbo.vw_TonKho tk ON tk.MaBT = c.MaBT
            WHERE c.MaPKK = @id ORDER BY tk.TenSP
            """, P("@id", maPKK)))).Quyen("KIEMKE").WithSummary("Các dòng của một phiếu kiểm kê");

        api.MapPost("/kiemke", async (HttpContext http, KiemKeReq r) =>
            Results.Json(new { maPKK = await db.LenhAsync(
                "INSERT dbo.PhieuKiemKe (MaNV, GhiChu) VALUES (@nv, @gc); SELECT CAST(SCOPE_IDENTITY() AS INT);",
                P("@nv", MaNV(http)), P("@gc", Rong(r.GhiChu))) }, statusCode: 201))
           .Quyen("KIEMKE").WithSummary("Mở phiếu kiểm kê mới (DANGKIEM)");

        api.MapPost("/kiemke/{maPKK:int}/dong", async (int maPKK, DongKiemKeReq r) =>
        {
            // Số hệ thống lấy đúng tồn lúc ghi (TR14 kiểm tra); ghi lại dòng đã có thì cập nhật
            var n = await db.LenhAsync(
                """
                IF EXISTS (SELECT 1 FROM dbo.CT_KiemKe WHERE MaPKK = @id AND MaBT = @bt)
                    UPDATE dbo.CT_KiemKe
                    SET SoLuongHeThong = (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @bt), SoLuongThucTe = @tt, LyDo = @ld
                    WHERE MaPKK = @id AND MaBT = @bt;
                ELSE
                    INSERT dbo.CT_KiemKe (MaPKK, MaBT, SoLuongHeThong, SoLuongThucTe, LyDo)
                    SELECT @id, MaBT, SoLuongTon, @tt, @ld FROM dbo.BienThe WHERE MaBT = @bt;
                SELECT @@ROWCOUNT;
                """, P("@id", maPKK), P("@bt", r.MaBT), P("@tt", r.SoLuongThucTe), P("@ld", Rong(r.LyDo)));
            return n == 0 ? Loi(404, "Không có biến thể này.") : Results.Ok(new { thongBao = "Đã ghi số đếm." });
        }).Quyen("KIEMKE").WithSummary("Ghi số đếm thực tế của một biến thể (có chênh lệch thì bắt buộc lý do)");

        api.MapPost("/kiemke/{maPKK:int}/chot", async (int maPKK) =>
            await db.LenhAsync("UPDATE dbo.PhieuKiemKe SET TrangThai = 'DACHOT', NgayChot = SYSDATETIME() WHERE MaPKK = @id AND TrangThai = 'DANGKIEM'; SELECT @@ROWCOUNT;",
                               P("@id", maPKK)) == 0
                ? Loi(400, "Không có phiếu đang kiểm này (phiếu đã chốt / đã hủy là chứng từ, không đổi được).")
                : Results.Ok(new { thongBao = "Đã chốt phiếu: chênh lệch đã cộng vào tồn kho." }))
           .Quyen("KIEMKE").WithSummary("Chốt phiếu: cộng chênh lệch vào tồn (TR13)");

        api.MapPost("/kiemke/{maPKK:int}/huy", async (int maPKK) =>
            await db.LenhAsync("UPDATE dbo.PhieuKiemKe SET TrangThai = 'DAHUY' WHERE MaPKK = @id AND TrangThai = 'DANGKIEM'; SELECT @@ROWCOUNT;", P("@id", maPKK)) == 0
                ? Loi(400, "Không có phiếu đang kiểm này (phiếu đã chốt / đã hủy là chứng từ, không đổi được).")
                : Results.Ok(new { thongBao = "Đã hủy phiếu, tồn kho không đổi." }))
           .Quyen("KIEMKE").WithSummary("Hủy phiếu kiểm kê");

        // ===================== Giao hàng (file 13) =====================

        api.MapGet("/giaohang", async (string? trangThai) => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (300) g.MaHD, g.TrangThai, g.TenNguoiNhan, g.SoDienThoaiNhan, g.DiaChiNhan, g.PhiShip,
                   g.MaVanDon, g.GhiChu, dv.TenDVVC, hd.NgayLap, hd.ThanhTien, kh.HoTen AS TenKhachHang
            FROM dbo.GiaoHang g
            JOIN dbo.HoaDon hd ON hd.MaHD = g.MaHD
            LEFT JOIN dbo.KhachHang kh ON kh.MaKH = hd.MaKH
            LEFT JOIN dbo.DonViVanChuyen dv ON dv.MaDVVC = g.MaDVVC
            WHERE @tt IS NULL OR g.TrangThai = @tt
            ORDER BY g.MaHD DESC
            """, P("@tt", Rong(trangThai))))).Quyen("GIAOHANG")
           .WithSummary("Đơn giao hàng (?trangThai=CHOXACNHAN|DAXACNHAN|DANGGIAO|DAGIAO|GIAOTHATBAI|DAHUY)");

        api.MapGet("/giaohang/chuatao", async () => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (100) hd.MaHD, hd.NgayLap, hd.ThanhTien, kh.HoTen, kh.SoDienThoai, kh.DiaChi
            FROM dbo.HoaDon hd JOIN dbo.KhachHang kh ON kh.MaKH = hd.MaKH
            WHERE hd.KenhBan = 'ONLINE' AND hd.TrangThai = 'HOANTHANH'
              AND NOT EXISTS (SELECT 1 FROM dbo.GiaoHang g WHERE g.MaHD = hd.MaHD)
            ORDER BY hd.MaHD DESC
            """))).Quyen("GIAOHANG").WithSummary("Đơn online đã đặt nhưng chưa tạo phiếu giao");

        api.MapGet("/donvivanchuyen", async () => Results.Ok(await db.BangAsync(
            "SELECT MaDVVC, TenDVVC, SoDienThoai FROM dbo.DonViVanChuyen WHERE TrangThai = 1 ORDER BY TenDVVC")))
           .Quyen("GIAOHANG").WithSummary("Đơn vị vận chuyển đang hợp tác");

        api.MapPost("/giaohang", async (GiaoHangReq r) =>
        {
            await db.LenhAsync(
                """
                INSERT dbo.GiaoHang (MaHD, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan, PhiShip, GhiChu)
                VALUES (@hd, @ten, @sdt, @dc, @phi, @gc); SELECT @@ROWCOUNT;
                """, P("@hd", r.MaHD), P("@ten", Rong(r.TenNguoiNhan)), P("@sdt", Rong(r.SoDienThoaiNhan)),
                P("@dc", Rong(r.DiaChiNhan)), P("@phi", r.PhiShip), P("@gc", Rong(r.GhiChu)));
            return Results.Json(new { maHD = r.MaHD, trangThai = "CHOXACNHAN" }, statusCode: 201);
        }).Quyen("GIAOHANG").WithSummary("Tạo phiếu giao cho đơn online (bắt đầu ở CHOXACNHAN)");

        api.MapPut("/giaohang/{maHD:int}/trangthai", async (HttpContext http, int maHD, TrangThaiGiaoReq r) =>
        {
            // Hủy giao = hủy hóa đơn (TR7 hoàn tồn, điểm, tiền) nên cần quyền hủy hóa đơn
            if (r.TrangThai == "DAHUY" && !QuyenCua(http.Session.MaVaiTro()).Contains("HUYHOADON"))
                return Loi(403, "Hủy đơn giao sẽ hủy hóa đơn: cần quyền Quản lý.");
            var n = await db.LenhAsync(
                """
                UPDATE dbo.GiaoHang
                SET TrangThai = @tt, MaDVVC = COALESCE(@dv, MaDVVC), MaVanDon = COALESCE(@vd, MaVanDon), GhiChu = @gc
                WHERE MaHD = @hd; SELECT @@ROWCOUNT;
                """, P("@hd", maHD), P("@tt", r.TrangThai), P("@dv", r.MaDVVC), P("@vd", Rong(r.MaVanDon)),
                P("@gc", Rong(r.GhiChu) ?? $"Cập nhật bởi {http.Session.HoTenNV()}"));
            return n == 0 ? Loi(404, "Đơn này chưa có phiếu giao.") : Results.Ok(new { maHD, trangThai = r.TrangThai });
        }).Quyen("GIAOHANG").WithSummary("Chuyển trạng thái giao (TR12 kiểm tra bước hợp lệ; DANGGIAO cần maDVVC + maVanDon)");

        api.MapGet("/giaohang/{maHD:int}/lichsu", async (int maHD) => Results.Ok(await db.BangAsync(
            "SELECT TrangThaiCu, TrangThaiMoi, ThoiGian, NguoiCapNhat, GhiChu FROM dbo.LichSuGiaoHang WHERE MaHD = @id ORDER BY MaLSGH",
            P("@id", maHD)))).Quyen("GIAOHANG").WithSummary("Lịch sử trạng thái giao của một đơn");

        // ===================== Công nợ nhà cung cấp (file 15) =====================

        api.MapGet("/congno", async (bool? tatCa) => Results.Ok(await db.BangAsync(
            "SELECT * FROM dbo.fn_CongNoPhieuNhap(SYSDATETIME()) WHERE @all = 1 OR ConNo > 0 ORDER BY HanTra",
            P("@all", tatCa == true)))).Quyen("CONGNO").WithSummary("Công nợ theo phiếu nhập (mặc định chỉ phiếu còn nợ; ?tatCa=true)");

        api.MapGet("/congno/phieuchi", async () => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (200) t.MaTTNCC, t.MaPN, ncc.TenNCC, t.NgayChi, t.SoTien, t.PhuongThuc, t.MaGiaoDich, t.TrangThai, t.GhiChu, nv.HoTen AS TenNV
            FROM dbo.ThanhToanNCC t
            JOIN dbo.PhieuNhap pn ON pn.MaPN = t.MaPN
            JOIN dbo.NhaCungCap ncc ON ncc.MaNCC = pn.MaNCC
            JOIN dbo.NhanVien nv ON nv.MaNV = t.MaNV
            ORDER BY t.MaTTNCC DESC
            """))).Quyen("CONGNO").WithSummary("Phiếu chi trả nhà cung cấp");

        api.MapPost("/congno/phieuchi", async (HttpContext http, TraNccReq r) =>
            Results.Json(new { maTTNCC = await db.LenhAsync(
                """
                INSERT dbo.ThanhToanNCC (MaPN, MaNV, SoTien, PhuongThuc, MaGiaoDich, GhiChu)
                VALUES (@pn, @nv, @tien, @pt, @gd, @gc); SELECT CAST(SCOPE_IDENTITY() AS INT);
                """, P("@pn", r.MaPN), P("@nv", MaNV(http)), P("@tien", r.SoTien), P("@pt", r.PhuongThuc),
                P("@gd", Rong(r.MaGiaoDich)), P("@gc", Rong(r.GhiChu))) }, statusCode: 201))
           .Quyen("CONGNO").WithSummary("Trả tiền nhà cung cấp cho một phiếu nhập (TIENMAT | CHUYENKHOAN kèm mã)");

        api.MapPost("/congno/phieuchi/{id:int}/huy", async (int id) =>
            await db.LenhAsync("UPDATE dbo.ThanhToanNCC SET TrangThai = 'DAHUY' WHERE MaTTNCC = @id AND TrangThai = 'HOPLE'; SELECT @@ROWCOUNT;",
                               P("@id", id)) == 0
                ? Loi(404, "Không có phiếu chi hợp lệ này.")
                : Results.Ok(new { thongBao = "Đã hủy phiếu chi." }))
           .Quyen("CONGNO").WithSummary("Hủy phiếu chi nhà cung cấp");

        // ===================== Thu chi, sổ quỹ (file 16) =====================

        api.MapGet("/quy", async () => Results.Ok(await db.BangAsync("SELECT * FROM dbo.fn_SoDuQuy(SYSDATETIME()) ORDER BY MaQuy")))
           .Quyen("THUCHI").WithSummary("Số dư các quỹ hiện tại");

        api.MapGet("/danhmucthuchi", async () => Results.Ok(await db.BangAsync("SELECT MaDMTC, TenDMTC, Loai FROM dbo.DanhMucThuChi ORDER BY Loai, TenDMTC")))
           .Quyen("THUCHI").WithSummary("Danh mục thu / chi");

        api.MapGet("/phieuthuchi", async () => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (200) p.MaPTC, p.NgayLap, q.TenQuy, dm.TenDMTC, dm.Loai, p.SoTien, p.NoiDung, p.TrangThai, nv.HoTen AS TenNV
            FROM dbo.PhieuThuChi p
            JOIN dbo.QuyTien q ON q.MaQuy = p.MaQuy
            JOIN dbo.DanhMucThuChi dm ON dm.MaDMTC = p.MaDMTC
            JOIN dbo.NhanVien nv ON nv.MaNV = p.MaNV
            ORDER BY p.MaPTC DESC
            """))).Quyen("THUCHI").WithSummary("Phiếu thu / chi gần nhất");

        api.MapPost("/phieuthuchi", async (HttpContext http, PhieuThuChiReq r) =>
            Results.Json(new { maPTC = await db.LenhAsync(
                """
                INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, SoTien, NoiDung)
                VALUES (@q, @dm, @nv, @tien, @nd); SELECT CAST(SCOPE_IDENTITY() AS INT);
                """, P("@q", r.MaQuy), P("@dm", r.MaDMTC), P("@nv", MaNV(http)), P("@tien", r.SoTien), P("@nd", Rong(r.NoiDung))) },
                statusCode: 201))
           .Quyen("THUCHI").WithSummary("Lập phiếu thu hoặc chi (loại theo danh mục; quỹ không được âm)");

        api.MapPost("/phieuthuchi/{id:int}/huy", async (int id) =>
            await db.LenhAsync("UPDATE dbo.PhieuThuChi SET TrangThai = 'DAHUY' WHERE MaPTC = @id AND TrangThai = 'HOPLE'; SELECT @@ROWCOUNT;",
                               P("@id", id)) == 0
                ? Loi(404, "Không có phiếu hợp lệ này.")
                : Results.Ok(new { thongBao = "Đã hủy phiếu." }))
           .Quyen("THUCHI").WithSummary("Hủy phiếu thu / chi");

        api.MapGet("/soquy", async (int maQuy, DateTime tu, DateTime den) => Results.Ok(await db.BangAsync(
            """
            SELECT TOP (1000) * FROM dbo.vw_SoQuy
            WHERE MaQuy = @q AND NgayGhiSo >= @tu AND NgayGhiSo < DATEADD(DAY, 1, @den)
            ORDER BY NgayGhiSo DESC
            """, P("@q", maQuy), P("@tu", tu.Date), P("@den", den.Date))))
           .Quyen("THUCHI").WithSummary("Sổ quỹ: mọi khoản thu chi của một quỹ trong khoảng ngày");

        // ===================== Khuyến mãi =====================

        api.MapGet("/khuyenmai", async () => Results.Ok(await db.BangAsync("SELECT * FROM dbo.KhuyenMai ORDER BY MaKM DESC")))
           .Quyen("KHUYENMAI").WithSummary("Tất cả mã khuyến mãi");

        api.MapPost("/khuyenmai", async (KhuyenMaiReq r) =>
            Results.Json(new { maKM = await db.LenhAsync(
                """
                INSERT dbo.KhuyenMai (MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayBatDau, NgayKetThuc, SoLuotToiDa)
                VALUES (@code, @ten, @loai, @gt, @dtt, @gtd, @bd, @kt, @sl); SELECT CAST(SCOPE_IDENTITY() AS INT);
                """, P("@code", Rong(r.MaCode)?.ToUpperInvariant()), P("@ten", Rong(r.TenKM)), P("@loai", r.LoaiGiam), P("@gt", r.GiaTriGiam),
                P("@dtt", r.DonToiThieu), P("@gtd", r.GiamToiDa), P("@bd", r.NgayBatDau), P("@kt", r.NgayKetThuc), P("@sl", r.SoLuotToiDa)) },
                statusCode: 201))
           .Quyen("KHUYENMAI").WithSummary("Tạo mã khuyến mãi (PHANTRAM | SOTIEN)");

        api.MapPut("/khuyenmai/{maKM:int}/trangthai", async (int maKM, BatTatReq r) =>
            await db.LenhAsync("UPDATE dbo.KhuyenMai SET TrangThai = @tt WHERE MaKM = @id; SELECT @@ROWCOUNT;",
                               P("@tt", r.TrangThai), P("@id", maKM)) == 0
                ? Loi(404, "Không có mã khuyến mãi này.")
                : Results.Ok(new { maKM, trangThai = r.TrangThai }))
           .Quyen("KHUYENMAI").WithSummary("Bật / tắt mã khuyến mãi (không có xóa: mã đã dùng còn trên hóa đơn cũ)");

        // ===================== Danh mục sản phẩm (file 20) =====================

        api.MapGet("/danhmuc", async () => Results.Ok(await db.BangAsync(
            """
            SELECT dm.MaDM, dm.TenDM, dm.MaDMCha, cha.TenDM AS TenDMCha,
                   (SELECT COUNT(*) FROM dbo.SanPham sp WHERE sp.MaDM = dm.MaDM) AS SoSanPham
            FROM dbo.DanhMuc dm
            LEFT JOIN dbo.DanhMuc cha ON cha.MaDM = dm.MaDMCha
            ORDER BY dm.TenDM
            """))).Quyen("DANHMUC").WithSummary("Danh mục kèm danh mục cha và số sản phẩm");

        api.MapPost("/danhmuc", async (DanhMucReq r) =>
        {
            var maDM = PRa("@MaDM");
            await db.ChayAsync("dbo.sp_ThemDanhMuc", P("@TenDM", r.TenDM), P("@MaDMCha", r.MaDMCha), maDM);
            return Results.Json(new { maDM = maDM.Value }, statusCode: 201);
        }).Quyen("DANHMUC").WithSummary("Thêm tay một danh mục (maDMCha bỏ trống = danh mục gốc)");

        api.MapPost("/danhmuc/nhap", async (NhapDanhMucReq r) =>
            r.Dong is not { Count: > 0 and <= 1000 }
                ? Loi(400, "File phải có từ 1 đến 1000 dòng danh mục.")
                : Results.Ok(await db.BangAsync("dbo.sp_NhapDanhMuc",
                    P("@DuLieu", System.Text.Json.JsonSerializer.Serialize(r.Dong, System.Text.Json.JsonSerializerOptions.Web)))))
           .Quyen("DANHMUC").WithSummary("Nhập nhiều danh mục (từ file CSV): tất cả hoặc không; tên đã có thì bỏ qua");
    }
}
