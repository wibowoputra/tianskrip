import { useEffect, useState } from 'react'
import { Link, useLocation, useParams } from 'react-router-dom'
import { api } from '../api'
import { useCart } from '../cart-context'
import { formatRupiah } from '../format'
import type { Menu, TenantNavState } from '../types'

export default function MenuPage() {
  const { kode = '', tenantId = '' } = useParams()
  const location = useLocation()
  const nav = (location.state as TenantNavState | null) ?? null
  const tenantName = nav?.tenantName ?? 'Tenant'
  const { cart, addItem, totalItems, subtotal } = useCart()

  const [menus, setMenus] = useState<Menu[] | null>(null)
  const [loadError, setLoadError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)

  useEffect(() => {
    let active = true
    api
      .getMenus(tenantId)
      .then((data) => {
        if (active) setMenus(data)
      })
      .catch(() => {
        if (active) setLoadError('Menu tidak dapat dimuat. Coba lagi.')
      })
    return () => {
      active = false
    }
  }, [tenantId])

  const cartForTenant = cart?.tenantId === tenantId ? cart : null

  function handleAdd(menu: Menu) {
    const ok = addItem(
      { kodeQr: kode, tenantId, tenantName },
      { id: menu.id, nama_menu: menu.nama_menu, harga: menu.harga },
    )
    setNotice(
      ok
        ? null
        : 'Keranjang berisi pesanan dari tenant lain. Selesaikan atau kosongkan dulu.',
    )
  }

  return (
    <main className="page">
      <Link className="back" to={`/q/${encodeURIComponent(kode)}`}>
        ← Kembali
      </Link>
      <h1>{tenantName}</h1>

      {loadError && (
        <p role="alert" className="error">
          {loadError}
        </p>
      )}
      {notice && (
        <p role="alert" className="error">
          {notice}
        </p>
      )}

      {menus && (
        <ul className="list">
          {menus.map((m) => {
            const qty =
              cartForTenant?.items.find((i) => i.menuId === m.id)?.jumlah ?? 0
            return (
              <li key={m.id} className="menu-item">
                <div>
                  <h3>{m.nama_menu}</h3>
                  {m.deskripsi && <p className="muted">{m.deskripsi}</p>}
                  <strong>{formatRupiah(m.harga)}</strong>
                  {qty > 0 && <p className="muted">{qty} di keranjang</p>}
                </div>
                {m.status === 'tersedia' ? (
                  <button type="button" onClick={() => handleAdd(m)}>
                    Tambah
                  </button>
                ) : (
                  <span className="badge">Habis</span>
                )}
              </li>
            )
          })}
        </ul>
      )}

      {cartForTenant && totalItems > 0 && (
        <Link className="button sticky" to="/keranjang">
          Lihat keranjang ({totalItems}) · {formatRupiah(subtotal)}
        </Link>
      )}
    </main>
  )
}
