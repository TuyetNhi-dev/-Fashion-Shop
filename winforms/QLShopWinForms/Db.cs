using System.Configuration;
using System.Data;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Truy cập CSDL. Mọi giá trị đưa vào câu lệnh đều đi qua tham số (chống SQL injection).</summary>
public static class Db
{
    public static string ChuoiKetNoi =>
        ConfigurationManager.ConnectionStrings["QLShop"]?.ConnectionString
        ?? throw new InvalidOperationException("Thiếu chuỗi kết nối \"QLShop\" trong App.config.");

    public static SqlConnection Mo()
    {
        var cn = new SqlConnection(ChuoiKetNoi);
        cn.Open();
        return cn;
    }

    /// <summary>Tham số đơn; giá trị null được đổi thành DBNull.</summary>
    public static SqlParameter P(string ten, object? giaTri) => new(ten, giaTri ?? DBNull.Value);

    public static DataTable Bang(string sql, params SqlParameter[] ps)
    {
        using var cn = Mo();
        using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.AddRange(ps);
        var dt = new DataTable();
        using var da = new SqlDataAdapter(cmd);
        da.Fill(dt);
        return dt;
    }

    public static object? GiaTriDon(string sql, params SqlParameter[] ps)
    {
        using var cn = Mo();
        using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.AddRange(ps);
        var v = cmd.ExecuteScalar();
        return v is DBNull ? null : v;
    }

    public static int Lenh(string sql, params SqlParameter[] ps)
    {
        using var cn = Mo();
        using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.AddRange(ps);
        return cmd.ExecuteNonQuery();
    }
}
