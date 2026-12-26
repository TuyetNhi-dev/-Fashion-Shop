using System.Data;
using System.Drawing;
using System.Globalization;
using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Thủ kho: lập phiếu nhập hàng qua sp_NhapHang.</summary>
public sealed class UcNhapHang : UserControl
{
    private readonly NguoiDung _nd;
    private readonly DataTable _dong = new();
    private readonly DataGridView _luoi = UiHelper.LuoiDoc();
    private readonly ComboBox _cboNCC = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 260, DisplayMember = "Hien", ValueMember = "GiaTri" };
    private readonly TextBox _txtGhiChu = new() { Width = 200 };
    private readonly TextBox _txtMaBT = new() { Width = 90 };
    private readonly NumericUpDown _nudSL = new() { Minimum = 1, Maximum = 100000, Value = 1, Width = 80 };
    private readonly TextBox _txtDonGia = new() { Width = 110 };
    private readonly Label _lblTong = new() { AutoSize = true, Font = new Font("Segoe UI", 12, FontStyle.Bold), Margin = new Padding(0, 6, 12, 0) };

    public UcNhapHang(NguoiDung nd)
    {
        _nd = nd;

        _dong.Columns.Add("MaBT", typeof(int));
        _dong.Columns.Add("SKU", typeof(string));
        _dong.Columns.Add("TenSP", typeof(string));
        _dong.Columns.Add("SoLuong", typeof(int));
        _dong.Columns.Add("DonGiaNhap", typeof(decimal));
        _dong.Columns.Add("ThanhTien", typeof(decimal), "SoLuong * DonGiaNhap");
        _luoi.DataSource = _dong;

        var dau = UiHelper.Hang();
        dau.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Nhà cung cấp:"), _cboNCC,
            UiHelper.Nhan("Ghi chú:"), _txtGhiChu,
        });

        var them = UiHelper.Hang();
        them.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Mã biến thể:"), _txtMaBT,
            UiHelper.Nhan("SL nhập:"), _nudSL,
            UiHelper.Nhan("Giá nhập (đ):"), _txtDonGia,
            UiHelper.Nut("Thêm dòng", (_, _) => UiHelper.Thu(this, ThemDong)),
        });

        var duoi = new FlowLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true, Padding = new Padding(8) };
        duoi.Controls.AddRange(new Control[]
        {
            _lblTong,
            UiHelper.Nut("Xóa dòng đang chọn", (_, _) => XoaDong()),
            UiHelper.Nut("Lập phiếu nhập", (_, _) => UiHelper.Thu(this, LapPhieu)),
        });

        Controls.Add(_luoi);
        Controls.Add(duoi);
        Controls.Add(them);
        Controls.Add(dau);

        Load += (_, _) => UiHelper.Thu(this, TaiNhaCungCap);
    }

    private void TaiNhaCungCap()
    {
        _cboNCC.DataSource = Db.Bang("SELECT MaNCC AS GiaTri, TenNCC AS Hien FROM dbo.NhaCungCap ORDER BY TenNCC");
    }

    private void ThemDong()
    {
        if (!int.TryParse(_txtMaBT.Text.Trim(), out var maBT) || maBT <= 0)
        {
            UiHelper.CanhBao(this, "Nhập mã biến thể (số nguyên dương).");
            return;
        }
        if (!decimal.TryParse(_txtDonGia.Text.Trim(), NumberStyles.Number, CultureInfo.CurrentCulture, out var gia) || gia <= 0)
        {
            UiHelper.CanhBao(this, "Nhập giá nhập (số lớn hơn 0).");
            return;
        }
        if (_dong.Select("MaBT = " + maBT).Length > 0)
        {
            UiHelper.CanhBao(this, "Biến thể này đã có trong phiếu. Xóa dòng cũ nếu muốn nhập lại.");
            return;
        }

        var dt = Db.Bang("SELECT SKU, TenSP FROM dbo.vw_TonKho WHERE MaBT = @id", Db.P("@id", maBT));
        if (dt.Rows.Count == 0)
        {
            UiHelper.CanhBao(this, $"Không có biến thể mã {maBT}.");
            return;
        }

        _dong.Rows.Add(maBT, dt.Rows[0]["SKU"], dt.Rows[0]["TenSP"], (int)_nudSL.Value, gia);
        _txtMaBT.Clear();
        _txtDonGia.Clear();
        _nudSL.Value = 1;
        CapNhatTong();
    }

    private void XoaDong()
    {
        if (_luoi.CurrentRow?.DataBoundItem is not DataRowView drv) return;
        _dong.Rows.Remove(drv.Row);
        CapNhatTong();
    }

    private void CapNhatTong()
    {
        var tong = _dong.AsEnumerable().Sum(r => r.Field<decimal>("ThanhTien"));
        _lblTong.Text = $"Tổng tiền nhập: {tong:N0} đ";
    }

    private void LapPhieu()
    {
        if (_cboNCC.SelectedValue is null or DBNull)
        {
            UiHelper.CanhBao(this, "Chọn nhà cung cấp.");
            return;
        }
        if (_dong.Rows.Count == 0)
        {
            UiHelper.CanhBao(this, "Chưa có dòng hàng nhập.");
            return;
        }

        // Chỉ ba cột theo kiểu KieuDanhSachNhap: MaBT, SoLuong, DonGiaNhap.
        var ds = new DataTable();
        ds.Columns.Add("MaBT", typeof(int));
        ds.Columns.Add("SoLuong", typeof(int));
        ds.Columns.Add("DonGiaNhap", typeof(decimal));
        foreach (DataRow r in _dong.Rows) ds.Rows.Add(r["MaBT"], r["SoLuong"], r["DonGiaNhap"]);

        var ghiChu = string.IsNullOrWhiteSpace(_txtGhiChu.Text) ? null : _txtGhiChu.Text.Trim();

        using var cn = Db.Mo();
        using var cmd = new SqlCommand("dbo.sp_NhapHang", cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.Add(Db.P("@MaNCC", _cboNCC.SelectedValue));
        cmd.Parameters.Add(Db.P("@MaNV", _nd.MaNV));
        cmd.Parameters.Add(new SqlParameter("@DanhSach", SqlDbType.Structured) { TypeName = "dbo.KieuDanhSachNhap", Value = ds });
        cmd.Parameters.Add(Db.P("@GhiChu", ghiChu));
        var maPNOut = new SqlParameter("@MaPN", SqlDbType.Int) { Direction = ParameterDirection.Output };
        cmd.Parameters.Add(maPNOut);

        cmd.ExecuteNonQuery();

        UiHelper.ThongBao(this, $"Đã lập phiếu nhập #{maPNOut.Value}. Tồn kho đã được cộng.");
        _dong.Clear();
        _txtGhiChu.Clear();
        CapNhatTong();
    }
}
