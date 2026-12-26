using System.Drawing;
using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Thu ngân: đăng ký thành viên mới qua sp_ThemKhachHang.</summary>
public sealed class UcThemKhach : UserControl
{
    private readonly TextBox _txtHoTen = new() { Width = 300 };
    private readonly TextBox _txtSdt = new() { Width = 300 };
    private readonly TextBox _txtEmail = new() { Width = 300 };
    private readonly DateTimePicker _dtpNgaySinh = new() { Format = DateTimePickerFormat.Short, ShowCheckBox = true, Checked = false, Width = 300 };
    private readonly ComboBox _cboGioiTinh = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 300 };
    private readonly TextBox _txtDiaChi = new() { Width = 300 };

    public UcThemKhach()
    {
        _cboGioiTinh.Items.AddRange(new object[] { "", "Nam", "Nữ" });
        _cboGioiTinh.SelectedIndex = 0;

        var bang = new TableLayoutPanel
        {
            Dock = DockStyle.Top,
            AutoSize = true,
            ColumnCount = 2,
            Padding = new Padding(16),
        };
        bang.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        bang.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 300));

        void Dong(string nhan, Control dk)
        {
            bang.Controls.Add(new Label { Text = nhan, AutoSize = true, Anchor = AnchorStyles.Left, Margin = new Padding(0, 8, 12, 0) });
            bang.Controls.Add(dk);
        }

        Dong("Họ tên *", _txtHoTen);
        Dong("Số điện thoại * (10-11 số)", _txtSdt);
        Dong("Email", _txtEmail);
        Dong("Ngày sinh (bỏ tích = không nhập)", _dtpNgaySinh);
        Dong("Giới tính", _cboGioiTinh);
        Dong("Địa chỉ", _txtDiaChi);

        var nut = new FlowLayoutPanel { Dock = DockStyle.Top, AutoSize = true, Padding = new Padding(16, 0, 16, 0) };
        nut.Controls.Add(UiHelper.Nut("Thêm khách hàng", (_, _) => UiHelper.Thu(this, ThemKhach)));

        Controls.Add(nut);
        Controls.Add(bang);
    }

    private void ThemKhach()
    {
        using var cn = Db.Mo();
        using var cmd = new SqlCommand("dbo.sp_ThemKhachHang", cn) { CommandType = System.Data.CommandType.StoredProcedure };
        cmd.Parameters.Add(Db.P("@HoTen", _txtHoTen.Text.Trim()));
        cmd.Parameters.Add(Db.P("@SoDienThoai", _txtSdt.Text.Trim()));
        cmd.Parameters.Add(Db.P("@Email", string.IsNullOrWhiteSpace(_txtEmail.Text) ? null : _txtEmail.Text.Trim()));
        cmd.Parameters.Add(Db.P("@NgaySinh", _dtpNgaySinh.Checked ? _dtpNgaySinh.Value.Date : null));
        cmd.Parameters.Add(Db.P("@GioiTinh", _cboGioiTinh.SelectedIndex > 0 ? _cboGioiTinh.SelectedItem?.ToString() : null));
        cmd.Parameters.Add(Db.P("@DiaChi", string.IsNullOrWhiteSpace(_txtDiaChi.Text) ? null : _txtDiaChi.Text.Trim()));
        var maKHOut = new SqlParameter("@MaKH", System.Data.SqlDbType.Int) { Direction = System.Data.ParameterDirection.Output };
        cmd.Parameters.Add(maKHOut);

        cmd.ExecuteNonQuery();

        UiHelper.ThongBao(this, $"Đã thêm khách hàng, mã #{maKHOut.Value}.");
        _txtHoTen.Clear();
        _txtSdt.Clear();
        _txtEmail.Clear();
        _txtDiaChi.Clear();
        _dtpNgaySinh.Checked = false;
        _cboGioiTinh.SelectedIndex = 0;
    }
}
