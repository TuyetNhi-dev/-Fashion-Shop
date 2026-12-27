using System.Data;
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

    /// <summary>Đọc kết quả câu lệnh (SELECT có tham số hoặc procedure) thành danh sách dòng tên cột -> giá trị, để trả thẳng ra JSON.</summary>
    public Task<List<Dictionary<string, object?>>> BangAsync(string lenh, params SqlParameter[] thamSo)
        => DocAsync(lenh, lenh.StartsWith("dbo.sp_") ? CommandType.StoredProcedure : CommandType.Text, r =>
        {
            var dong = new Dictionary<string, object?>(r.FieldCount);
            for (var i = 0; i < r.FieldCount; i++) dong[r.GetName(i)] = r.IsDBNull(i) ? null : r.GetValue(i);
            return dong;
        }, thamSo);

    /// <summary>Gọi procedure trả nhiều bảng kết quả (ví dụ sp_BaoCaoDoanhThu): mỗi bảng một danh sách dòng.</summary>
    public async Task<List<List<Dictionary<string, object?>>>> NhieuBangAsync(string tenProc, params SqlParameter[] thamSo)
    {
        await using var cn = new SqlConnection(chuoiKetNoi);
        await using var cmd = new SqlCommand(tenProc, cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.AddRange(thamSo);
        await cn.OpenAsync();
        await using var rd = await cmd.ExecuteReaderAsync();
        var kq = new List<List<Dictionary<string, object?>>>();
        do
        {
            var bang = new List<Dictionary<string, object?>>();
            while (await rd.ReadAsync())
            {
                var dong = new Dictionary<string, object?>(rd.FieldCount);
                for (var i = 0; i < rd.FieldCount; i++) dong[rd.GetName(i)] = rd.IsDBNull(i) ? null : rd.GetValue(i);
                bang.Add(dong);
            }
            kq.Add(bang);
        } while (await rd.NextResultAsync());
        return kq;
    }

    /// <summary>Chạy câu lệnh ghi có tham số (INSERT/UPDATE), trả số nguyên mà câu lệnh SELECT ở cuối
    /// (SCOPE_IDENTITY() hoặc @@ROWCOUNT). Bảng có trigger không dùng được OUTPUT nên phải SELECT.</summary>
    public async Task<int> LenhAsync(string sql, params SqlParameter[] thamSo)
    {
        await using var cn = new SqlConnection(chuoiKetNoi);
        await using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.AddRange(thamSo);
        await cn.OpenAsync();
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    /// <summary>Tham số bảng (TVP) cho procedure, ví dụ dbo.KieuDanhSachHang.</summary>
    public static SqlParameter PBang(string ten, string kieu, DataTable bang)
        => new(ten, SqlDbType.Structured) { TypeName = kieu, Value = bang };

    public static SqlParameter P(string ten, object? giaTri) => new(ten, giaTri ?? DBNull.Value);

    /// <summary>Tham số OUTPUT kiểu INT (ví dụ @MaKH, @MaHD).</summary>
    public static SqlParameter PRa(string ten) => new(ten, SqlDbType.Int) { Direction = ParameterDirection.Output };

    /// <summary>Lỗi nghiệp vụ (THROW 500xx/501xx) hiện nguyên văn; lỗi khác kèm số lỗi để dễ tra.</summary>
    // Lời giải thích tiếng Việt cho các ràng buộc người dùng hay chạm vào qua trang quản trị
    private static readonly Dictionary<string, string> RangBuoc = new()
    {
        ["CK_CT_KiemKe_LyDo"] = "Số đếm khác số trên hệ thống thì phải ghi lý do.",
        ["CK_CT_KiemKe_SoLuong"] = "Số lượng đếm không được âm.",
        ["CK_GiaoHang_CoVanDon"] = "Trạng thái này cần chọn đơn vị vận chuyển và nhập mã vận đơn (hoặc bước chuyển trạng thái không hợp lệ).",
        ["CK_GiaoHang_VanDonCoDonVi"] = "Có mã vận đơn thì phải chọn đơn vị vận chuyển.",
        ["CK_GiaoHang_SoDienThoaiNhan"] = "Số điện thoại người nhận phải gồm 10 đến 11 chữ số.",
        ["CK_GiaoHang_PhiShip"] = "Phí ship không được âm.",
        ["CK_GiaoHang_TrangThai"] = "Trạng thái giao hàng không hợp lệ.",
        ["PK_GiaoHang"] = "Đơn này đã có phiếu giao.",
        ["UQ_GiaoHang_DVVC_MaVanDon"] = "Mã vận đơn này đã dùng cho đơn khác của cùng đơn vị vận chuyển.",
        ["CK_ThanhToanNCC_ChuyenKhoanCoMa"] = "Chuyển khoản phải có mã giao dịch (số ủy nhiệm chi).",
        ["CK_ThanhToanNCC_PhuongThuc"] = "Trả nhà cung cấp chỉ bằng TIENMAT hoặc CHUYENKHOAN.",
        ["CK_ThanhToanNCC_SoTien"] = "Số tiền phải lớn hơn 0.",
        ["UQ_ThanhToanNCC_MaGiaoDich"] = "Mã giao dịch này đã được dùng.",
        ["UQ_HoaDon_MaGiaoDich"] = "Mã giao dịch này đã được dùng.",
        ["CK_HoaDon_MaGiaoDich"] = "Tiền mặt không có mã giao dịch; thẻ, chuyển khoản và ví điện tử phải có mã giao dịch.",
        ["CK_HoaDon_PhuongThuc"] = "Phương thức thanh toán phải là TIENMAT, THE, CHUYENKHOAN hoặc VIDIENTU.",
        ["CK_PhieuThuChi_SoTien"] = "Số tiền phải lớn hơn 0.",
        ["CK_KhuyenMai_LoaiGiam"] = "Loại giảm phải là PHANTRAM hoặc SOTIEN.",
        ["CK_KhuyenMai_GiaTriGiam"] = "Giá trị giảm phải lớn hơn 0.",
        ["CK_KhuyenMai_PhanTramToiDa100"] = "Giảm theo phần trăm tối đa 100%.",
        ["CK_KhuyenMai_DonToiThieu"] = "Đơn tối thiểu không được âm.",
        ["CK_KhuyenMai_GiamToiDa"] = "Mức giảm tối đa phải lớn hơn 0.",
        ["CK_KhuyenMai_ThoiHan"] = "Ngày kết thúc phải sau ngày bắt đầu.",
        ["CK_KhuyenMai_SoLuotToiDa"] = "Số lượt tối đa phải lớn hơn 0.",
        ["UQ_KhuyenMai_MaCode"] = "Mã khuyến mãi này đã tồn tại.",
        ["CK_KhachHang_SoDienThoai"] = "Số điện thoại phải gồm 10 đến 11 chữ số.",
        ["CK_KhachHang_GioiTinh"] = "Giới tính phải là Nam hoặc Nữ.",
        ["CK_SanPham_GiaBan"] = "Giá bán phải lớn hơn 0.",
        ["CK_SanPham_SoLuongTon"] = "Tồn kho không được âm.",
        ["CK_SanPham_TonToiThieu"] = "Tồn tối thiểu không được âm.",
        ["CK_SanPham_DoiTuong"] = "Đối tượng phải là Nam, Nữ, Unisex hoặc Trẻ em.",
        ["UQ_SanPham_SKU"] = "SKU này đã có.",
        ["UQ_SanPham_Ten_TH_Mau_KichCo"] = "Đã có sản phẩm cùng tên, thương hiệu, màu và size.",
    };

    public static string ThongBao(SqlException ex) => ex.Number switch
    {
        >= 50000 => ex.Message,
        547 or 2601 or 2627 when System.Text.RegularExpressions.Regex.Match(ex.Message, "\"((?:CK|FK|PK|UQ)_\\w+)\"|'((?:CK|FK|PK|UQ)_\\w+)'") is { Success: true } m
            => RangBuoc.GetValueOrDefault(m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value)
               ?? (m.Value.Contains("FK_") ? $"Mã tham chiếu không tồn tại ({m.Value.Trim('"', '\'')})."
                                           : $"Dữ liệu vi phạm ràng buộc {m.Value.Trim('"', '\'')}."),
        18456    => "Không đăng nhập được SQL Server bằng web.shop (lỗi 18456): kiểm tra đã bật Mixed Mode và chạy file 09.",
        229      => "Tài khoản web.shop không có quyền (lỗi 229): kiểm tra đã chạy sql/11_Web.sql sau file 09.",
        _        => $"Lỗi CSDL {ex.Number}: {ex.Message}"
    };
}
