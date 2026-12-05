export function nomorHalaman(aktif: number, total: number): (number | '...')[] {
  if (total <= 5) return Array.from({ length: total }, (_, i) => i + 1);
  if (aktif <= 3) return [1, 2, 3, '...', total];
  if (aktif >= total - 2) return [1, '...', total - 2, total - 1, total];
  return [1, '...', aktif, '...', total];
}
