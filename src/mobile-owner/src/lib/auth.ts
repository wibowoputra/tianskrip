import * as SecureStore from 'expo-secure-store';

import { API_BASE_URL } from './config';

const TOKEN_KEY = 'owner_access_token';

export class ApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

export function getToken() {
  return SecureStore.getItemAsync(TOKEN_KEY);
}

export function clearToken() {
  return SecureStore.deleteItemAsync(TOKEN_KEY);
}

export type OwnerSite = { folder: string; name: string };

export async function listOwnerSites(): Promise<OwnerSite[]> {
  const res = await request('/api/v1/owner/sites', {});
  return (await res.json()) as OwnerSite[];
}

export async function loginOwner(site: string, username: string, password: string) {
  const res = await request('/api/v1/owner/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ site, username, password }),
  });
  const data = (await res.json()) as { access_token: string };
  await SecureStore.setItemAsync(TOKEN_KEY, data.access_token);
}

export async function ownerFetch<T>(path: string): Promise<T> {
  const token = await getToken();
  if (!token) {
    throw new ApiError(401, 'Sesi berakhir, silakan login ulang');
  }
  const res = await request(path, { headers: { Authorization: `Bearer ${token}` } });
  return (await res.json()) as T;
}

export async function ownerRequest<T>(method: 'POST' | 'PUT' | 'DELETE', path: string, body?: unknown): Promise<T> {
  const token = await getToken();
  if (!token) {
    throw new ApiError(401, 'Sesi berakhir, silakan login ulang');
  }
  const res = await request(path, {
    method,
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return (await res.json()) as T;
}

async function request(path: string, init: RequestInit) {
  const res = await fetch(`${API_BASE_URL}${path}`, init);
  if (!res.ok) {
    const body = (await res.json().catch(() => null)) as { error?: string } | null;
    throw new ApiError(res.status, body?.error ?? `Permintaan gagal (${res.status})`);
  }
  return res;
}
