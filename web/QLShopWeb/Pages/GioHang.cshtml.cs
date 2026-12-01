using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>
/// Giỏ hàng: xem (sp_Web_XemGioHang), sửa số lượng / bỏ món (sp_ThemVaoGioHang),
/// thanh toán (sp_ThanhToanGioHang). Tồn kho chỉ bị trừ lúc thanh toán (QT-GH3).
/// </summary>
public class GioHangModel(Db db) : PageModel
{
    public static readonly (string Ma, string Ten)[] DsPhuongThuc =
    [
        ("TIENMAT", "Tiền mặt khi nhận hàng"),
        ("CHUYENKHOAN", "Chuyển khoản"),
        ("THE", "Thẻ ngân hàng"),
        ("VIDIENTU", "Ví điện tử"),
    ];

    public List<DongGio> Dong { get; private set; } = [];
    public KhachHangWeb? Khach { get; private set; }
    public string? LoiTai { get; private set; }

    public decimal TamTinh => Dong.Sum(d => d.ThanhTien);

    public async Task<IActionResult> OnGetAsync()
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return RedirectToPage("/DangNhap");
        try
        {
            Dong = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", maKH));
            HttpContext.Session.DatSoMonGio(Dong.Sum(d => d.SoLuong));
            Khach = (await db.ProcAsync("dbo.sp_Web_TimKhachHang", KhachHangWeb.Doc,
                                        P("@SoDienThoai", HttpContext.Session.SoDienThoai()))).FirstOrDefault();
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
        return Page();
    }

    /// <summary>Sửa số lượng; 0 = bỏ món khỏi giỏ.</summary>
    public async Task<IActionResult> OnPostSuaAsync(int maBT, int soLuong)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return RedirectToPage("/DangNhap");
        try
        {
            await db.ChayAsync("dbo.sp_ThemVaoGioHang", P("@MaKH", maKH), P("@MaBT", maBT), P("@SoLuong", soLuong));
            TempData["ThongBao"] = soLuong == 0 ? "Đã bỏ món khỏi giỏ." : "Đã cập nhật số lượng.";
        }
        catch (SqlException ex)
        {
            TempData["Loi"] = ThongBao(ex);
        }
        return RedirectToPage();
    }

    public async Task<IActionResult> OnPostThanhToanAsync(string phuongThuc, string? maCode, int diemSuDung)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return RedirectToPage("/DangNhap");

        // Giả lập cổng thanh toán: thẻ, chuyển khoản, ví điện tử phải có mã giao dịch duy nhất (lỗi 50018 nếu thiếu).
        string? maGiaoDich = phuongThuc == "TIENMAT"
            ? null
            : $"WEB-{phuongThuc}-{DateTime.Now:yyyyMMddHHmmssfff}-{maKH}";

        var maHD = PRa("@MaHD");
        try
        {
            await db.ChayAsync("dbo.sp_ThanhToanGioHang",
                P("@MaKH", maKH), P("@PhuongThuc", phuongThuc), P("@MaGiaoDich", maGiaoDich),
                P("@MaCode", string.IsNullOrWhiteSpace(maCode) ? null : maCode.Trim().ToUpperInvariant()),
                P("@DiemSuDung", diemSuDung), maHD);
            HttpContext.Session.DatSoMonGio(0);
            TempData["ThongBao"] = $"Đặt hàng thành công. Mã hóa đơn: {maHD.Value}.";
            return RedirectToPage("/DonHang");
        }
        catch (SqlException ex)
        {
            // QT-GH4: lỗi thì CSDL đã ROLLBACK toàn bộ, giỏ còn nguyên để khách sửa
            TempData["Loi"] = ThongBao(ex);
            return RedirectToPage();
        }
    }
}
