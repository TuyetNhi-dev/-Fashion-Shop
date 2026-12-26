using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Admin: quản lý nhân viên, tạo tài khoản đăng nhập, đặt lại mật khẩu.</summary>
public sealed class UcNhanVien : UcLuoi
{
    private const string Sql = """
        SELECT nv.MaNV, nv.HoTen, nv.NgaySinh, nv.GioiTinh, nv.SoDienThoai, nv.Email, nv.TenDangNhap,
               nv.NgayVaoLam, nv.LuongCoBan, nv.MaVaiTro, vt.TenVaiTro, nv.TrangThai
        FROM dbo.NhanVien AS nv
        JOIN dbo.VaiTro AS vt ON vt.MaVaiTro = nv.MaVaiTro
        ORDER BY nv.MaNV
        """;

    public UcNhanVien() : base("Nhân viên", Sql, "dbo.NhanVien", "MaNV", CacTruong())
    {
        ThemNut("Đặt lại mật khẩu", (_, _) => UiHelper.Thu(this, DatLaiMatKhau));
    }

    private static Truong[] CacTruong() => new[]
    {
        new Truong("HoTen", "Họ tên", LoaiTruong.Chu, true),
        new Truong("NgaySinh", "Ngày sinh", LoaiTruong.Ngay, true),
        new Truong("GioiTinh", "Giới tính", LoaiTruong.DanhSach, false, LuaChon: new[] { "Nam", "Nữ" }),
        new Truong("SoDienThoai", "Số điện thoại", LoaiTruong.Chu, true),
        new Truong("Email", "Email", LoaiTruong.Chu),
        new Truong("TenDangNhap", "Tên đăng nhập", LoaiTruong.Chu, true),
        new Truong("NgayVaoLam", "Ngày vào làm", LoaiTruong.Ngay, true),
        new Truong("LuongCoBan", "Lương cơ bản (đ)", LoaiTruong.So, true),
        new Truong("MaVaiTro", "Vai trò", LoaiTruong.DanhSach, true,
            SqlNguon: "SELECT MaVaiTro AS GiaTri, TenVaiTro AS Hien FROM dbo.VaiTro ORDER BY TenVaiTro"),
        new Truong("TrangThai", "Đang làm việc (bỏ tích = đã nghỉ)", LoaiTruong.Dung),
    };

    /// <summary>Thêm nhân viên và tài khoản đăng nhập trong một giao dịch.</summary>
    protected override void ThemMoi()
    {
        var cot = _truong.Append(new Truong("MatKhau", "Mật khẩu ban đầu", LoaiTruong.MatKhau, true)).ToArray();
        using var f = new FormNhapLieu("Thêm nhân viên", cot, null);
        if (f.ShowDialog(this) != DialogResult.OK) return;

        var gt = f.GiaTri;
        var matKhau = (string)gt["MatKhau"]!;
        var loi = BamMatKhau.LoiDoManh(matKhau, (string?)gt["SoDienThoai"] ?? "");
        if (loi is not null)
        {
            UiHelper.CanhBao(this, loi);
            return;
        }

        var cotNv = _truong.Select(t => t.Cot).ToArray();
        Chay(() =>
        {
            using var cn = Db.Mo();
            using var tx = cn.BeginTransaction();

            using var cmd = new SqlCommand(
                $"INSERT INTO dbo.NhanVien ({string.Join(", ", cotNv)}) OUTPUT INSERTED.MaNV VALUES ({string.Join(", ", cotNv.Select(c => "@" + c))});",
                cn, tx);
            cmd.Parameters.AddRange(ThamSo(_truong, gt));
            var maNV = (int)cmd.ExecuteScalar()!;

            using var cmd2 = new SqlCommand("INSERT INTO dbo.TaiKhoanNhanVien (MaNV, MatKhauHash) VALUES (@nv, @h);", cn, tx);
            cmd2.Parameters.Add(Db.P("@nv", maNV));
            cmd2.Parameters.Add(Db.P("@h", BamMatKhau.Bam(matKhau)));
            cmd2.ExecuteNonQuery();

            tx.Commit();
        }, "Đã thêm nhân viên và tài khoản đăng nhập.");
    }

    private void DatLaiMatKhau()
    {
        var dong = DongDangChon;
        if (dong is null)
        {
            UiHelper.CanhBao(this, "Chọn một nhân viên.");
            return;
        }

        var cot = new[] { new Truong("MatKhau", "Mật khẩu mới", LoaiTruong.MatKhau, true) };
        using var f = new FormNhapLieu("Đặt lại mật khẩu: " + dong.Row["HoTen"], cot, null);
        if (f.ShowDialog(this) != DialogResult.OK) return;

        var matKhau = (string)f.GiaTri["MatKhau"]!;
        var loi = BamMatKhau.LoiDoManh(matKhau, dong.Row["SoDienThoai"].ToString() ?? "");
        if (loi is not null)
        {
            UiHelper.CanhBao(this, loi);
            return;
        }

        var maNV = dong.Row["MaNV"];
        var hash = BamMatKhau.Bam(matKhau);
        Chay(() =>
        {
            var n = Db.Lenh("UPDATE dbo.TaiKhoanNhanVien SET MatKhauHash = @h, NgayDoiMK = SYSDATETIME() WHERE MaNV = @nv;",
                Db.P("@h", hash), Db.P("@nv", maNV));
            if (n == 0)
                Db.Lenh("INSERT dbo.TaiKhoanNhanVien (MaNV, MatKhauHash) VALUES (@nv, @h);",
                    Db.P("@h", hash), Db.P("@nv", maNV));
        }, "Đã đặt lại mật khẩu.");
    }
}
