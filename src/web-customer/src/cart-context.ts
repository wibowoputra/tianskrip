import { createContext, useContext } from 'react'

export interface CartItem {
  menuId: string
  namaMenu: string
  harga: number
  jumlah: number
  catatan: string
}

export interface Cart {
  kodeQr: string
  tenantId: string
  tenantName: string
  items: CartItem[]
}

export interface CartScope {
  kodeQr: string
  tenantId: string
  tenantName: string
}

export interface MenuRef {
  id: string
  nama_menu: string
  harga: number
}

export interface CartContextValue {
  cart: Cart | null
  subtotal: number
  totalItems: number
  addItem: (scope: CartScope, menu: MenuRef) => boolean
  setJumlah: (menuId: string, jumlah: number) => void
  setCatatan: (menuId: string, catatan: string) => void
  clear: () => void
}

export const CartContext = createContext<CartContextValue | null>(null)

export function useCart(): CartContextValue {
  const ctx = useContext(CartContext)
  if (!ctx) throw new Error('useCart harus dipakai di dalam CartProvider')
  return ctx
}
