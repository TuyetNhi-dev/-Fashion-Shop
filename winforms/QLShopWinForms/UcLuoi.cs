using System.Data;
using Microsoft.Data.SqlClient;
using System.Windows.Forms;

namespace QLShopWinForms;

/// <summary>Kiểu ô nhập của một cột.</summary>
public enum LoaiTruong { Chu, So, Ngay, NgayCuoi, Dung, DanhSach, MatKhau }

/// <summary>
/// Một cột nhập liệu. Cot phải trùng tên cột của bảng và có trong câu SELECT (để điền sẵn khi sửa).
/// SqlNguon: câu SELECT trả hai cột GiaTri, Hien. LuaChon: danh sách cố định.
/// </summary>
public sealed record Truong(string Cot, string Nhan, LoaiTruong Loai, bool BatBuoc = false, string? SqlNguon = null, string[]? LuaChon = null);

/// <summary>
/// Lưới danh sách một bảng, có Thêm và Sửa theo danh sách Truong.
/// Không xóa cứng: dùng cột TrangThai để ngừng bán / nghỉ việc.
/// </summary>
public class UcLuoi : UserControl
{
    private readonly string _tieuDe, _sql, _bang, _khoa;
    protected readonly Truong[] _truong;
    protected readonly ToolStrip _thanh = new() { GripStyle = ToolStripGripStyle.Hidden, Dock = DockStyle.Top };
    protected readonly DataGridView _luoi = UiHelper.LuoiDoc();

    protected DataRowView? DongDangChon => _luoi.CurrentRow?.DataBoundItem as DataRowView;

    public UcLuoi(string tieuDe, string sql, string bang, string khoa, Truong[] truong, bool choThem = true, bool choSua = true)
    {
        _tieuDe = tieuDe;
        _sql = sql;
        _bang = bang;
        _khoa = khoa;
        _truong = truong;

        var lamMoi = new ToolStripButton("Làm mới");
        lamMoi.Click += (_, _) => TaiLai();
        _thanh.Items.Add(lamMoi);
        if (choThem) ThemNut("Thêm mới", (_, _) => UiHelper.Thu(this, ThemMoi));
        if (choSua) ThemNut("Sửa dòng đang chọn", (_, _) => UiHelper.Thu(this, SuaDong));

        Controls.Add(_luoi);
        Controls.Add(_thanh);
        Load += (_, _) => TaiLai();
    }

    protected void ThemNut(string chu, EventHandler xuLy)
    {
        var b = new ToolStripButton(chu);
        b.Click += xuLy;
        _thanh.Items.Add(b);
    }

    protected void TaiLai()
    {
        try { _luoi.DataSource = Db.Bang(_sql); }
        catch (Exception ex) { UiHelper.Loi(this, "Không tải được dữ liệu:\n" + ex.Message); }
    }

    /// <summary>Chạy thao tác ghi, rồi báo kết quả và tải lại lưới.</summary>
    protected void Chay(Action hanhDong, string thongBaoThanhCong)
    {
        try
        {
            hanhDong();
            UiHelper.ThongBao(this, thongBaoThanhCong);
            TaiLai();
        }
        catch (Exception ex)
        {
            UiHelper.Loi(this, ex.Message);
        }
    }

    protected static SqlParameter[] ThamSo(IEnumerable<Truong> truong, IReadOnlyDictionary<string, object?> gt) =>
        truong.Select(t => Db.P("@" + t.Cot, gt.GetValueOrDefault(t.Cot))).ToArray();

    protected virtual void ThemMoi()
    {
        using var f = new FormNhapLieu("Thêm " + _tieuDe.ToLowerInvariant(), _truong, null);
        if (f.ShowDialog(this) != DialogResult.OK) return;

        var gt = f.GiaTri;
        var cot = _truong.Select(t => t.Cot).ToArray();
        var sql = $"INSERT INTO {_bang} ({string.Join(", ", cot)}) VALUES ({string.Join(", ", cot.Select(c => "@" + c))});";
        Chay(() => Db.Lenh(sql, ThamSo(_truong, gt)), "Đã thêm.");
    }

    private void SuaDong()
    {
        var dong = DongDangChon;
        if (dong is null)
        {
            UiHelper.CanhBao(this, "Chọn một dòng để sửa.");
            return;
        }

        var ban = new Dictionary<string, object?>();
        foreach (var t in _truong)
            if (dong.Row.Table.Columns.Contains(t.Cot)) ban[t.Cot] = dong.Row[t.Cot];

        using var f = new FormNhapLieu("Sửa " + _tieuDe.ToLowerInvariant(), _truong, ban);
        if (f.ShowDialog(this) != DialogResult.OK) return;

        var gt = f.GiaTri;
        var set = string.Join(", ", _truong.Select(t => $"{t.Cot} = @{t.Cot}"));
        var sql = $"UPDATE {_bang} SET {set} WHERE {_khoa} = @__khoa;";
        var ps = ThamSo(_truong, gt).Append(Db.P("@__khoa", dong.Row[_khoa])).ToArray();
        Chay(() => Db.Lenh(sql, ps), "Đã lưu.");
    }
}
