/* =====================================================================
   Trang quản trị: JavaScript thuần, gọi REST API /api/admin (ApiQuanLy.cs).
   Mỗi mục chỉ hiện khi vai trò có quyền; server vẫn tự kiểm quyền ở mọi API.
   Mọi dữ liệu từ CSDL đều qua esc() trước khi chèn vào HTML (tên khách do người ngoài nhập).
   ===================================================================== */
'use strict';

// ---------- Tiện ích ----------
const $ = (s, el = document) => el.querySelector(s);
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const soVi = new Intl.NumberFormat('vi-VN');
const tien = v => v == null ? '' : soVi.format(v) + 'đ';
const so = v => v == null ? '' : soVi.format(v);
const ngay = v => v ? new Date(v).toLocaleString('vi-VN', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '';
const ngayNgan = v => v ? new Date(v).toLocaleDateString('vi-VN') : '';
const isoNgay = d => new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
const homNay = () => isoNgay(new Date());
const dauThang = () => { const d = new Date(); return isoNgay(new Date(d.getFullYear(), d.getMonth(), 1)); };
const nd = $('#noi-dung');
let toi = null;  // nhân viên đang đăng nhập: { hoTen, vaiTro, quyen[] }
const co = q => [q].flat().some(x => toi?.quyen.includes(x));  // một quyền, hoặc mảng = có một trong các quyền

async function api(method, url, body) {
    const r = await fetch('/api/admin' + url, {
        method,
        headers: body ? { 'Content-Type': 'application/json' } : {},
        body: body ? JSON.stringify(body) : undefined
    });
    if (r.status === 204) return null;
    const data = await r.json().catch(() => null);
    if (r.status === 401 && url !== '/toi') hienDangNhap();
    if (!r.ok) throw new Error(data?.loi ?? `Lỗi ${r.status}: dữ liệu gửi lên không hợp lệ.`);
    return data;
}

function thongBao(msg, loi = false) {
    const t = $('#toast');
    t.textContent = msg;
    t.className = 'toast' + (loi ? ' loi-t' : '');
    t.hidden = false;
    clearTimeout(thongBao.h);
    thongBao.h = setTimeout(() => t.hidden = true, loi ? 6000 : 3500);
}

/** Bảng HTML. cot: [tiêu đề, (dòng) => html đã escape, 'so' | 'nut' (tùy chọn)] */
function bang(dong, cot) {
    if (!dong?.length) return '<p class="trong">Không có dữ liệu.</p>';
    return `<div class="cuon"><table><thead><tr>${cot.map(([t, , k]) => `<th class="${k ?? ''}">${esc(t)}</th>`).join('')}</tr></thead>
        <tbody>${dong.map(d => `<tr>${cot.map(([, f, k]) => `<td class="${k ?? ''}">${f(d) ?? ''}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
}

const NHAN = {
    HOANTHANH: ['Hoàn thành', 'xanh'], DAHUY: ['Đã hủy', 'do'], HOPLE: ['Hợp lệ', 'xanh'],
    DANGKIEM: ['Đang kiểm', 'vang'], DACHOT: ['Đã chốt', 'xanh'],
    CHOXACNHAN: ['Chờ xác nhận', 'vang'], DAXACNHAN: ['Đã xác nhận', ''], DANGGIAO: ['Đang giao', 'vang'],
    DAGIAO: ['Đã giao', 'xanh'], GIAOTHATBAI: ['Giao thất bại', 'do'],
    TAIQUAY: ['Tại quầy', ''], ONLINE: ['Online', 'vang'], DOI: ['Đổi', ''], TRA: ['Trả', 'vang'], THU: ['Thu', 'xanh'], CHI: ['Chi', 'do'],
    'Còn hàng': ['Còn hàng', 'xanh'], 'Sắp hết': ['Sắp hết', 'vang'], 'Hết hàng': ['Hết hàng', 'do'], 'Ngừng bán': ['Ngừng bán', '']
};
const nhan = ma => { const [t, l] = NHAN[ma] ?? [ma, '']; return `<span class="nhan ${l}">${esc(t)}</span>`; };
const nut = (act, id, chu, lop = 'nut-phu nut-nho') => `<button type="button" class="${lop}" data-act="${act}" data-id="${esc(id)}">${esc(chu)}</button>`;
const theSo = (t, v) => `<div class="the"><p class="phu">${esc(t)}</p><p class="gt">${esc(v)}</p></div>`;
const tuyChon = (ds, gt, ten, chon) => ds.map(d => `<option value="${esc(d[gt])}" ${d[gt] == chon ? 'selected' : ''}>${esc(ten(d))}</option>`).join('');
const PT_BAN = [['TIENMAT', 'Tiền mặt'], ['THE', 'Thẻ'], ['CHUYENKHOAN', 'Chuyển khoản'], ['VIDIENTU', 'Ví điện tử']];

// ---------- Hộp thoại ----------
const ht = $('#hop-thoai');
$('#ht-dong').onclick = () => ht.close();
/** Mở hộp thoại; onOk(dữ liệu form) ném lỗi thì hiện lỗi và giữ hộp thoại. */
function hopThoai(tieuDe, html, onOk, { nutOk = 'Lưu', rong = false } = {}) {
    ht.className = rong ? 'rong' : '';
    $('#ht-tieude').textContent = tieuDe;
    $('#ht-than').innerHTML = html;
    $('#ht-loi').hidden = true;
    const ok = $('#ht-ok');
    ok.hidden = !onOk;
    ok.textContent = nutOk;
    $('#ht-form').onsubmit = async e => {
        e.preventDefault();
        if (!onOk) return ht.close();
        ok.disabled = true;
        try { await onOk(Object.fromEntries(new FormData(e.target))); ht.close(); }
        catch (err) { $('#ht-loi').textContent = err.message; $('#ht-loi').hidden = false; }
        finally { ok.disabled = false; }
    };
    ht.showModal();
}
const soHoacNull = v => v === '' || v == null ? null : Number(v);

// ---------- Đăng nhập: dùng trang /DangNhap chung của website ----------
function hienDangNhap() { location.href = '/DangNhap'; }

$('#nut-dangxuat').onclick = async () => { await api('POST', '/dangxuat'); location.href = '/'; };

$('#nut-doimk').onclick = () => hopThoai('Đổi mật khẩu', `
    <label>Mật khẩu hiện tại <input type="password" name="matKhauCu" required autocomplete="current-password" /></label>
    <label>Mật khẩu mới <input type="password" name="matKhauMoi" required minlength="8" maxlength="64" autocomplete="new-password" /></label>
    <small class="phu">8–64 ký tự, có chữ hoa, chữ thường, chữ số và ký tự đặc biệt.</small>
    <label>Nhập lại mật khẩu mới <input type="password" name="nhapLaiMatKhauMoi" required autocomplete="new-password" /></label>`,
    async f => { await api('POST', '/doimatkhau', f); thongBao('Đã đổi mật khẩu.'); }, { nutOk: 'Đổi mật khẩu' });

// ---------- Điều hướng ----------
const MUC = [
    ['tongquan', 'Tổng quan', 'BAOCAO', tongQuan],
    ['banhang', 'Bán hàng', 'BANHANG', banHang],
    ['hoadon', 'Hóa đơn', 'HOADON', hoaDon],
    ['doitra', 'Đổi trả', 'DOITRA', doiTra],
    ['khachhang', 'Khách hàng', 'KHACHHANG', khachHang],
    ['tonkho', 'Tồn kho', 'TONKHO', tonKho],
    ['danhmuc', 'Danh mục', 'DANHMUC', danhMuc],
    ['nhaphang', 'Nhập hàng', 'NHAPHANG', nhapHang],
    ['kiemke', 'Kiểm kê', 'KIEMKE', kiemKe],
    ['giaohang', 'Giao hàng', 'GIAOHANG', giaoHang],
    ['congno', 'Công nợ NCC', 'CONGNO', congNo],
    ['thuchi', 'Thu chi & quỹ', 'THUCHI', thuChi],
    ['khuyenmai', 'Khuyến mãi', 'KHUYENMAI', khuyenMai],
    ['ai', 'Dự báo & gợi ý (AI)', ['BAOCAO', 'NHAPHANG'], aiDuBao],
];

function vaoTrang() {
    $('#man-chinh').hidden = false;
    $('#toi-ten').textContent = toi.hoTen;
    $('#toi-vaitro').textContent = toi.vaiTro;
    $('#menu').innerHTML = MUC.filter(m => co(m[2])).map(([id, ten]) => `<a href="#${id}">${esc(ten)}</a>`).join('');
    moMuc();
}

async function moMuc() {
    if (!toi) return;
    const duocXem = MUC.filter(m => co(m[2]));
    const muc = duocXem.find(m => '#' + m[0] === location.hash) ?? duocXem[0];
    if (!muc) { nd.innerHTML = '<p class="trong">Vai trò của bạn chưa được cấp chức năng nào.</p>'; return; }
    for (const a of $('#menu').querySelectorAll('a'))
        a.hash === '#' + muc[0] ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current');
    nd.onclick = nd.onsubmit = nd.onchange = nd.oninput = null;
    nd.innerHTML = '<p class="trong">Đang tải…</p>';
    try { await muc[3](); } catch (err) { nd.innerHTML = `<p class="loi">${esc(err.message)}</p>`; }
    nd.focus();
}
window.addEventListener('hashchange', moMuc);

/** Gắn xử lý click cho các nút data-act trong nội dung. */
const khiBam = xuLy => nd.onclick = async e => {
    const b = e.target.closest('[data-act]');
    if (!b || !xuLy[b.dataset.act]) return;
    try { await xuLy[b.dataset.act](b.dataset.id, b); } catch (err) { thongBao(err.message, true); }
};
/** Gắn xử lý submit theo data-form. */
const khiGui = xuLy => nd.onsubmit = async e => {
    const f = e.target.dataset.form;
    if (!xuLy[f]) return;
    e.preventDefault();
    try { await xuLy[f](Object.fromEntries(new FormData(e.target)), e.target); } catch (err) { thongBao(err.message, true); }
};

// ===================== Tổng quan =====================
async function tongQuan() {
    const [tq, thang, top] = await Promise.all([
        api('GET', '/tongquan'), api('GET', '/baocao/thang'),
        api('GET', `/baocao/topsanpham?tu=${dauThang()}&den=${homNay()}&top=10`)]);
    const max = Math.max(1, ...thang.map(t => t.doanhThuThuan));
    nd.innerHTML = `<h1>Tổng quan</h1>
    <div class="so-lieu">
        ${theSo('Doanh thu hôm nay', tien(tq.doanhThuHomNay))}${theSo('Doanh thu tháng này', tien(tq.doanhThuThangNay))}
        ${theSo('Hóa đơn hôm nay', so(tq.soDonHomNay))}${theSo('Mẫu sắp hết hàng', so(tq.soMauSapHet))}
        ${theSo('Đơn giao chờ xác nhận', so(tq.donChoXacNhan))}${theSo('Công nợ nhà cung cấp', tien(tq.tongCongNoNCC))}
    </div>
    <div class="luoi-2">
        <section class="the"><h2>Doanh thu thuần theo tháng</h2>${bang(thang, [
            ['Tháng', t => `${t.thang}/${t.nam}`], ['Số HĐ', t => so(t.soHoaDon), 'so'],
            ['Doanh thu thuần', t => tien(t.doanhThuThuan), 'so'],
            ['', t => `<div class="thanh" style="width:${(t.doanhThuThuan / max * 100).toFixed(1)}%"></div>`]])}</section>
        <section class="the"><h2>Top bán chạy tháng này</h2>${bang(top, [
            ['Sản phẩm', t => esc(t.tenSP)], ['SL bán', t => so(t.soLuongBan), 'so'], ['Tiền hàng', t => tien(t.tienHangBan), 'so']])}</section>
    </div>
    <section class="the"><h2>Doanh thu theo ngày</h2>
        <form class="hang" data-form="dt">
            <label>Từ ngày <input type="date" name="tu" value="${dauThang()}" required /></label>
            <label>Đến ngày <input type="date" name="den" value="${homNay()}" required /></label>
            <button>Xem</button>
        </form><div id="dt-kq"></div></section>`;
    khiGui({
        dt: async f => {
            const ds = await api('GET', `/baocao/doanhthu?tu=${f.tu}&den=${f.den}`);
            $('#dt-kq').innerHTML = bang(ds, [
                ['Ngày', d => ngayNgan(d.ngay)], ['Số HĐ', d => so(d.soHoaDon), 'so'], ['Tiền hàng', d => tien(d.tongTienHang), 'so'],
                ['Giảm KM', d => tien(d.giamGiaKM), 'so'], ['Giảm hạng', d => tien(d.giamGiaTV), 'so'], ['Giảm điểm', d => tien(d.giamDiem), 'so'],
                ['Hoàn tiền', d => tien(d.tienHoan), 'so'], ['Doanh thu thuần', d => `<strong>${tien(d.doanhThuThuan)}</strong>`, 'so']]);
        }
    });
    nd.querySelector('[data-form="dt"]').requestSubmit();
}

// ===================== Dự báo & gợi ý (AI, file 22) =====================
async function aiDuBao() {
    const pt = v => v == null ? '' : soVi.format(Math.round(v * 10) / 10);
    nd.innerHTML = `<h1>Dự báo & gợi ý (AI)</h1>
    <section class="the"><h2>Dự báo số lượng bán và đề xuất nhập hàng</h2>
        <p class="phu">Hồi quy tuyến tính trên số lượng bán theo tháng của từng sản phẩm. Chọn một tháng đã qua để so dự báo với số bán thật (đánh giá mô hình).</p>
        <form class="hang" data-form="db">
            <label>Tháng dự báo <input type="month" name="thang" value="${homNay().slice(0, 7)}" required /></label>
            <label>Số tháng học <input type="number" name="soThang" value="6" min="2" max="36" required /></label>
            <label>Hệ số an toàn <input type="number" name="heSo" value="1.2" min="1" max="3" step="0.05" required /></label>
            <button>Dự báo</button>
        </form><div id="db-kq"></div></section>
    ${co('BAOCAO') ? `<section class="the"><h2>Luật “thường được mua cùng”</h2>
        <p class="phu">Học từ các hóa đơn gần nhất; website dùng lần huấn luyện mới nhất để gợi ý ở giỏ hàng.</p>
        <form class="hang" data-form="hl">
            <label>Số ngày dữ liệu <input type="number" name="soNgay" value="180" min="7" max="1095" required /></label>
            <label>Số HĐ tối thiểu của một luật <input type="number" name="soHDToiThieu" value="20" min="1" required /></label>
            <button>Huấn luyện lại</button>
        </form><div id="luat-kq"></div></section>` : ''}`;

    const veLuat = async () => {
        const { lan, luat } = await api('GET', '/ai/luat?top=20');
        $('#luat-kq').innerHTML = (lan ? `<p class="phu">Lần ${lan.maLan} lúc ${ngay(lan.ngayHuanLuyen)} · ${so(lan.soHoaDon)} hóa đơn từ ${ngayNgan(lan.tuNgay)} đến ${ngayNgan(lan.denNgay)} · luật có từ ${so(lan.soHDToiThieu)} HĐ</p>`
            : '<p class="phu">Chưa huấn luyện lần nào.</p>') + bang(luat, [
            ['Nếu mua', d => esc(d.tenSPA)], ['Thì thường mua', d => esc(d.tenSPB)], ['Số HĐ chung', d => so(d.soHDCung), 'so'],
            ['Độ tin cậy', d => pt(d.doTinCay * 100) + '%', 'so'], ['Lift', d => `<strong>${pt(d.doNang)}</strong>`, 'so']]);
    };
    khiGui({
        db: async f => {
            const ds = await api('GET', `/ai/dubao?thang=${f.thang}-01&soThang=${f.soThang}&heSo=${f.heSo}`);
            const coThucTe = ds.some(d => d.thucTe != null);
            const saiSo = ds.filter(d => d.thucTe > 0).map(d => Math.abs(d.duBao - d.thucTe) / d.thucTe * 100);
            $('#db-kq').innerHTML = (saiSo.length
                ? `<p>Sai số trung bình (MAPE): <strong>${pt(saiSo.reduce((a, b) => a + b, 0) / saiSo.length)}%</strong> trên ${saiSo.length} sản phẩm · tổng dự báo ${so(ds.reduce((a, d) => a + d.duBao, 0))}, thực tế ${so(ds.reduce((a, d) => a + (d.thucTe ?? 0), 0))}</p>`
                : '') + bang(ds, [
                ['Sản phẩm', d => esc(d.tenSP)], ['Danh mục', d => esc(d.tenDM)], ['Số tháng học', d => d.soThang, 'so'],
                ['TB/tháng', d => pt(d.trungBinhThang), 'so'], ['TB 3 tháng', d => pt(d.trungBinh3Thang), 'so'],
                ['Xu hướng/tháng', d => (d.xuHuongThang > 0 ? '+' : '') + pt(d.xuHuongThang), 'so'],
                ['Dự báo', d => `<strong>${so(d.duBao)}</strong>`, 'so'],
                ...(coThucTe ? [['Thực tế', d => so(d.thucTe), 'so'],
                    ['Sai số', d => d.thucTe > 0 ? pt(Math.abs(d.duBao - d.thucTe) / d.thucTe * 100) + '%' : '', 'so']] : []),
                ['Tồn', d => so(d.tonHienTai), 'so'],
                ['Đề xuất nhập', d => d.deXuatNhap > 0 ? `<strong style="color:var(--do)">${so(d.deXuatNhap)}</strong>` : '0', 'so']]);
        },
        hl: async f => {
            thongBao((await api('POST', '/ai/huanluyen', { soNgay: Number(f.soNgay), soHDToiThieu: Number(f.soHDToiThieu) })).thongBao);
            await veLuat();
        }
    });
    nd.querySelector('[data-form="db"]').requestSubmit();
    if (co('BAOCAO')) await veLuat();
}

// ===================== Bán hàng tại quầy =====================
async function banHang() {
    const gio = new Map();   // maBT -> { sp, sl }
    let ketQuaTim = new Map();
    let khach = null;
    nd.innerHTML = `<h1>Bán hàng tại quầy</h1>
    <div class="luoi-2">
        <div style="display:grid;gap:1.25rem">
            <section class="the"><h2>Tìm sản phẩm</h2>
                <form class="hang" data-form="tim"><label>Tên hoặc SKU <input name="q" placeholder="vd: Basic, SP001" autofocus /></label><button>Tìm</button></form>
                <div id="bh-tim"></div></section>
            <section class="the"><h2>Giỏ hàng</h2><div id="bh-gio"></div></section>
        </div>
        <section class="the"><h2>Thanh toán</h2>
            <form class="hang" data-form="khach"><label>SĐT khách thành viên <input name="q" inputmode="numeric" placeholder="bỏ trống = khách lẻ" /></label><button class="nut-phu">Tìm</button></form>
            <p id="bh-khach" class="phu">Khách lẻ (không tích điểm).</p>
            <form data-form="thanhtoan" style="display:grid;gap:.75rem">
                <label>Mã khuyến mãi <input name="maCode" maxlength="20" autocomplete="off" /></label>
                <label>Dùng điểm (1 điểm = 1.000đ) <input name="diemSuDung" type="number" min="0" value="0" /></label>
                <label>Phương thức <select name="phuongThuc">${PT_BAN.map(([m, t]) => `<option value="${m}">${t}</option>`).join('')}</select></label>
                <label>Mã giao dịch POS <input name="maGiaoDich" maxlength="50" placeholder="thẻ/chuyển khoản; bỏ trống = tự sinh" /></label>
                <p>Tạm tính: <strong id="bh-tong">0đ</strong></p>
                <p class="phu">Giảm KM, giảm hạng và điểm do CSDL tính khi lập hóa đơn.</p>
                <button id="bh-nut">Lập hóa đơn</button>
            </form>
            <div id="bh-kq"></div>
        </section>
    </div>`;

    const veGio = () => {
        const ds = [...gio.values()];
        $('#bh-gio').innerHTML = ds.length ? bang(ds, [
            ['SKU', g => esc(g.sp.sku)], ['Sản phẩm', g => `${esc(g.sp.tenSP)}<br><span class="phu">${esc(g.sp.tenMau)} · ${esc(g.sp.tenKichCo)}</span>`],
            ['Đơn giá', g => tien(g.sp.giaHienTai ?? g.sp.giaBan), 'so'],
            ['SL', g => `<input type="number" min="1" max="${g.sp.soLuongTon}" value="${g.sl}" data-sl="${g.sp.maBT}" style="width:4.5rem" aria-label="Số lượng" />`],
            ['Thành tiền', g => tien((g.sp.giaHienTai ?? g.sp.giaBan) * g.sl), 'so'], ['', g => nut('bo', g.sp.maBT, 'Bỏ'), 'nut']])
            : '<p class="trong">Chưa có món nào.</p>';
        $('#bh-tong').textContent = tien(ds.reduce((s, g) => s + (g.sp.giaHienTai ?? g.sp.giaBan) * g.sl, 0));
    };
    veGio();

    nd.onchange = e => {
        const id = e.target.dataset.sl;
        if (!id) return;
        const g = gio.get(Number(id));
        g.sl = Math.max(1, Number(e.target.value) || 1);
        veGio();
    };
    khiBam({
        them: id => {
            const sp = ketQuaTim.get(Number(id));
            const g = gio.get(sp.maBT);
            if (g) g.sl++; else gio.set(sp.maBT, { sp, sl: 1 });
            veGio();
        },
        bo: id => { gio.delete(Number(id)); veGio(); }
    });
    khiGui({
        tim: async f => {
            const ds = (await api('GET', `/tonkho?q=${encodeURIComponent(f.q)}`)).filter(d => d.dangKinhDoanh);
            ketQuaTim = new Map(ds.map(d => [d.maBT, d]));
            $('#bh-tim').innerHTML = bang(ds, [
                ['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
                ['Giá', d => d.giaHienTai < d.giaBan ? `<strong style="color:var(--do)">${tien(d.giaHienTai)}</strong>` : tien(d.giaBan), 'so'],
                ['Tồn', d => so(d.soLuongTon), 'so'], ['', d => d.soLuongTon > 0 ? nut('them', d.maBT, 'Thêm') : nhan('Hết hàng'), 'nut']]);
        },
        khach: async f => {
            khach = null;
            const q = f.q.trim();
            if (q) {
                if (!co('KHACHHANG')) throw new Error('Vai trò không có quyền tra khách hàng.');
                khach = (await api('GET', `/khachhang?q=${encodeURIComponent(q)}`)).find(k => k.soDienThoai === q) ?? null;
                if (!khach) throw new Error('Không có thành viên với số điện thoại này.');
            }
            $('#bh-khach').innerHTML = khach
                ? `<strong>${esc(khach.hoTen)}</strong> · hạng ${esc(khach.tenHang)} (giảm ${khach.tyLeGiam}%) · <strong>${so(khach.diemTichLuy)}</strong> điểm`
                : 'Khách lẻ (không tích điểm).';
        },
        thanhtoan: async f => {
            if (!gio.size) throw new Error('Giỏ hàng đang trống.');
            const hd = await api('POST', '/banhang', {
                maKH: khach?.maKH ?? null, danhSach: [...gio.values()].map(g => ({ maBT: g.sp.maBT, soLuong: g.sl })),
                maCode: f.maCode || null, diemSuDung: Number(f.diemSuDung) || 0, phuongThuc: f.phuongThuc, maGiaoDich: f.maGiaoDich || null
            });
            $('#bh-kq').innerHTML = `<div class="the" style="background:var(--xanh-nhat)"><h2>Đã lập hóa đơn #${hd.maHD}</h2>
                <p>Tiền hàng ${tien(hd.tongTienHang)} · giảm KM ${tien(hd.giamGiaKM)} · giảm hạng ${tien(hd.giamGiaTV)} · điểm dùng ${so(hd.diemSuDung)}</p>
                <p>Khách trả: <strong>${tien(hd.thanhTien)}</strong> · tích được ${so(hd.diemTichDuoc)} điểm</p></div>`;
            gio.clear(); veGio();
            thongBao(`Đã lập hóa đơn #${hd.maHD}.`);
        }
    });
}

