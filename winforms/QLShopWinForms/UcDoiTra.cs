using System.Data;
using System.Drawing;
using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Thu ngân: lập phiếu đổi hoặc trả qua sp_DoiTraHang.</summary>
public sealed class UcDoiTra : UserControl
{
    private readonly NguoiDung _nd;
    private readonly DataTable _dong = new();
    private readonly DataGridView _luoi = UiHelper.LuoiDoc();
    private readonly TextBox _txtMaHD = new() { Width = 90 };
    private readonly ComboBox _cboLoai = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 90 };
    private readonly TextBox _txtLyDo = new() { Width = 220 };
    private readonly TextBox _txtMaBTTra = new() { Width = 90 };
    private readonly NumericUpDown _nudSL = new() { Minimum = 1, Maximum = 1000, Value = 1, Width = 70 };
    private readonly TextBox _txtMaBTDoi = new() { Width = 90 };

    public UcDoiTra(NguoiDung nd)
    {
        _nd = nd;

        _dong.Columns.Add("MaBT", typeof(int));
        _dong.Columns.Add("SoLuong", typeof(int));
        _dong.Columns.Add("MaBTDoi", typeof(int)); // null với phiếu TRA
        _luoi.DataSource = _dong;

        _cboLoai.Items.AddRange(new object[] { "DOI", "TRA" });
        _cboLoai.SelectedIndex = 0;

        var dau = UiHelper.Hang();
        dau.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Mã hóa đơn gốc:"), _txtMaHD,
            UiHelper.Nhan("Loại phiếu:"), _cboLoai,
            UiHelper.Nhan("Lý do:"), _txtLyDo,
        });

        var them = UiHelper.Hang();
        them.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Mã biến thể trả:"), _txtMaBTTra,
            UiHelper.Nhan("SL:"), _nudSL,
            UiHelper.Nhan("Mã biến thể đổi sang (phiếu DOI):"), _txtMaBTDoi,
            UiHelper.Nut("Thêm dòng", (_, _) => UiHelper.Thu(this, ThemDong)),
        });

        var duoi = new FlowLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true, Padding = new Padding(8) };
        duoi.Controls.AddRange(new Control[]
        {
            UiHelper.Nut("Xóa dòng đang chọn", (_, _) => XoaDong()),
            UiHelper.Nut("Lập phiếu", (_, _) => UiHelper.Thu(this, LapPhieu)),
        });

        Controls.Add(_luoi);
        Controls.Add(duoi);
        Controls.Add(them);
        Controls.Add(dau);
    }

    private void ThemDong()
    {
        if (!int.TryParse(_txtMaBTTra.Text.Trim(), out var maTra) || maTra <= 0)
        {
            UiHelper.CanhBao(this, "Nhập mã biến thể trả (số nguyên dương).");
            return;
        }

        int? maDoi = null;
        if (_txtMaBTDoi.Text.Trim().Length > 0)
        {
            if (!int.TryParse(_txtMaBTDoi.Text.Trim(), out var md) || md <= 0)
            {
                UiHelper.CanhBao(this, "Mã biến thể đổi sang phải là số nguyên dương.");
                return;
            }
            maDoi = md;
        }

        var loai = _cboLoai.SelectedItem?.ToString();
        if (loai == "DOI" && maDoi is null)
        {
            UiHelper.CanhBao(this, "Phiếu đổi cần mã biến thể đổi sang.");
            return;
        }
        if (loai == "TRA") maDoi = null;

        object mdo = maDoi.HasValue ? maDoi.Value : DBNull.Value;
        _dong.Rows.Add(maTra, (int)_nudSL.Value, mdo);
        _txtMaBTTra.Clear();
        _txtMaBTDoi.Clear();
        _nudSL.Value = 1;
    }

    private void XoaDong()
    {
        if (_luoi.CurrentRow?.DataBoundItem is not DataRowView drv) return;
        _dong.Rows.Remove(drv.Row);
    }

    private void LapPhieu()
    {
        if (!int.TryParse(_txtMaHD.Text.Trim(), out var maHD) || maHD <= 0)
        {
            UiHelper.CanhBao(this, "Nhập mã hóa đơn gốc (số nguyên dương).");
            return;
        }
        if (_dong.Rows.Count == 0)
        {
            UiHelper.CanhBao(this, "Chưa có dòng hàng nào trong phiếu.");
            return;
        }

        var loai = _cboLoai.SelectedItem?.ToString() ?? "TRA";
        var lyDo = string.IsNullOrWhiteSpace(_txtLyDo.Text) ? null : _txtLyDo.Text.Trim();

        using var cn = Db.Mo();
        using var cmd = new SqlCommand("dbo.sp_DoiTraHang", cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.Add(Db.P("@MaHD", maHD));
        cmd.Parameters.Add(Db.P("@MaNV", _nd.MaNV));
        cmd.Parameters.Add(Db.P("@LoaiPhieu", loai));
        cmd.Parameters.Add(new SqlParameter("@DanhSach", SqlDbType.Structured) { TypeName = "dbo.KieuDanhSachDoiTra", Value = _dong.Copy() });
        cmd.Parameters.Add(Db.P("@LyDo", lyDo));
        var maPDTOut = new SqlParameter("@MaPDT", SqlDbType.Int) { Direction = ParameterDirection.Output };
        cmd.Parameters.Add(maPDTOut);

        cmd.ExecuteNonQuery();

        UiHelper.ThongBao(this, $"Đã lập phiếu {loai} mã #{maPDTOut.Value}.");
        _dong.Clear();
        _txtLyDo.Clear();
    }
}
