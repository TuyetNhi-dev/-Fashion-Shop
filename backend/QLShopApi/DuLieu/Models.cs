using Microsoft.Data.SqlClient;

namespace QLShopWeb;

/// <summary>Một dòng của vw_Web_SanPham = một sản phẩm (một màu × một size). MaSPDaiDien = MaSP nhỏ nhất của mẫu
/// (cùng TenSP + thương hiệu), dùng làm mã trang sản phẩm. GiaBan = giá gốc, GiaHienTai = giá khách trả (có tính sale).</summary>
public record SanPhamWeb(int MaSP, string SKU, int MaSPDaiDien, string TenSP, string TenDM, string TenTH,
                      string TenMau, string TenKichCo, decimal GiaBan, decimal GiaHienTai, string? TenSale,
                      int SoLuongTon, string TinhTrang, string? DuongDanAnh)
{
    public static SanPhamWeb Doc(SqlDataReader r) => new(
        r.GetInt32(r.GetOrdinal("MaSP")), r.GetString(r.GetOrdinal("SKU")), r.GetInt32(r.GetOrdinal("MaSPDaiDien")),
        r.GetString(r.GetOrdinal("TenSP")), r.GetString(r.GetOrdinal("TenDM")), r.GetString(r.GetOrdinal("TenTH")),
        r.GetString(r.GetOrdinal("TenMau")), r.GetString(r.GetOrdinal("TenKichCo")),
        r.GetDecimal(r.GetOrdinal("GiaBan")), r.GetDecimal(r.GetOrdinal("GiaHienTai")),
        r.IsDBNull(r.GetOrdinal("TenSale")) ? null : r.GetString(r.GetOrdinal("TenSale")),
        r.GetInt32(r.GetOrdinal("SoLuongTon")), r.GetString(r.GetOrdinal("TinhTrang")),
        r.IsDBNull(r.GetOrdinal("DuongDanAnh")) ? null : r.GetString(r.GetOrdinal("DuongDanAnh")));

    public bool DangSale => GiaHienTai < GiaBan;
}

public record KhuyenMai(string MaCode, string TenKM, string LoaiGiam, decimal GiaTriGiam,
                        decimal DonToiThieu, decimal? GiamToiDa, DateTime NgayKetThuc)
{
    public static KhuyenMai Doc(SqlDataReader r) => new(
        r.GetString(r.GetOrdinal("MaCode")), r.GetString(r.GetOrdinal("TenKM")), r.GetString(r.GetOrdinal("LoaiGiam")),
        r.GetDecimal(r.GetOrdinal("GiaTriGiam")), r.GetDecimal(r.GetOrdinal("DonToiThieu")),
        r.IsDBNull(r.GetOrdinal("GiamToiDa")) ? null : r.GetDecimal(r.GetOrdinal("GiamToiDa")),
        r.GetDateTime(r.GetOrdinal("NgayKetThuc")));
}

public record KhachHangWeb(int MaKH, string HoTen, int DiemTichLuy, string TenHang, decimal TyLeGiam)
{
    public static KhachHangWeb Doc(SqlDataReader r) => new(
        r.GetInt32(r.GetOrdinal("MaKH")), r.GetString(r.GetOrdinal("HoTen")), r.GetInt32(r.GetOrdinal("DiemTichLuy")),
        r.GetString(r.GetOrdinal("TenHang")), r.GetDecimal(r.GetOrdinal("TyLeGiam")));
}

/// <summary>Một món trong giỏ (sp_Web_XemGioHang). GiaBan = giá khách trả lúc này (có tính sale).</summary>
public record DongGio(int MaSP, string SKU, string TenSP, string TenMau, string TenKichCo, decimal GiaBan, decimal GiaGoc,
                      int SoLuong, int SoLuongTon, bool DangKinhDoanh, decimal ThanhTien)
{
    public static DongGio Doc(SqlDataReader r) => new(
        r.GetInt32(r.GetOrdinal("MaSP")), r.GetString(r.GetOrdinal("SKU")), r.GetString(r.GetOrdinal("TenSP")),
        r.GetString(r.GetOrdinal("TenMau")), r.GetString(r.GetOrdinal("TenKichCo")), r.GetDecimal(r.GetOrdinal("GiaBan")),
        r.GetDecimal(r.GetOrdinal("GiaGoc")),
        r.GetInt32(r.GetOrdinal("SoLuong")), r.GetInt32(r.GetOrdinal("SoLuongTon")),
        r.GetBoolean(r.GetOrdinal("DangKinhDoanh")), r.GetDecimal(r.GetOrdinal("ThanhTien")));

    public bool DuHang => DangKinhDoanh && SoLuong <= SoLuongTon;
}

public record DonHang(int MaHD, DateTime NgayLap, string KenhBan, decimal TongTienHang, decimal GiamGiaKM,
                      decimal GiamGiaTV, int DiemSuDung, int DiemTichDuoc, decimal ThanhTien, string TrangThai)
{
    public static DonHang Doc(SqlDataReader r) => new(
        r.GetInt32(r.GetOrdinal("MaHD")), r.GetDateTime(r.GetOrdinal("NgayLap")), r.GetString(r.GetOrdinal("KenhBan")),
        r.GetDecimal(r.GetOrdinal("TongTienHang")), r.GetDecimal(r.GetOrdinal("GiamGiaKM")),
        r.GetDecimal(r.GetOrdinal("GiamGiaTV")), r.GetInt32(r.GetOrdinal("DiemSuDung")),
        r.GetInt32(r.GetOrdinal("DiemTichDuoc")), r.GetDecimal(r.GetOrdinal("ThanhTien")),
        r.GetString(r.GetOrdinal("TrangThai")));
}

public record DongDon(int MaHD, string TenSP, string TenMau, string TenKichCo, int SoLuong, decimal DonGia, decimal ThanhTien)
{
    public static DongDon Doc(SqlDataReader r) => new(
        r.GetInt32(r.GetOrdinal("MaHD")), r.GetString(r.GetOrdinal("TenSP")), r.GetString(r.GetOrdinal("TenMau")),
        r.GetString(r.GetOrdinal("TenKichCo")), r.GetInt32(r.GetOrdinal("SoLuong")),
        r.GetDecimal(r.GetOrdinal("DonGia")), r.GetDecimal(r.GetOrdinal("ThanhTien")));
}

/// <summary>Sản phẩm được gợi ý ở giỏ hàng (file 22, sp_Web_GoiYMuaCung) kèm giá thấp nhất và ảnh.</summary>
public record GoiY(int MaSP, string TenSP, string TenDM, decimal GiaThapNhat, string? Anh, string LyDo);