// ===================== Hóa đơn =====================
async function hoaDon() {
    nd.innerHTML = `<h1>Hóa đơn</h1>
    <form class="hang the" data-form="loc">
        <label>Từ ngày <input type="date" name="tu" /></label><label>Đến ngày <input type="date" name="den" /></label>
        <label>Kênh <select name="kenh"><option value="">Tất cả</option><option value="TAIQUAY">Tại quầy</option><option value="ONLINE">Online</option></select></label>
        <label>Mã HĐ hoặc SĐT <input name="q" /></label><button>Lọc</button>
    </form>
    <p class="phu">Hiện 200 hóa đơn mới nhất khớp bộ lọc.</p><div id="hd-ds"></div>`;
    khiGui({
        loc: async f => {
            const qs = new URLSearchParams(Object.entries(f).filter(([, v]) => v));
            const ds = await api('GET', `/hoadon?${qs}`);
            $('#hd-ds').innerHTML = bang(ds, [
                ['Mã', d => `#${d.maHD}`], ['Ngày lập', d => ngay(d.ngayLap)], ['Kênh', d => nhan(d.kenhBan)],
                ['Khách', d => d.tenKhachHang ? `${esc(d.tenKhachHang)}<br><span class="phu">${esc(d.soDienThoai)}</span>` : '<span class="phu">Khách lẻ</span>'],
                ['Thu ngân', d => esc(d.thuNgan ?? '—')], ['Thành tiền', d => tien(d.thanhTien), 'so'], ['', d => nhan(d.trangThai)],
                ['', d => nut('xem', d.maHD, 'Xem'), 'nut']]);
        }
    });
    khiBam({ xem: id => xemHoaDon(id, () => nd.querySelector('[data-form="loc"]').requestSubmit()) });
    nd.querySelector('[data-form="loc"]').requestSubmit();
}

