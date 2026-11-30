import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { CartContext, type Cart, type CartItem, type CartContextValue } from './cart-context'

const STORAGE_KEY = 'kantin.cart'

function loadCart(): Cart | null {
  try {
    const raw = sessionStorage.getItem(STORAGE_KEY)
    return raw ? (JSON.parse(raw) as Cart) : null
  } catch {
    return null
  }
}

export function CartProvider({ children }: { children: ReactNode }) {
  const [cart, setCart] = useState<Cart | null>(loadCart)

  useEffect(() => {
    try {
      if (cart) sessionStorage.setItem(STORAGE_KEY, JSON.stringify(cart))
      else sessionStorage.removeItem(STORAGE_KEY)
    } catch {
      // storage tidak tersedia; keranjang tetap berfungsi di memori
    }
  }, [cart])

  const value = useMemo<CartContextValue>(() => {
    const items = cart?.items ?? []

    const updateItems = (fn: (items: CartItem[]) => CartItem[]) =>
      setCart((prev) => {
        if (!prev) return prev
        const next = fn(prev.items)
        return next.length ? { ...prev, items: next } : null
      })

    return {
      cart,
      subtotal: items.reduce((sum, i) => sum + i.harga * i.jumlah, 0),
      totalItems: items.reduce((sum, i) => sum + i.jumlah, 0),
      addItem: (scope, menu) => {
        if (cart && cart.tenantId !== scope.tenantId) return false
        setCart((prev) => {
          const base: Cart = prev ?? { ...scope, items: [] }
          const exists = base.items.some((i) => i.menuId === menu.id)
          const nextItems = exists
            ? base.items.map((i) =>
                i.menuId === menu.id ? { ...i, jumlah: i.jumlah + 1 } : i,
              )
            : [
                ...base.items,
                {
                  menuId: menu.id,
                  namaMenu: menu.nama_menu,
                  harga: menu.harga,
                  jumlah: 1,
                  catatan: '',
                },
              ]
          return { ...base, items: nextItems }
        })
        return true
      },
      setJumlah: (menuId, jumlah) =>
        updateItems((list) =>
          jumlah <= 0
            ? list.filter((i) => i.menuId !== menuId)
            : list.map((i) => (i.menuId === menuId ? { ...i, jumlah } : i)),
        ),
      setCatatan: (menuId, catatan) =>
        updateItems((list) =>
          list.map((i) => (i.menuId === menuId ? { ...i, catatan } : i)),
        ),
      clear: () => setCart(null),
    }
  }, [cart])

  return <CartContext.Provider value={value}>{children}</CartContext.Provider>
}
