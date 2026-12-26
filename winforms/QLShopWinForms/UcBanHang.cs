using System.Data;
using System.Drawing;
using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Thu ngân: lập hóa đơn tại quầy qua sp_BanHang.</summary>
public sealed class UcBanHang : UserControl
{
    private readonly NguoiDung _nd;
    private readonly DataTable _gio = new();
    private readonly DataGridView _luoi = UiHelper.LuoiDoc();
    private readonly TextBox _txtMaBT = new() { Width = 90 };
    private readonly NumericUpDown _nudSL = new() { Minimum = 1, Maximum = 1000, Value = 1, Width = 70 };
    private readonly TextBox _txtSdt = new() { Width = 130 };
    private readonly Label _lblKhach = new() { Text = "Khách lẻ", AutoSize = true, Margin = new Padding(0, 8, 0, 0) };
    private readonly TextBox _txtMaCode = new() { Width = 110 };
    private readonly NumericUpDown _nudDiem = new() { Minimum = 0, Maximum = 1000000, Width = 80 };
    private readonly ComboBox _cboPT = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 140 };
    private readonly TextBox _txtMaGD = new() { Width = 130 };
    private readonly Label _lblTong = new() { AutoSize = true, Font = new Font("Segoe UI", 12, FontStyle.Bold), Margin = new Padding(0, 6, 12, 0) };
    private int? _maKH;

    public UcBanHang(NguoiDung nd)
    {
        _nd = nd;

        _gio.Columns.Add("MaBT", typeof(int));
        _gio.Columns.Add("SKU", typeof(string));
        _gio.Columns.Add("TenSP", typeof(string));
        _gio.Columns.Add("GiaBan", typeof(decimal));
        _gio.Columns.Add("SoLuong", typeof(int));
        _gio.Columns.Add("ThanhTien", typeof(decimal), "GiaBan * SoLuong");
        _luoi.DataSource = _gio;

        _cboPT.Items.AddRange(new object[] { "TIENMAT", "THE", "CHUYENKHOAN", "VIDIENTU" });
        _cboPT.SelectedIndex = 0;

        var nhap = UiHelper.Hang();
        nhap.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Mã biến thể:"), _txtMaBT,
            UiHelper.Nhan("SL:"), _nudSL,
            UiHelper.Nut("Thêm vào đơn", (_, _) => UiHelper.Thu(this, ThemVaoGio)),
            UiHelper.Nhan("   SĐT thành viên:"), _txtSdt,
            UiHelper.Nut("Tìm", (_, _) => UiHelper.Thu(this, TimKhach)),
            _lblKhach,
        });

        var thanhToan = UiHelper.Hang();
        thanhToan.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Mã khuyến mãi:"), _txtMaCode,
            UiHelper.Nhan("Điểm dùng:"), _nudDiem,
            UiHelper.Nhan("Hình thức:"), _cboPT,
            UiHelper.Nhan("Mã giao dịch:"), _txtMaGD,
        });

        var duoi = new FlowLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true, Padding = new Padding(8) };
        duoi.Controls.AddRange(new Control[]
        {
            _lblTong,
            UiHelper.Nut("Xóa dòng đang chọn", (_, _) => XoaDong()),
            UiHelper.Nut("Bỏ đơn", (_, _) => BoDon()),
            UiHelper.Nut("Thanh toán", (_, _) => UiHelper.Thu(this, ThanhToan)),
        });

        Controls.Add(_luoi);
        Controls.Add(duoi);
        Controls.Add(thanhToan);
        Controls.Add(nhap);
        CapNhatTong();
    }

    private void ThemVaoGio()
    {
        if (!int.TryParse(_txtMaBT.Text.Trim(), out var maBT) || maBT <= 0)
        {
            UiHelper.CanhBao(this, "Nhập mã biến thể (số nguyên dương).");
            return;
        }

        var dt = Db.Bang("SELECT MaBT, SKU, TenSP, GiaBan, DangKinhDoanh FROM dbo.vw_TonKho WHERE MaBT = @id", Db.P("@id", maBT));
        if (dt.Rows.Count == 0)
        {
            UiHelper.CanhBao(this, $"Không có biến thể mã {maBT}.");
            return;
        }

        var r = dt.Rows[0];
        if (!(bool)r["DangKinhDoanh"])
        {
            UiHelper.CanhBao(this, "Biến thể này đang ngừng bán.");
            return;
        }

        var sl = (int)_nudSL.Value;
        var co = _gio.Select("MaBT = " + maBT);
        if (co.Length > 0) co[0]["SoLuong"] = (int)co[0]["SoLuong"] + sl;
        else _gio.Rows.Add(maBT, r["SKU"], r["TenSP"], r["GiaBan"], sl);

        _txtMaBT.Clear();
        _nudSL.Value = 1;
        CapNhatTong();
    }

    private void TimKhach()
    {
        var sdt = _txtSdt.Text.Trim();
        _maKH = null;
        if (sdt.Length == 0)
        {
            _lblKhach.Text = "Khách lẻ";
            return;
        }

        var dt = Db.Bang("""
            SELECT kh.MaKH, kh.HoTen, kh.DiemTichLuy, hv.TenHang
            FROM dbo.KhachHang AS kh
            JOIN dbo.HangThanhVien AS hv ON hv.MaHang = kh.MaHang
            WHERE kh.SoDienThoai = @sdt
            """, Db.P("@sdt", sdt));

        if (dt.Rows.Count == 0)
        {
            _lblKhach.Text = "Không có thành viên với SĐT này: bán cho khách lẻ";
            return;
        }

        var r = dt.Rows[0];
        _maKH = (int)r["MaKH"];
        _lblKhach.Text = $"{r["HoTen"]} - {r["TenHang"]} - {r["DiemTichLuy"]} điểm";
    }

    private void XoaDong()
    {
        if (_luoi.CurrentRow?.DataBoundItem is not DataRowView drv) return;
        _gio.Rows.Remove(drv.Row);
        CapNhatTong();
    }

    private void BoDon()
    {
        _gio.Clear();
        _maKH = null;
        _lblKhach.Text = "Khách lẻ";
        _txtSdt.Clear();
        _txtMaCode.Clear();
        _nudDiem.Value = 0;
        _txtMaGD.Clear();
        CapNhatTong();
    }

    private void CapNhatTong()
    {
        var tong = _gio.AsEnumerable().Sum(r => r.Field<decimal>("ThanhTien"));
        _lblTong.Text = $"Tạm tính: {tong:N0} đ (CSDL tính lại khi thanh toán)";
    }

    private void ThanhToan()
    {
        if (_gio.Rows.Count == 0)
        {
            UiHelper.CanhBao(this, "Chưa có sản phẩm trong đơn.");
            return;
        }

        var pt = _cboPT.SelectedItem?.ToString() ?? "TIENMAT";
        var maGD = _txtMaGD.Text.Trim();
        if (pt != "TIENMAT" && maGD.Length == 0)
        {
            UiHelper.CanhBao(this, "Thanh toán không bằng tiền mặt cần nhập mã giao dịch.");
            return;
        }

        var ds = new DataTable();
        ds.Columns.Add("MaBT", typeof(int));
        ds.Columns.Add("SoLuong", typeof(int));
        foreach (DataRow r in _gio.Rows) ds.Rows.Add(r["MaBT"], r["SoLuong"]);

        using var cn = Db.Mo();
        using var cmd = new SqlCommand("dbo.sp_BanHang", cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.Add(Db.P("@MaNV", _nd.MaNV));
        cmd.Parameters.Add(Db.P("@MaKH", _maKH));
        cmd.Parameters.Add(new SqlParameter("@DanhSach", SqlDbType.Structured) { TypeName = "dbo.KieuDanhSachHang", Value = ds });
        cmd.Parameters.Add(Db.P("@MaCode", string.IsNullOrWhiteSpace(_txtMaCode.Text) ? null : _txtMaCode.Text.Trim()));
        cmd.Parameters.Add(Db.P("@DiemSuDung", (int)_nudDiem.Value));
        cmd.Parameters.Add(Db.P("@KenhBan", "TAIQUAY"));
        cmd.Parameters.Add(Db.P("@PhuongThuc", pt));
        cmd.Parameters.Add(Db.P("@MaGiaoDich", pt == "TIENMAT" ? null : maGD));
        var maHDOut = new SqlParameter("@MaHD", SqlDbType.Int) { Direction = ParameterDirection.Output };
        cmd.Parameters.Add(maHDOut);

        cmd.ExecuteNonQuery();

        var maHD = (int)maHDOut.Value;
        var thanhTien = Db.GiaTriDon("SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = @id", Db.P("@id", maHD));
        UiHelper.ThongBao(this, $"Đã lập hóa đơn #{maHD}. Thành tiền: {Convert.ToDecimal(thanhTien):N0} đ");
        BoDon();
    }
}