async function xemHoaDon(maHD, sauKhiHuy) {
    const { dong, thanhToan } = await api('GET', `/hoadon/${maHD}`);
    const h = dong[0];
    const duocHuy = co('HUYHOADON') && h.trangThai === 'HOANTHANH';
    hopThoai(`Hóa đơn #${maHD}`, `
        <p>${ngay(h.ngayLap)} · ${nhan(h.kenhBan)} ${nhan(h.trangThai)}<br>
           Khách: ${esc(h.tenKhachHang ?? 'Khách lẻ')} ${esc(h.soDienThoaiKH ?? '')} · Thu ngân: ${esc(h.thuNgan ?? '—')}
           ${h.maCode ? ` · Mã KM: <strong>${esc(h.maCode)}</strong>` : ''}</p>
        ${bang(dong, [['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
            ['SL', d => so(d.soLuong), 'so'], ['Đơn giá', d => tien(d.donGia), 'so'], ['Thành tiền', d => tien(d.thanhTienDong), 'so']])}
        <p class="so">Tiền hàng ${tien(h.tongTienHang)} − KM ${tien(h.giamGiaKM)} − hạng ${tien(h.giamGiaTV)} − điểm ${so(h.diemSuDung)}
           = <strong>${tien(h.thanhTien)}</strong> · tích ${so(h.diemTichDuoc)} điểm</p>
        <h3>Thanh toán</h3>
        ${bang(thanhToan, [['Phương thức', t => esc(t.phuongThuc)], ['Số tiền', t => tien(t.soTien), 'so'], ['Mã GD', t => esc(t.maGiaoDich ?? '')],
            ['Lúc', t => ngay(t.ngayThanhToan)], ['', t => esc(t.trangThai)]])}`,
        duocHuy ? async () => {
            if (!confirm(`Hủy hóa đơn #${maHD}? Tồn kho, điểm và lượt khuyến mãi sẽ được hoàn lại.`)) return;
            const kq = await api('POST', `/hoadon/${maHD}/huy`);
            thongBao(kq.thongBao); sauKhiHuy?.();
        } : null, { nutOk: 'Hủy hóa đơn', rong: true });
}

