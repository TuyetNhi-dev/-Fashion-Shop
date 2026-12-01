using System.Data;
using System.Globalization;
using Microsoft.Data.SqlClient;

namespace QLShopWeb;

/// <summary>Gọi CSDL QLShopThoiTrang. Mỗi lần gọi mở một kết nối (đã có connection pool).</summary>
public sealed class Db(string chuoiKetNoi)
{
    /// <summary>Gọi stored procedure trả về một bảng.</summary>
    public Task<List<T>> ProcAsync<T>(string tenProc, Func<SqlDataReader, T> map, params SqlParameter[] thamSo)
        => DocAsync(tenProc, CommandType.StoredProcedure, map, thamSo);

    /// <summary>Chạy câu SELECT cố định (không ghép chuỗi từ dữ liệu người dùng).</summary>
    public Task<List<T>> SelectAsync<T>(string sql, Func<SqlDataReader, T> map)
        => DocAsync(sql, CommandType.Text, map);

    /// <summary>Gọi stored procedure không trả bảng; tham số OUTPUT đọc lại từ đối tượng SqlParameter.</summary>
    public async Task ChayAsync(string tenProc, params SqlParameter[] thamSo)
    {
        await using var cn = new SqlConnection(chuoiKetNoi);
        await using var cmd = new SqlCommand(tenProc, cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.AddRange(thamSo);
        await cn.OpenAsync();
        await cmd.ExecuteNonQueryAsync();
    }

    private async Task<List<T>> DocAsync<T>(string lenh, CommandType kieu, Func<SqlDataReader, T> map,
                                            params SqlParameter[] thamSo)
    {
        await using var cn = new SqlConnection(chuoiKetNoi);
        await using var cmd = new SqlCommand(lenh, cn) { CommandType = kieu };
        cmd.Parameters.AddRange(thamSo);
        await cn.OpenAsync();
        await using var rd = await cmd.ExecuteReaderAsync();
        var kq = new List<T>();
        while (await rd.ReadAsync()) kq.Add(map(rd));
        return kq;
    }

    public static SqlParameter P(string ten, object? giaTri) => new(ten, giaTri ?? DBNull.Value);

    /// <summary>Tham số OUTPUT kiểu INT (ví dụ @MaKH, @MaHD).</summary>
    public static SqlParameter PRa(string ten) => new(ten, SqlDbType.Int) { Direction = ParameterDirection.Output };

    /// <summary>Lỗi nghiệp vụ (THROW 500xx/501xx) hiện nguyên văn; lỗi khác kèm số lỗi để dễ tra.</summary>
    public static string ThongBao(SqlException ex) => ex.Number switch
    {
        >= 50000 => ex.Message,
        18456    => "Không đăng nhập được SQL Server bằng web.shop (lỗi 18456): kiểm tra đã bật Mixed Mode và chạy file 09.",
        229      => "Tài khoản web.shop không có quyền (lỗi 229): kiểm tra đã chạy sql/11_Web.sql sau file 09.",
        _        => $"Lỗi CSDL {ex.Number}: {ex.Message}"
    };
}

/// <summary>Định dạng hiển thị.</summary>
public static class Dinh
{
    private static readonly CultureInfo Vi = CultureInfo.GetCultureInfo("vi-VN");
    public static string Tien(decimal soTien) => soTien.ToString("#,0", Vi) + "đ";
    public static string Ngay(DateTime ngay) => ngay.ToString("dd/MM/yyyy HH:mm", Vi);
}

/// <summary>Thông tin khách đang "đăng nhập", lưu trong session.</summary>
public static class Phien
{
    public static int? MaKH(this ISession s) => s.GetInt32("MaKH");
    public static string? SoDienThoai(this ISession s) => s.GetString("SoDienThoai");
    public static string? HoTen(this ISession s) => s.GetString("HoTen");

    /// <summary>Tổng số món trong giỏ, hiện ở đầu trang; cập nhật mỗi khi đọc hoặc sửa giỏ.</summary>
    public static int SoMonGio(this ISession s) => s.GetInt32("SoMonGio") ?? 0;
    public static void DatSoMonGio(this ISession s, int soMon) => s.SetInt32("SoMonGio", soMon);

    public static void DangNhap(this ISession s, int maKH, string soDienThoai, string hoTen)
    {
        s.SetInt32("MaKH", maKH);
        s.SetString("SoDienThoai", soDienThoai);
        s.SetString("HoTen", hoTen);
    }
}
