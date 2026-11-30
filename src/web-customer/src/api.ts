import type {
  CreateOrderRequest,
  Menu,
  OrderResponse,
  QrResolveResponse,
} from './types'

const BASE_URL = import.meta.env.VITE_API_BASE_URL ?? '/api/v1'

export class ApiError extends Error {
  status: number

  constructor(status: number, message: string) {
    super(message)
    this.status = status
  }
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${BASE_URL}${path}`, {
    ...init,
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
  })
  if (!res.ok) {
    throw new ApiError(res.status, `Permintaan gagal (${res.status})`)
  }
  return (await res.json()) as T
}

export const api = {
  resolveQr: (kode: string) =>
    request<QrResolveResponse>(`/qr/${encodeURIComponent(kode)}`),

  getMenus: (tenantId: string) =>
    request<Menu[]>(`/tenants/${encodeURIComponent(tenantId)}/menus`),

  createOrder: (body: CreateOrderRequest) =>
    request<OrderResponse>('/orders', {
      method: 'POST',
      body: JSON.stringify(body),
    }),

  getOrder: (nomor: string) =>
    request<OrderResponse>(`/orders/${encodeURIComponent(nomor)}`),
}