// ===================== Đổi trả =====================
async function doiTra() {
    nd.innerHTML = `<h1>Đổi trả hàng</h1>
    <section class="the"><h2>Lập phiếu</h2>
        <form class="hang" data-form="tai"><label>Mã hóa đơn <input name="maHD" type="number" min="1" required /></label><button class="nut-phu">Tải hóa đơn</button></form>
        <form data-form="lap" id="dt-form" hidden style="display:grid;gap:.75rem"></form>
    </section>
    <section class="the"><h2>Phiếu gần đây</h2><div id="dt-ds"></div></section>`;
    let maHD = null;
    const taiDs = async () => $('#dt-ds').innerHTML = bang(await api('GET', '/doitra'), [
        ['Phiếu', d => `#${d.maPDT}`], ['Hóa đơn', d => `#${d.maHD}`], ['Ngày', d => ngay(d.ngayDoiTra)], ['Loại', d => nhan(d.loaiPhieu)],
        ['Lý do', d => esc(d.lyDo ?? '')], ['Tiền hoàn', d => tien(d.tongTienHoan), 'so'], ['Nhân viên', d => esc(d.tenNV)]]);
    khiGui({
        tai: async f => {
            const { dong } = await api('GET', `/hoadon/${f.maHD}`);
            maHD = Number(f.maHD);
            // Biến thể cùng sản phẩm để chọn hàng đổi sang (phiếu DOI)
            const cungSP = new Map();
            for (const d of dong) {
                const tk = await api('GET', `/tonkho?q=${encodeURIComponent(d.tenSP)}`);
                const maSP = tk.find(t => t.maBT === d.maBT)?.maSP;
                cungSP.set(d.maBT, tk.filter(t => t.maSP === maSP && t.maBT !== d.maBT && t.dangKinhDoanh));
            }
            const form = $('#dt-form');
            form.hidden = false;
            form.innerHTML = `<p>Hóa đơn #${maHD} · ${ngay(dong[0].ngayLap)} · ${nhan(dong[0].trangThai)} · ${esc(dong[0].tenKhachHang ?? 'Khách lẻ')}</p>
                <div class="hang"><label>Loại phiếu <select name="loaiPhieu"><option value="TRA">Trả hàng (hoàn tiền)</option><option value="DOI">Đổi hàng (cùng sản phẩm)</option></select></label>
                <label style="flex:3">Lý do <input name="lyDo" maxlength="200" /></label></div>
                ${bang(dong, [['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
                    ['Đã mua', d => so(d.soLuong), 'so'],
                    ['SL đổi/trả', d => `<input type="number" name="sl_${d.maBT}" min="0" max="${d.soLuong}" value="0" style="width:4.5rem" aria-label="Số lượng đổi trả" />`],
                    ['Đổi sang (phiếu đổi)', d => `<select name="doi_${d.maBT}"><option value="">—</option>${tuyChon(cungSP.get(d.maBT), 'maBT', t => `${t.tenMau} · ${t.tenKichCo} (tồn ${t.soLuongTon})`)}</select>`]])}
                <button>Lập phiếu</button>`;
        },
        lap: async f => {
            const danhSach = Object.keys(f).filter(k => k.startsWith('sl_') && Number(f[k]) > 0).map(k => {
                const maBT = Number(k.slice(3));
                return { maBT, soLuong: Number(f[k]), maBTDoi: f.loaiPhieu === 'DOI' ? soHoacNull(f['doi_' + maBT]) : null };
            });
            if (!danhSach.length) throw new Error('Nhập số lượng đổi/trả cho ít nhất một món.');
            const kq = await api('POST', '/doitra', { maHD, loaiPhieu: f.loaiPhieu, lyDo: f.lyDo || null, danhSach });
            thongBao(`Đã lập phiếu #${kq.maPDT}.`);
            $('#dt-form').hidden = true;
            await taiDs();
        }
    });
    await taiDs();
}

// ===================== Khách hàng =====================
async function khachHang() {
    nd.innerHTML = `<div class="dau-muc"><h1>Khách hàng thành viên</h1><button type="button" data-act="them">+ Thêm thành viên</button></div>
    <form class="hang the" data-form="tim"><label>SĐT hoặc tên <input name="q" /></label><button>Tìm</button></form><div id="kh-ds"></div>`;
    const tim = async q => $('#kh-ds').innerHTML = bang(await api('GET', `/khachhang?q=${encodeURIComponent(q ?? '')}`), [
        ['Mã', k => k.maKH], ['Họ tên', k => esc(k.hoTen)], ['SĐT', k => esc(k.soDienThoai)], ['Hạng', k => esc(k.tenHang)],
        ['Điểm', k => so(k.diemTichLuy), 'so'], ['Tổng chi tiêu', k => tien(k.tongChiTieu), 'so'], ['Số lần mua', k => so(k.soLanMua), 'so'],
        ['Mua gần nhất', k => ngayNgan(k.lanMuaGanNhat)], ['Đăng ký', k => ngayNgan(k.ngayDangKy)]]);
    khiGui({ tim: f => tim(f.q) });
    khiBam({
        them: () => hopThoai('Thêm thành viên', `
            <label>Họ tên <input name="hoTen" required maxlength="100" /></label>
            <label>Số điện thoại <input name="soDienThoai" required pattern="[0-9]{10,11}" inputmode="numeric" /></label>
            <div class="hang"><label>Email <input name="email" type="email" /></label><label>Ngày sinh <input name="ngaySinh" type="date" /></label>
            <label>Giới tính <select name="gioiTinh"><option value="">—</option><option>Nam</option><option>Nữ</option></select></label></div>
            <label>Địa chỉ <input name="diaChi" maxlength="200" /></label>`,
            async f => {
                const kq = await api('POST', '/khachhang', { ...f, ngaySinh: f.ngaySinh || null, gioiTinh: f.gioiTinh || null });
                thongBao(`Đã thêm khách hàng #${kq.maKH}.`); await tim(f.soDienThoai);
            })
    });
    await tim('');
}

// ===================== Tồn kho =====================
async function tonKho() {
    nd.innerHTML = `<h1>Tồn kho</h1>
    <form class="hang the" data-form="tim"><label>Tên hoặc SKU <input name="q" /></label>
        <label style="flex:0 0 auto;display:flex;align-items:center;gap:.375rem"><input type="checkbox" name="sapHet" value="true" /> Chỉ mẫu sắp hết</label><button>Lọc</button></form>
    <div id="tk-ds"></div>`;
    let ds = [];
    const tim = async (f = {}) => {
        ds = await api('GET', `/tonkho?q=${encodeURIComponent(f.q ?? '')}&sapHet=${f.sapHet ? 'true' : 'false'}`);
        $('#tk-ds').innerHTML = bang(ds, [
            ['Mã BT', d => d.maBT], ['SKU', d => esc(d.sku)], ['Sản phẩm', d => esc(d.tenSP)], ['Màu', d => esc(d.tenMau)], ['Size', d => esc(d.tenKichCo)],
            ['Giá bán', d => tien(d.giaBan), 'so'], ['Giá hiện tại', d => d.giaHienTai < d.giaBan ? `<strong style="color:var(--do)">${tien(d.giaHienTai)}</strong>` : tien(d.giaHienTai), 'so'],
            ['Tồn', d => `<strong>${so(d.soLuongTon)}</strong>`, 'so'], ['Tối thiểu', d => so(d.tonToiThieu), 'so'], ['', d => nhan(d.tinhTrang)],
            ['', d => co('GIABAN') ? nut('gia', d.maBT, 'Đổi giá') : '', 'nut']]);
    };
    khiGui({ tim });
    khiBam({
        gia: id => {
            const d = ds.find(x => x.maBT == id);
            hopThoai(`Đổi giá ${d.sku}`, `<p>${esc(d.tenSP)} · ${esc(d.tenMau)} · ${esc(d.tenKichCo)} · giá hiện tại ${tien(d.giaBan)}</p>
                <label>Giá mới cho biến thể này <input name="giaMoi" type="number" min="1000" step="1000" value="${d.giaBan}" /></label>
                <label>hoặc đổi cả sản phẩm theo % (vd: 10 hoặc -20) <input name="phanTram" type="number" step="0.01" /></label>
                <small class="phu">Nhập % thì bỏ qua giá mới. Lịch sử giá được ghi tự động.</small>`,
                async f => {
                    const body = f.phanTram ? { maSP: d.maSP, phanTram: Number(f.phanTram) } : { maBT: d.maBT, giaMoi: Number(f.giaMoi) };
                    thongBao((await api('PUT', '/giaban', body)).thongBao);
                    await tim(Object.fromEntries(new FormData(nd.querySelector('[data-form="tim"]'))));
                });
        }
    });
    await tim();
}

// ===================== Nhập hàng =====================
async function nhapHang() {
    const ncc = await api('GET', '/nhacungcap');
    const dong = new Map();  // maBT -> { sp, sl, gia }
    let ketQua = new Map();
    nd.innerHTML = `<h1>Nhập hàng</h1>
    <div class="luoi-2">
        <section class="the"><h2>Lập phiếu nhập</h2>
            <form class="hang" data-form="tim"><label>Thêm biến thể (tên / SKU) <input name="q" /></label><button class="nut-phu">Tìm</button></form>
            <div id="nh-tim"></div>
            <form data-form="lap" style="display:grid;gap:.75rem">
                <div id="nh-dong"></div>
                <div class="hang"><label>Nhà cung cấp <select name="maNCC" required>${tuyChon(ncc, 'maNCC', n => n.tenNCC)}</select></label>
                <label>Ghi chú <input name="ghiChu" maxlength="200" /></label></div>
                <button>Lưu phiếu nhập</button>
            </form>
        </section>
        <section class="the"><h2>Phiếu nhập gần đây</h2><div id="nh-ds"></div></section>
    </div>`;
    const veDong = () => $('#nh-dong').innerHTML = dong.size ? bang([...dong.values()], [
        ['SKU', d => esc(d.sp.sku)], ['Giá bán', d => tien(d.sp.giaBan), 'so'],
        ['SL', d => `<input type="number" min="1" value="${d.sl}" data-sl="${d.sp.maBT}" style="width:4.5rem" aria-label="Số lượng nhập" />`],
        ['Giá nhập', d => `<input type="number" min="1000" step="1000" value="${d.gia}" data-gia="${d.sp.maBT}" style="width:7rem" aria-label="Đơn giá nhập" />`],
        ['', d => nut('bo', d.sp.maBT, 'Bỏ'), 'nut']]) : '<p class="trong">Chưa có dòng nào.</p>';
    const taiDs = async () => $('#nh-ds').innerHTML = bang(await api('GET', '/phieunhap'), [
        ['Phiếu', p => `#${p.maPN}`], ['Ngày', p => ngayNgan(p.ngayNhap)], ['NCC', p => esc(p.tenNCC)], ['Tổng tiền', p => tien(p.tongTien), 'so'],
        ['', p => nut('xem', p.maPN, 'Xem'), 'nut']]);
    veDong();
    nd.oninput = e => {
        const { sl, gia } = e.target.dataset;
        if (sl) dong.get(Number(sl)).sl = Number(e.target.value);
        if (gia) dong.get(Number(gia)).gia = Number(e.target.value);
    };
    khiBam({
        them: id => { const sp = ketQua.get(Number(id)); if (!dong.has(sp.maBT)) dong.set(sp.maBT, { sp, sl: 1, gia: Math.round(sp.giaBan * 0.5 / 1000) * 1000 }); veDong(); },
        bo: id => { dong.delete(Number(id)); veDong(); },
        xem: async id => hopThoai(`Phiếu nhập #${id}`, bang(await api('GET', `/phieunhap/${id}`), [
            ['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
            ['SL', d => so(d.soLuong), 'so'], ['Giá nhập', d => tien(d.donGiaNhap), 'so'], ['Thành tiền', d => tien(d.thanhTien), 'so']]), null, { rong: true })
    });
    khiGui({
        tim: async f => {
            const ds = await api('GET', `/tonkho?q=${encodeURIComponent(f.q)}`);
            ketQua = new Map(ds.map(d => [d.maBT, d]));
            $('#nh-tim').innerHTML = bang(ds, [['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
                ['Tồn', d => so(d.soLuongTon), 'so'], ['', d => nut('them', d.maBT, 'Thêm'), 'nut']]);
        },
        lap: async f => {
            if (!dong.size) throw new Error('Phiếu nhập chưa có dòng nào.');
            const kq = await api('POST', '/phieunhap', { maNCC: Number(f.maNCC), ghiChu: f.ghiChu || null,
                danhSach: [...dong.values()].map(d => ({ maBT: d.sp.maBT, soLuong: d.sl, donGiaNhap: d.gia })) });
            thongBao(`Đã lưu phiếu nhập #${kq.maPN}, tồn kho đã cộng.`);
            dong.clear(); veDong(); $('#nh-tim').innerHTML = ''; await taiDs();
        }
    });
    await taiDs();
}

// ===================== Kiểm kê =====================
async function kiemKe(maPKK) {
    if (maPKK) return chiTietKiemKe(maPKK);
    nd.innerHTML = `<div class="dau-muc"><h1>Kiểm kê</h1><button type="button" data-act="moi">+ Mở phiếu kiểm kê</button></div><div id="kk-ds"></div>`;
    $('#kk-ds').innerHTML = bang(await api('GET', '/kiemke'), [
        ['Phiếu', p => `#${p.maPKK}`], ['Ngày', p => ngay(p.ngayKiemKe)], ['Người lập', p => esc(p.tenNV)], ['Số dòng', p => so(p.soDong), 'so'],
        ['Tổng chênh lệch', p => so(p.tongChenhLech), 'so'], ['', p => nhan(p.trangThai)], ['Ghi chú', p => esc(p.ghiChu ?? '')],
        ['', p => nut('mo', p.maPKK, p.trangThai === 'DANGKIEM' ? 'Đếm hàng' : 'Xem'), 'nut']]);
    khiBam({
        mo: id => chiTietKiemKe(id),
        moi: () => hopThoai('Mở phiếu kiểm kê', '<label>Ghi chú <input name="ghiChu" maxlength="200" placeholder="vd: Kiểm kê cuối tháng" /></label>',
            async f => { const kq = await api('POST', '/kiemke', f); await chiTietKiemKe(kq.maPKK); }, { nutOk: 'Mở phiếu' })
    });
}

async function chiTietKiemKe(maPKK) {
    const phieu = (await api('GET', '/kiemke')).find(p => p.maPKK == maPKK);
    const dong = await api('GET', `/kiemke/${maPKK}`);
    const mo = phieu.trangThai === 'DANGKIEM';
    let ketQua = new Map();
    nd.innerHTML = `<div class="dau-muc"><h1>Phiếu kiểm kê #${maPKK} ${nhan(phieu.trangThai)}</h1>
        <div>${nut('quaylai', '', '← Danh sách', 'nut-phu')} ${mo ? nut('huy', maPKK, 'Hủy phiếu', 'nut-do') + ' ' + nut('chot', maPKK, 'Chốt phiếu', '') : ''}</div></div>
    <p class="phu">${esc(phieu.ghiChu ?? '')} · lập bởi ${esc(phieu.tenNV)} ${ngay(phieu.ngayKiemKe)}${phieu.ngayChot ? ' · chốt ' + ngay(phieu.ngayChot) : ''}</p>
    ${mo ? `<section class="the"><h2>Đếm thêm biến thể</h2>
        <form class="hang" data-form="tim"><label>Tên hoặc SKU <input name="q" autofocus /></label><button class="nut-phu">Tìm</button></form><div id="kk-tim"></div></section>` : ''}
    <section class="the"><h2>Các dòng đã đếm</h2>${bang(dong, [
        ['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
        ['Hệ thống', d => so(d.soLuongHeThong), 'so'], ['Thực tế', d => so(d.soLuongThucTe), 'so'],
        ['Chênh lệch', d => d.chenhLech ? `<strong style="color:var(--do)">${so(d.chenhLech)}</strong>` : '0', 'so'], ['Lý do', d => esc(d.lyDo ?? '')]])}</section>`;
    const dem = sp => hopThoai(`Đếm ${sp.sku}`, `<p>${esc(sp.tenSP)} · ${esc(sp.tenMau)} · ${esc(sp.tenKichCo)} · trên hệ thống: <strong>${so(sp.soLuongTon)}</strong></p>
        <label>Số lượng thực tế <input name="soLuongThucTe" type="number" min="0" required value="${sp.soLuongTon}" /></label>
        <label>Lý do (bắt buộc khi lệch) <input name="lyDo" maxlength="200" /></label>`,
        async f => { await api('POST', `/kiemke/${maPKK}/dong`, { maBT: sp.maBT, soLuongThucTe: Number(f.soLuongThucTe), lyDo: f.lyDo || null }); await chiTietKiemKe(maPKK); });
    khiBam({
        quaylai: () => kiemKe(),
        dem: id => dem(ketQua.get(Number(id))),
        chot: async () => {
            if (!confirm('Chốt phiếu? Chênh lệch sẽ được cộng vào tồn kho và phiếu không sửa được nữa.')) return;
            thongBao((await api('POST', `/kiemke/${maPKK}/chot`)).thongBao); await chiTietKiemKe(maPKK);
        },
        huy: async () => {
            if (!confirm('Hủy phiếu kiểm kê? Tồn kho không đổi.')) return;
            thongBao((await api('POST', `/kiemke/${maPKK}/huy`)).thongBao); await chiTietKiemKe(maPKK);
        }
    });
    khiGui({
        tim: async f => {
            const ds = await api('GET', `/tonkho?q=${encodeURIComponent(f.q)}`);
            ketQua = new Map(ds.map(d => [d.maBT, d]));
            $('#kk-tim').innerHTML = bang(ds, [['SKU', d => esc(d.sku)], ['Sản phẩm', d => `${esc(d.tenSP)} <span class="phu">${esc(d.tenMau)} · ${esc(d.tenKichCo)}</span>`],
                ['Tồn hệ thống', d => so(d.soLuongTon), 'so'], ['', d => nut('dem', d.maBT, 'Nhập số đếm'), 'nut']]);
        }
    });
}

// ===================== Giao hàng =====================
async function giaoHang() {
    const dvvc = await api('GET', '/donvivanchuyen');
    nd.innerHTML = `<h1>Giao hàng</h1>
    <section class="the"><h2>Đơn online chưa tạo phiếu giao</h2><div id="gh-chua"></div></section>
    <section class="the"><div class="dau-muc"><h2>Phiếu giao</h2>
        <label style="display:flex;align-items:center;gap:.5rem">Trạng thái <select id="gh-loc"><option value="">Tất cả</option>
        ${['CHOXACNHAN', 'DAXACNHAN', 'DANGGIAO', 'GIAOTHATBAI', 'DAGIAO', 'DAHUY'].map(t => `<option value="${t}">${NHAN[t][0]}</option>`).join('')}</select></label></div>
        <div id="gh-ds"></div></section>`;
    let chua = [];
    const tai = async () => {
        chua = await api('GET', '/giaohang/chuatao');
        $('#gh-chua').innerHTML = bang(chua, [['HĐ', d => `#${d.maHD}`], ['Ngày đặt', d => ngay(d.ngayLap)], ['Khách', d => `${esc(d.hoTen)} · ${esc(d.soDienThoai)}`],
            ['Thành tiền', d => tien(d.thanhTien), 'so'], ['', d => nut('tao', d.maHD, 'Tạo phiếu giao'), 'nut']]);
        const tt = $('#gh-loc').value;
        $('#gh-ds').innerHTML = bang(await api('GET', `/giaohang${tt ? '?trangThai=' + tt : ''}`), [
            ['HĐ', g => `#${g.maHD}`], ['Người nhận', g => `${esc(g.tenNguoiNhan)}<br><span class="phu">${esc(g.soDienThoaiNhan)} · ${esc(g.diaChiNhan)}</span>`],
            ['Thành tiền', g => tien(g.thanhTien), 'so'], ['Phí ship', g => tien(g.phiShip), 'so'],
            ['Vận chuyển', g => g.tenDVVC ? `${esc(g.tenDVVC)}<br><span class="phu">${esc(g.maVanDon)}</span>` : ''], ['', g => nhan(g.trangThai)],
            ['', g => hanhDongGiao(g), 'nut']]);
    };
    const hanhDongGiao = g => {
        const huy = co('HUYHOADON') ? nut('chuyen', `${g.maHD}|DAHUY`, 'Hủy', 'nut-do nut-nho') : '';
        const b = {
            CHOXACNHAN: nut('chuyen', `${g.maHD}|DAXACNHAN`, 'Xác nhận') + huy,
            DAXACNHAN: nut('bangiao', g.maHD, 'Giao cho ĐVVC') + huy,
            DANGGIAO: nut('chuyen', `${g.maHD}|DAGIAO`, 'Đã giao') + nut('chuyen', `${g.maHD}|GIAOTHATBAI`, 'Thất bại'),
            GIAOTHATBAI: nut('chuyen', `${g.maHD}|DANGGIAO`, 'Giao lại') + huy
        }[g.trangThai] ?? '';
        return b + nut('lichsu', g.maHD, 'Lịch sử');
    };
    const chuyen = async (maHD, trangThai, them = {}) => {
        await api('PUT', `/giaohang/${maHD}/trangthai`, { trangThai, ...them });
        thongBao(`Đơn #${maHD}: ${NHAN[trangThai][0]}.`); await tai();
    };
    nd.onchange = e => { if (e.target.id === 'gh-loc') tai(); };
    khiBam({
        tao: id => {
            const d = chua.find(x => x.maHD == id);
            hopThoai(`Tạo phiếu giao cho HĐ #${id}`, `
                <div class="hang"><label>Người nhận <input name="tenNguoiNhan" required value="${esc(d.hoTen)}" /></label>
                <label>SĐT nhận <input name="soDienThoaiNhan" required pattern="[0-9]{10,11}" value="${esc(d.soDienThoai)}" /></label></div>
                <label>Địa chỉ nhận <input name="diaChiNhan" required maxlength="200" value="${esc(d.diaChi ?? '')}" /></label>
                <div class="hang"><label>Phí ship (shop trả) <input name="phiShip" type="number" min="0" step="1000" value="30000" /></label>
                <label>Ghi chú <input name="ghiChu" maxlength="200" /></label></div>`,
                async f => { await api('POST', '/giaohang', { ...f, maHD: Number(id), phiShip: Number(f.phiShip) }); thongBao('Đã tạo phiếu giao.'); await tai(); });
        },
        chuyen: async id => {
            const [maHD, tt] = id.split('|');
            if (tt === 'DAHUY' && !confirm(`Hủy đơn #${maHD}? Hóa đơn sẽ bị hủy, hoàn tồn và hoàn tiền.`)) return;
            if (tt === 'GIAOTHATBAI') {
                return hopThoai(`Giao thất bại #${maHD}`, '<label>Lý do <input name="ghiChu" required maxlength="200" placeholder="vd: Không liên lạc được người nhận" /></label>',
                    f => chuyen(maHD, tt, { ghiChu: f.ghiChu }));
            }
            await chuyen(maHD, tt);
        },
        bangiao: id => hopThoai(`Bàn giao đơn #${id}`, `
            <label>Đơn vị vận chuyển <select name="maDVVC" required>${tuyChon(dvvc, 'maDVVC', d => d.tenDVVC)}</select></label>
            <label>Mã vận đơn <input name="maVanDon" required maxlength="30" /></label>`,
            f => chuyen(id, 'DANGGIAO', { maDVVC: Number(f.maDVVC), maVanDon: f.maVanDon }), { nutOk: 'Bàn giao' }),
        lichsu: async id => hopThoai(`Lịch sử giao #${id}`, bang(await api('GET', `/giaohang/${id}/lichsu`), [
            ['Lúc', l => ngay(l.thoiGian)], ['Từ', l => l.trangThaiCu ? nhan(l.trangThaiCu) : '—'], ['Sang', l => nhan(l.trangThaiMoi)], ['Ghi chú', l => esc(l.ghiChu ?? '')]]),
            null, { rong: true })
    });
    await tai();
}

// ===================== Công nợ nhà cung cấp =====================
async function congNo() {
    nd.innerHTML = `<h1>Công nợ nhà cung cấp</h1>
    <section class="the"><div class="dau-muc"><h2>Phiếu nhập còn nợ</h2>
        <label style="display:flex;align-items:center;gap:.375rem"><input type="checkbox" id="cn-tatca" /> Cả phiếu đã trả hết</label></div><div id="cn-ds"></div></section>
    <section class="the"><h2>Phiếu chi trả NCC</h2><div id="cn-chi"></div></section>`;
    let no = [];
    const tai = async () => {
        no = await api('GET', `/congno?tatCa=${$('#cn-tatca').checked}`);
        $('#cn-ds').innerHTML = bang(no, [['Phiếu nhập', n => `#${n.maPN}`], ['NCC', n => esc(n.tenNCC)], ['Ngày nhập', n => ngayNgan(n.ngayNhap)],
            ['Tổng tiền', n => tien(n.tongTien), 'so'], ['Đã trả', n => tien(n.daTra), 'so'], ['Còn nợ', n => `<strong>${tien(n.conNo)}</strong>`, 'so'],
            ['Hạn trả', n => ngayNgan(n.hanTra)], ['', n => n.conNo > 0 && n.soNgayQuaHan > 0 ? `<span class="nhan do">Quá hạn ${so(n.soNgayQuaHan)} ngày</span>` : ''],
            ['', n => n.conNo > 0 ? nut('tra', n.maPN, 'Trả tiền') : '', 'nut']]);
        $('#cn-chi').innerHTML = bang(await api('GET', '/congno/phieuchi'), [['Phiếu', p => `#${p.maTTNCC}`], ['Phiếu nhập', p => `#${p.maPN}`],
            ['NCC', p => esc(p.tenNCC)], ['Ngày chi', p => ngay(p.ngayChi)], ['Số tiền', p => tien(p.soTien), 'so'], ['PT', p => esc(p.phuongThuc)],
            ['Mã GD', p => esc(p.maGiaoDich ?? '')], ['', p => nhan(p.trangThai)], ['', p => p.trangThai === 'HOPLE' ? nut('huy', p.maTTNCC, 'Hủy', 'nut-do nut-nho') : '', 'nut']]);
    };
    nd.onchange = e => { if (e.target.id === 'cn-tatca') tai(); };
    khiBam({
        tra: id => {
            const n = no.find(x => x.maPN == id);
            hopThoai(`Trả NCC cho phiếu nhập #${id}`, `<p>${esc(n.tenNCC)} · còn nợ <strong>${tien(n.conNo)}</strong></p>
                <label>Số tiền <input name="soTien" type="number" min="1" max="${n.conNo}" value="${n.conNo}" required /></label>
                <div class="hang"><label>Phương thức <select name="phuongThuc"><option value="CHUYENKHOAN">Chuyển khoản</option><option value="TIENMAT">Tiền mặt</option></select></label>
                <label>Số ủy nhiệm chi / mã GD <input name="maGiaoDich" maxlength="50" /></label></div>
                <label>Ghi chú <input name="ghiChu" maxlength="200" /></label>`,
                async f => { await api('POST', '/congno/phieuchi', { ...f, maPN: Number(id), soTien: Number(f.soTien), maGiaoDich: f.maGiaoDich || null, ghiChu: f.ghiChu || null });
                    thongBao('Đã lập phiếu chi.'); await tai(); }, { nutOk: 'Lập phiếu chi' });
        },
        huy: async id => { if (confirm(`Hủy phiếu chi #${id}?`)) { thongBao((await api('POST', `/congno/phieuchi/${id}/huy`)).thongBao); await tai(); } }
    });
    await tai();
}

// ===================== Thu chi & quỹ =====================
async function thuChi() {
    const [quy, dm] = await Promise.all([api('GET', '/quy'), api('GET', '/danhmucthuchi')]);
    nd.innerHTML = `<div class="dau-muc"><h1>Thu chi & quỹ</h1><button type="button" data-act="lap">+ Lập phiếu thu / chi</button></div>
    <div class="so-lieu">${quy.map(q => theSo(q.tenQuy, tien(q.soDu))).join('')}</div>
    <section class="the"><h2>Phiếu thu / chi</h2><div id="tc-ds"></div></section>
    <section class="the"><h2>Sổ quỹ</h2>
        <form class="hang" data-form="so"><label>Quỹ <select name="maQuy">${tuyChon(quy, 'maQuy', q => q.tenQuy)}</select></label>
        <label>Từ ngày <input type="date" name="tu" value="${dauThang()}" /></label><label>Đến ngày <input type="date" name="den" value="${homNay()}" /></label>
        <button>Xem sổ</button></form><div id="tc-so"></div></section>`;
    const tai = async () => $('#tc-ds').innerHTML = bang(await api('GET', '/phieuthuchi'), [
        ['Phiếu', p => `#${p.maPTC}`], ['Ngày', p => ngay(p.ngayLap)], ['Loại', p => nhan(p.loai)], ['Danh mục', p => esc(p.tenDMTC)], ['Quỹ', p => esc(p.tenQuy)],
        ['Số tiền', p => tien(p.soTien), 'so'], ['Nội dung', p => esc(p.noiDung)], ['', p => nhan(p.trangThai)],
        ['', p => p.trangThai === 'HOPLE' ? nut('huy', p.maPTC, 'Hủy', 'nut-do nut-nho') : '', 'nut']]);
    khiBam({
        lap: () => hopThoai('Lập phiếu thu / chi', `
            <label>Quỹ <select name="maQuy">${tuyChon(quy, 'maQuy', q => `${q.tenQuy} (số dư ${tien(q.soDu)})`)}</select></label>
            <label>Danh mục <select name="maDMTC">${['THU', 'CHI'].map(l => `<optgroup label="${l === 'THU' ? 'Thu' : 'Chi'}">${tuyChon(dm.filter(d => d.loai === l), 'maDMTC', d => d.tenDMTC)}</optgroup>`).join('')}</select></label>
            <label>Số tiền <input name="soTien" type="number" min="1" required /></label>
            <label>Nội dung <input name="noiDung" required maxlength="200" /></label>`,
            async f => { await api('POST', '/phieuthuchi', { maQuy: Number(f.maQuy), maDMTC: Number(f.maDMTC), soTien: Number(f.soTien), noiDung: f.noiDung });
                thongBao('Đã lập phiếu.'); await thuChi(); }),
        huy: async id => { if (confirm(`Hủy phiếu #${id}?`)) { thongBao((await api('POST', `/phieuthuchi/${id}/huy`)).thongBao); await thuChi(); } }
    });
    khiGui({
        so: async f => $('#tc-so').innerHTML = bang(await api('GET', `/soquy?maQuy=${f.maQuy}&tu=${f.tu}&den=${f.den}`), [
            ['Ngày', s => ngay(s.ngayGhiSo)], ['Nguồn', s => esc(s.nguon)], ['Chứng từ', s => esc(s.maChungTu)], ['Diễn giải', s => esc(s.dienGiai)],
            ['Thu', s => s.thu ? tien(s.thu) : '', 'so'], ['Chi', s => s.chi ? tien(s.chi) : '', 'so']])
    });
    await tai();
}

// ===================== Khuyến mãi =====================
async function khuyenMai() {
    nd.innerHTML = `<div class="dau-muc"><h1>Khuyến mãi</h1><button type="button" data-act="tao">+ Tạo mã</button></div><div id="km-ds"></div>`;
    const tai = async () => $('#km-ds').innerHTML = bang(await api('GET', '/khuyenmai'), [
        ['Mã', k => `<code>${esc(k.maCode)}</code>`], ['Tên', k => esc(k.tenKM)],
        ['Giảm', k => k.loaiGiam === 'PHANTRAM' ? `${k.giaTriGiam}%${k.giamToiDa ? ' (tối đa ' + tien(k.giamToiDa) + ')' : ''}` : tien(k.giaTriGiam)],
        ['Đơn từ', k => tien(k.donToiThieu), 'so'], ['Hiệu lực', k => `${ngayNgan(k.ngayBatDau)} – ${ngayNgan(k.ngayKetThuc)}`],
        ['Đã dùng', k => `${so(k.soLuotDaDung)}/${so(k.soLuotToiDa)}`, 'so'],
        ['', k => k.trangThai ? '<span class="nhan xanh">Đang bật</span>' : '<span class="nhan">Đã tắt</span>'],
        ['', k => nut('bat', `${k.maKM}|${!k.trangThai}`, k.trangThai ? 'Tắt' : 'Bật'), 'nut']]);
    khiBam({
        bat: async id => { const [ma, tt] = id.split('|'); await api('PUT', `/khuyenmai/${ma}/trangthai`, { trangThai: tt === 'true' }); await tai(); },
        tao: () => hopThoai('Tạo mã khuyến mãi', `
            <div class="hang"><label>Mã <input name="maCode" required maxlength="20" style="text-transform:uppercase" /></label>
            <label style="flex:2">Tên chương trình <input name="tenKM" required maxlength="150" /></label></div>
            <div class="hang"><label>Loại <select name="loaiGiam"><option value="PHANTRAM">Phần trăm</option><option value="SOTIEN">Số tiền</option></select></label>
            <label>Giá trị giảm <input name="giaTriGiam" type="number" min="1" required /></label>
            <label>Giảm tối đa (với %) <input name="giamToiDa" type="number" min="1" /></label></div>
            <div class="hang"><label>Đơn tối thiểu <input name="donToiThieu" type="number" min="0" value="0" /></label>
            <label>Số lượt tối đa <input name="soLuotToiDa" type="number" min="1" value="100" required /></label></div>
            <div class="hang"><label>Bắt đầu <input name="ngayBatDau" type="datetime-local" required /></label><label>Kết thúc <input name="ngayKetThuc" type="datetime-local" required /></label></div>`,
            async f => {
                await api('POST', '/khuyenmai', { ...f, giaTriGiam: Number(f.giaTriGiam), giamToiDa: soHoacNull(f.giamToiDa), donToiThieu: Number(f.donToiThieu) || 0,
                    soLuotToiDa: Number(f.soLuotToiDa) });
                thongBao('Đã tạo mã khuyến mãi.'); await tai();
            }, { nutOk: 'Tạo mã' })
    });
    await tai();
}

// ===================== Danh mục sản phẩm =====================
/** Đọc file văn bản: UTF-8 (Excel "CSV UTF-8"), không phải UTF-8 thì coi là Windows-1258 (Excel "CSV" tiếng Việt). */
async function docFileVanBan(file) {
    const buf = await file.arrayBuffer();
    let text;
    try { text = new TextDecoder('utf-8', { fatal: true }).decode(buf); }
    catch { text = new TextDecoder('windows-1258').decode(buf); }
    return text.normalize('NFC');  // Windows-1258 tách dấu (o + dấu hỏi): gộp lại để "nhỏ" khớp tên trong CSDL
}

/** Tách CSV thành mảng dòng: dấu tách , hoặc ; (đoán theo dòng đầu), ô trong "..." được chứa dấu tách và "" = dấu ". */
function tachCsv(text) {
    text = text.replace(/^﻿/, '');
    const dau = text.split(/\r?\n/)[0];
    const tach = (dau.match(/;/g)?.length ?? 0) > (dau.match(/,/g)?.length ?? 0) ? ';' : ',';
    const dong = [];
    let o = '', hang = [], trongNgoac = false;
    for (let i = 0; i < text.length; i++) {
        const c = text[i];
        if (trongNgoac) {
            if (c !== '"') o += c;
            else if (text[i + 1] === '"') { o += '"'; i++; }
            else trongNgoac = false;
        } else if (c === '"') trongNgoac = true;
        else if (c === tach) { hang.push(o); o = ''; }
        else if (c === '\n' || c === '\r') {
            if (c === '\r' && text[i + 1] === '\n') i++;
            hang.push(o); dong.push(hang); hang = []; o = '';
        } else o += c;
    }
    if (o !== '' || hang.length) { hang.push(o); dong.push(hang); }
    return dong.filter(h => h.some(x => x.trim() !== ''));
}

const MAU_DANH_MUC = '﻿TenDanhMuc,DanhMucCha\r\nÁo polo,Áo\r\nĐồ bộ,\r\nĐồ bộ mặc nhà,Đồ bộ\r\n';

/** Xếp danh mục thành cây (cha rồi tới các con, sâu bao nhiêu cấp cũng được), gắn cap = độ sâu. */
function xepCay(ds) {
    const con = new Map();
    for (const d of ds) con.set(d.maDMCha, [...(con.get(d.maDMCha) ?? []), d]);
    const kq = [];
    const duyet = (maCha, cap) => (con.get(maCha) ?? []).forEach(d => { kq.push({ ...d, cap }); duyet(d.maDM, cap + 1); });
    duyet(null, 0);
    return kq;
}

async function danhMuc() {
    const ds = xepCay(await api('GET', '/danhmuc'));
    nd.innerHTML = `<div class="dau-muc"><h1>Danh mục sản phẩm</h1>
        <div class="hang"><button type="button" class="nut-phu" data-act="mau">Tải file mẫu</button>
        <button type="button" class="nut-phu" data-act="nhap">Nhập từ file CSV</button>
        <button type="button" data-act="them">+ Thêm danh mục</button></div></div>
    <p class="phu">Thêm tay từng danh mục, hoặc nhập nhiều danh mục từ file CSV: cột 1 là tên danh mục, cột 2 là tên danh mục cha
        (bỏ trống = danh mục gốc). Trong Excel chọn <strong>Lưu thành → CSV UTF-8</strong>. Danh mục không xóa được vì sản phẩm và hóa đơn cũ còn dùng.</p>
    <input type="file" id="dm-file" accept=".csv,text/csv" hidden />
    <section class="the">${bang(ds, [
        ['Danh mục', d => d.cap ? `<span style="padding-left:${(d.cap - 1) * 1.25}rem" class="phu" aria-hidden="true">└&nbsp;</span>${esc(d.tenDM)}` : `<strong>${esc(d.tenDM)}</strong>`],
        ['Danh mục cha', d => esc(d.tenDMCha ?? '—')], ['Số sản phẩm', d => so(d.soSanPham), 'so']])}</section>`;

    khiBam({
        them: () => hopThoai('Thêm danh mục', `
            <label>Tên danh mục <input name="tenDM" required maxlength="100" autofocus /></label>
            <label>Thuộc danh mục cha <select name="maDMCha"><option value="">— Không (danh mục gốc) —</option>
                ${tuyChon(ds, 'maDM', d => d.tenDMCha ? `${d.tenDMCha} › ${d.tenDM}` : d.tenDM)}</select></label>`,
            async f => {
                await api('POST', '/danhmuc', { tenDM: f.tenDM, maDMCha: soHoacNull(f.maDMCha) });
                thongBao(`Đã thêm danh mục "${f.tenDM.trim()}".`); await danhMuc();
            }, { nutOk: 'Thêm' }),
        nhap: () => $('#dm-file').click(),
        mau: () => {
            const a = document.createElement('a');
            a.href = URL.createObjectURL(new Blob([MAU_DANH_MUC], { type: 'text/csv' }));
            a.download = 'mau_danh_muc.csv';
            a.click();
            URL.revokeObjectURL(a.href);
        }
    });

    nd.onchange = async e => {
        if (e.target.id !== 'dm-file' || !e.target.files.length) return;
        const file = e.target.files[0];
        e.target.value = '';  // chọn lại cùng file vẫn nhận
        try {
            let hang = tachCsv(await docFileVanBan(file));
            if (/t[eê]n|danh/i.test(hang[0]?.[0] ?? '')) hang = hang.slice(1);  // bỏ dòng tiêu đề
            const dong = hang.map(h => ({ tenDM: (h[0] ?? '').trim(), tenDMCha: (h[1] ?? '').trim() || null }));
            if (!dong.length) throw new Error('File không có dòng danh mục nào.');
            const daCo = new Set(ds.map(d => d.tenDM.toLowerCase()));
            hopThoai(`Nhập ${dong.length} danh mục từ "${file.name}"`, `
                <p class="phu">Kiểm tra trước khi nhập. Danh mục đã có sẽ được bỏ qua; nếu một dòng lỗi thì không dòng nào được thêm.</p>
                ${bang(dong.slice(0, 100).map((d, i) => ({ ...d, stt: i + 1 })), [
                    ['Dòng', d => d.stt], ['Tên danh mục', d => esc(d.tenDM) || '<span class="nhan do">Thiếu tên</span>'],
                    ['Danh mục cha', d => esc(d.tenDMCha ?? '—')],
                    ['', d => daCo.has(d.tenDM.toLowerCase()) ? '<span class="nhan">Đã có</span>' : '<span class="nhan xanh">Mới</span>']])}
                ${dong.length > 100 ? `<p class="phu">… và ${dong.length - 100} dòng nữa.</p>` : ''}`,
                async () => {
                    const kq = await api('POST', '/danhmuc/nhap', { dong });
                    const them = kq.filter(k => k.ketQua === 'THEM').length;
                    thongBao(`Đã thêm ${them} danh mục, bỏ qua ${kq.length - them} danh mục đã có.`);
                    await danhMuc();
                }, { nutOk: `Nhập ${dong.length} dòng`, rong: true });
        } catch (err) { thongBao(err.message, true); }
    };
}

// ---------- Khởi động: đã đăng nhập (cookie phiên) thì vào thẳng ----------
api('GET', '/toi').then(t => { toi = t; vaoTrang(); }).catch(hienDangNhap);
