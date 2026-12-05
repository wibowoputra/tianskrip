import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  Modal,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { ApiError, clearToken, getToken, ownerFetch, ownerRequest } from '../lib/auth';
import { nomorHalaman } from '../lib/pagination';

type Lokasi = { id: string; nama_lokasi: string; is_utama: boolean };
type StatusTenant = 'aktif' | 'nonaktif';
type Tenant = {
  id: string;
  lokasi_id: string;
  nama_tenant: string;
  kategori: string;
  nama_pemilik: string;
  telepon: string;
  status: StatusTenant;
};
type TenantRow = Tenant & { nama_lokasi: string };

const PER_HALAMAN = 6;

export default function KelolaTenant() {
  const [lokasi, setLokasi] = useState<Lokasi[]>([]);
  const [daftar, setDaftar] = useState<TenantRow[]>([]);
  const [lokasiFilter, setLokasiFilter] = useState<string | null>(null);
  const [cari, setCari] = useState('');
  const [halaman, setHalaman] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [editor, setEditor] = useState<{ item: TenantRow | null } | null>(null);
  const [pilihFilter, setPilihFilter] = useState(false);

  const muat = useCallback(async () => {
    setError(null);
    try {
      const token = await getToken();
      if (!token) {
        router.replace('/login');
        return;
      }
      const lokasiRes = await ownerFetch<Lokasi[]>('/api/v1/owner/lokasi');
      const per = await Promise.all(
        lokasiRes.map(async (l) => {
          const tenants = await ownerFetch<Tenant[]>(`/api/v1/owner/lokasi/${l.id}/tenants`);
          return tenants.map((t) => ({ ...t, nama_lokasi: l.nama_lokasi }));
        }),
      );
      setLokasi(lokasiRes);
      setDaftar(per.flat());
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) {
        await clearToken();
        router.replace('/login');
        return;
      }
      setError(e instanceof ApiError ? e.message : 'Tidak dapat terhubung ke server');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    muat();
  }, [muat]);

  const hasil = useMemo(() => {
    const kata = cari.trim().toLowerCase();
    return daftar
      .filter((t) => !lokasiFilter || t.lokasi_id === lokasiFilter)
      .filter(
        (t) =>
          !kata ||
          t.nama_tenant.toLowerCase().includes(kata) ||
          t.nama_pemilik.toLowerCase().includes(kata) ||
          t.kategori.toLowerCase().includes(kata),
      )
      .sort((a, b) => a.nama_tenant.localeCompare(b.nama_tenant, 'id'));
  }, [daftar, lokasiFilter, cari]);

  const jumlahAktif = daftar.filter((t) => t.status === 'aktif').length;
  const totalHalaman = Math.max(1, Math.ceil(hasil.length / PER_HALAMAN));
  const halamanAktif = Math.min(halaman, totalHalaman);
  const pageItems = hasil.slice((halamanAktif - 1) * PER_HALAMAN, halamanAktif * PER_HALAMAN);
  const namaFilter = lokasi.find((l) => l.id === lokasiFilter)?.nama_lokasi ?? 'Semua kantin';

  useEffect(() => {
    setHalaman(1);
  }, [cari, lokasiFilter]);

  function hapus(item: TenantRow) {
    Alert.alert('Hapus tenant', `Hapus ${item.nama_tenant}? Riwayat pesanan tetap tersimpan.`, [
      { text: 'Batal', style: 'cancel' },
      {
        text: 'Hapus',
        style: 'destructive',
        onPress: async () => {
          try {
            await ownerRequest('DELETE', `/api/v1/owner/lokasi/${item.lokasi_id}/tenants/${item.id}`);
            await muat();
          } catch (e) {
            Alert.alert('Gagal', e instanceof ApiError ? e.message : 'Tidak dapat menghapus tenant');
          }
        },
      },
    ]);
  }

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <ScrollView contentContainerStyle={styles.content}>
        <View style={styles.header}>
          <Pressable onPress={() => router.back()} hitSlop={8}>
            <Ionicons name="chevron-back" size={26} color="#1f2937" />
          </Pressable>
          <View style={styles.headerText}>
            <Text style={styles.title}>Kelola Tenant</Text>
            <Text style={styles.sub}>Kelola data tenant di kantin Anda.</Text>
          </View>
        </View>

        <Pressable style={styles.addBtn} onPress={() => setEditor({ item: null })}>
          <Ionicons name="add" size={18} color="#111827" />
          <Text style={styles.addText}>Tambah Tenant</Text>
        </Pressable>

        <View style={styles.searchRow}>
          <View style={styles.searchBox}>
            <Ionicons name="search-outline" size={18} color="#6b7280" />
            <TextInput
              style={styles.searchInput}
              placeholder="Cari tenant..."
              placeholderTextColor="#9ca3af"
              value={cari}
              onChangeText={setCari}
            />
          </View>
          <Pressable style={styles.filterBtn} onPress={() => setPilihFilter(true)}>
            <Ionicons name="filter-outline" size={16} color="#374151" />
            <Text style={styles.filterText}>Filter</Text>
          </Pressable>
        </View>

        {loading ? <ActivityIndicator style={styles.loading} /> : null}
        {error ? <Text style={styles.error}>{error}</Text> : null}

        {!loading && !error ? (
          <>
            <View style={styles.cardRow}>
              <InfoCard icon="storefront-outline" label="Total Tenant" value={String(daftar.length)} caption="Tenant aktif" />
              <InfoCard icon="checkmark-circle-outline" label="Tenant Aktif" value={String(jumlahAktif)} caption="Tenant aktif" />
              <InfoCard
                icon="close-circle-outline"
                label="Tenant Tidak Aktif"
                value={String(daftar.length - jumlahAktif)}
                caption="Tenant nonaktif"
              />
            </View>

            <View style={styles.listHeader}>
              <Text style={styles.section}>Daftar Tenant</Text>
              <Text style={styles.count}>{hasil.length} tenant</Text>
            </View>
            {lokasiFilter ? <Text style={styles.filterInfo}>Kantin: {namaFilter}</Text> : null}

            <View style={styles.tableHead}>
              <Text style={[styles.th, styles.colNama]}>Nama Tenant</Text>
              <Text style={[styles.th, styles.colPemilik]}>Pemilik</Text>
              <Text style={[styles.th, styles.colKantin]}>Kantin</Text>
              <Text style={[styles.th, styles.colStatus]}>Status</Text>
              <Text style={[styles.th, styles.colAksi]}>Aksi</Text>
            </View>

            {hasil.length === 0 ? <Text style={styles.empty}>Belum ada tenant.</Text> : null}

            {pageItems.map((t) => (
              <View key={t.id} style={styles.row}>
                <View style={[styles.colNama, styles.namaCell]}>
                  <View style={styles.thumb}>
                    <Ionicons name="image-outline" size={18} color="#9ca3af" />
                  </View>
                  <View style={styles.namaText}>
                    <Text style={styles.namaTenant} numberOfLines={2}>
                      {t.nama_tenant}
                    </Text>
                    <Text style={styles.kategori} numberOfLines={1}>
                      {t.kategori}
                    </Text>
                  </View>
                </View>
                <View style={styles.colPemilik}>
                  <Text style={styles.pemilik} numberOfLines={1}>
                    {t.nama_pemilik}
                  </Text>
                  <Text style={styles.kategori} numberOfLines={1}>
                    {t.telepon}
                  </Text>
                </View>
                <Text style={[styles.colKantin, styles.kantin]} numberOfLines={2}>
                  {t.nama_lokasi}
                </Text>
                <View style={styles.colStatus}>
                  <Text style={[styles.badge, t.status === 'nonaktif' && styles.badgeNonaktif]}>
                    {t.status === 'aktif' ? 'Aktif' : 'Nonaktif'}
                  </Text>
                </View>
                <View style={[styles.colAksi, styles.aksiRow]}>
                  <Pressable onPress={() => setEditor({ item: t })} hitSlop={6}>
                    <Ionicons name="create-outline" size={18} color="#374151" />
                  </Pressable>
                  <Pressable onPress={() => hapus(t)} hitSlop={6}>
                    <Ionicons name="trash-outline" size={18} color="#dc2626" />
                  </Pressable>
                </View>
              </View>
            ))}

            <View style={styles.pagination}>
                <Pressable
                  style={[styles.pageBtn, halamanAktif === 1 && styles.pageBtnDisabled]}
                  disabled={halamanAktif === 1}
                  onPress={() => setHalaman(halamanAktif - 1)}
                >
                  <Ionicons name="chevron-back" size={16} color={halamanAktif === 1 ? '#d1d5db' : '#374151'} />
                </Pressable>
                {nomorHalaman(halamanAktif, totalHalaman).map((n, i) =>
                  n === '...' ? (
                    <Text key={`e${i}`} style={styles.pageEllipsis}>
                      ...
                    </Text>
                  ) : (
                    <Pressable
                      key={n}
                      style={[styles.pageBtn, n === halamanAktif && styles.pageBtnActive]}
                      onPress={() => setHalaman(n)}
                    >
                      <Text style={[styles.pageText, n === halamanAktif && styles.pageTextActive]}>{n}</Text>
                    </Pressable>
                  ),
                )}
                <Pressable
                  style={[styles.pageBtn, halamanAktif === totalHalaman && styles.pageBtnDisabled]}
                  disabled={halamanAktif === totalHalaman}
                  onPress={() => setHalaman(halamanAktif + 1)}
                >
                  <Ionicons
                    name="chevron-forward"
                    size={16}
                    color={halamanAktif === totalHalaman ? '#d1d5db' : '#374151'}
                  />
                </Pressable>
              </View>
          </>
        ) : null}

        <View style={styles.info}>
          <Ionicons name="information-circle-outline" size={22} color="#374151" />
          <View style={styles.infoText}>
            <Text style={styles.infoTitle}>Informasi</Text>
            <Text style={styles.infoBody}>
              Kelola data tenant untuk memastikan informasi yang ditampilkan selalu akurat.
            </Text>
          </View>
        </View>
      </ScrollView>

      <FilterKantinModal
        visible={pilihFilter}
        lokasi={lokasi}
        aktifId={lokasiFilter}
        onPilih={(id) => {
          setLokasiFilter(id);
          setPilihFilter(false);
        }}
        onTutup={() => setPilihFilter(false)}
      />

      <EditorModal
        state={editor}
        lokasi={lokasi}
        lokasiDefault={lokasi.find((l) => l.is_utama)?.id ?? lokasi[0]?.id ?? null}
        onTutup={() => setEditor(null)}
        onSimpan={async () => {
          setEditor(null);
          await muat();
        }}
      />
    </SafeAreaView>
  );
}

function InfoCard({
  icon,
  label,
  value,
  caption,
}: {
  icon: React.ComponentProps<typeof Ionicons>['name'];
  label: string;
  value: string;
  caption: string;
}) {
  return (
    <View style={styles.infoCard}>
      <Ionicons name={icon} size={22} color="#374151" />
      <Text style={styles.infoLabel}>{label}</Text>
      <Text style={styles.infoValue} numberOfLines={1}>
        {value}
      </Text>
      <Text style={styles.infoCaption}>{caption}</Text>
    </View>
  );
}

function FilterKantinModal({
  visible,
  lokasi,
  aktifId,
  onPilih,
  onTutup,
}: {
  visible: boolean;
  lokasi: Lokasi[];
  aktifId: string | null;
  onPilih: (id: string | null) => void;
  onTutup: () => void;
}) {
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onTutup}>
      <Pressable style={styles.backdrop} onPress={onTutup}>
        <View style={styles.sheet}>
          <Text style={styles.sheetTitle}>Filter Kantin</Text>
          <Pressable style={styles.sheetItem} onPress={() => onPilih(null)}>
            <Text style={[styles.sheetText, aktifId === null && styles.sheetTextActive]}>Semua kantin</Text>
            {aktifId === null ? <Ionicons name="checkmark" size={18} color="#111827" /> : null}
          </Pressable>
          {lokasi.map((l) => (
            <Pressable key={l.id} style={styles.sheetItem} onPress={() => onPilih(l.id)}>
              <Text style={[styles.sheetText, l.id === aktifId && styles.sheetTextActive]}>{l.nama_lokasi}</Text>
              {l.id === aktifId ? <Ionicons name="checkmark" size={18} color="#111827" /> : null}
            </Pressable>
          ))}
        </View>
      </Pressable>
    </Modal>
  );
}

function EditorModal({
  state,
  lokasi,
  lokasiDefault,
  onTutup,
  onSimpan,
}: {
  state: { item: TenantRow | null } | null;
  lokasi: Lokasi[];
  lokasiDefault: string | null;
  onTutup: () => void;
  onSimpan: () => Promise<void>;
}) {
  const item = state?.item ?? null;
  const [namaTenant, setNamaTenant] = useState('');
  const [kategori, setKategori] = useState('');
  const [namaPemilik, setNamaPemilik] = useState('');
  const [telepon, setTelepon] = useState('');
  const [aktif, setAktif] = useState(true);
  const [lokasiPilih, setLokasiPilih] = useState<string | null>(null);
  const [simpanErr, setSimpanErr] = useState<string | null>(null);
  const [menyimpan, setMenyimpan] = useState(false);

  useEffect(() => {
    if (!state) return;
    setNamaTenant(item?.nama_tenant ?? '');
    setKategori(item?.kategori ?? '');
    setNamaPemilik(item?.nama_pemilik ?? '');
    setTelepon(item?.telepon ?? '');
    setAktif((item?.status ?? 'aktif') === 'aktif');
    setLokasiPilih(item?.lokasi_id ?? lokasiDefault);
    setSimpanErr(null);
  }, [state, item, lokasiDefault]);

  async function simpan() {
    if (!namaTenant.trim() || !kategori.trim() || !namaPemilik.trim() || !telepon.trim()) {
      setSimpanErr('Semua kolom wajib diisi');
      return;
    }
    if (!item && !lokasiPilih) {
      setSimpanErr('Pilih kantin untuk tenant ini');
      return;
    }
    const body = {
      nama_tenant: namaTenant.trim(),
      kategori: kategori.trim(),
      nama_pemilik: namaPemilik.trim(),
      telepon: telepon.trim(),
      status: aktif ? 'aktif' : 'nonaktif',
    };
    setMenyimpan(true);
    try {
      if (item) {
        await ownerRequest('PUT', `/api/v1/owner/lokasi/${item.lokasi_id}/tenants/${item.id}`, body);
      } else {
        await ownerRequest('POST', `/api/v1/owner/lokasi/${lokasiPilih}/tenants`, body);
      }
      await onSimpan();
    } catch (e) {
      setSimpanErr(e instanceof ApiError ? e.message : 'Tidak dapat menyimpan');
    } finally {
      setMenyimpan(false);
    }
  }

  return (
    <Modal visible={!!state} transparent animationType="slide" onRequestClose={onTutup}>
      <View style={styles.backdrop}>
        <View style={styles.sheet}>
          <Text style={styles.sheetTitle}>{item ? 'Edit Tenant' : 'Tambah Tenant'}</Text>

          <Text style={styles.label}>Nama tenant</Text>
          <TextInput
            style={styles.input}
            value={namaTenant}
            onChangeText={setNamaTenant}
            placeholder="Contoh: Nasi Goreng Spesial"
            maxLength={100}
          />

          <Text style={styles.label}>Kategori</Text>
          <TextInput
            style={styles.input}
            value={kategori}
            onChangeText={setKategori}
            placeholder="Contoh: Makanan Berat"
            maxLength={50}
          />

          <Text style={styles.label}>Nama pemilik</Text>
          <TextInput
            style={styles.input}
            value={namaPemilik}
            onChangeText={setNamaPemilik}
            placeholder="Contoh: Budi Santoso"
            maxLength={100}
          />

          <Text style={styles.label}>No. telepon</Text>
          <TextInput
            style={styles.input}
            value={telepon}
            onChangeText={setTelepon}
            placeholder="Contoh: 0812 3456 7890"
            keyboardType="phone-pad"
            maxLength={20}
          />

          <Pressable style={styles.toggleRow} onPress={() => setAktif((v) => !v)}>
            <Text style={styles.label}>Tenant aktif</Text>
            <Ionicons name={aktif ? 'checkbox' : 'square-outline'} size={20} color="#1f2937" />
          </Pressable>

          {item ? (
            <Text style={styles.kategori}>Kantin: {item.nama_lokasi}</Text>
          ) : (
            <>
              <Text style={styles.label}>Kantin</Text>
              <View style={styles.chipRow}>
                {lokasi.map((l) => (
                  <Pressable
                    key={l.id}
                    style={[styles.chip, lokasiPilih === l.id && styles.chipActive]}
                    onPress={() => setLokasiPilih(l.id)}
                  >
                    <Text style={[styles.chipText, lokasiPilih === l.id && styles.chipTextActive]}>
                      {l.nama_lokasi}
                    </Text>
                  </Pressable>
                ))}
              </View>
            </>
          )}

          {simpanErr ? <Text style={styles.error}>{simpanErr}</Text> : null}

          <View style={styles.actions}>
            <Pressable style={[styles.btn, styles.btnGhost]} onPress={onTutup} disabled={menyimpan}>
              <Text style={styles.btnGhostText}>Batal</Text>
            </Pressable>
            <Pressable style={[styles.btn, styles.btnSolid]} onPress={simpan} disabled={menyimpan}>
              <Text style={styles.btnSolidText}>{menyimpan ? 'Menyimpan...' : 'Simpan'}</Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: '#fff' },
  content: { paddingHorizontal: 20, paddingBottom: 32, gap: 12 },
  header: { flexDirection: 'row', alignItems: 'flex-start', gap: 12, paddingTop: 8 },
  headerText: { flex: 1, gap: 2 },
  title: { fontSize: 20, fontWeight: '700', color: '#111827' },
  sub: { fontSize: 13, color: '#4b5563' },
  addBtn: {
    alignSelf: 'flex-end',
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    borderWidth: 1,
    borderColor: '#1f2937',
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 8,
  },
  addText: { fontSize: 13, fontWeight: '600', color: '#111827' },
  searchRow: { flexDirection: 'row', gap: 10, alignItems: 'center' },
  searchBox: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 10,
    paddingHorizontal: 12,
    minHeight: 44,
  },
  searchInput: { flex: 1, fontSize: 14, color: '#111827', paddingVertical: 8 },
  filterBtn: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 10,
    paddingHorizontal: 14,
    minHeight: 44,
  },
  filterText: { fontSize: 14, color: '#374151' },
  loading: { marginVertical: 24 },
  error: { color: '#dc2626' },
  cardRow: { flexDirection: 'row', gap: 8 },
  infoCard: {
    flex: 1,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 12,
    padding: 10,
    gap: 4,
  },
  infoLabel: { fontSize: 12, color: '#4b5563' },
  infoValue: { fontSize: 24, fontWeight: '700', color: '#111827' },
  infoCaption: { fontSize: 11, color: '#6b7280' },
  listHeader: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginTop: 8 },
  section: { fontSize: 16, fontWeight: '600', color: '#111827' },
  count: { fontSize: 13, color: '#6b7280' },
  filterInfo: { fontSize: 12, color: '#4b5563' },
  tableHead: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: '#f3f4f6',
    borderRadius: 8,
    paddingVertical: 10,
    paddingHorizontal: 8,
  },
  th: { fontSize: 11, fontWeight: '600', color: '#374151' },
  colNama: { flex: 1.6 },
  colPemilik: { flex: 1.3 },
  colKantin: { flex: 1 },
  colStatus: { flex: 1, alignItems: 'flex-start' },
  colAksi: { flex: 0.9, alignItems: 'flex-end' },
  empty: { textAlign: 'center', color: '#6b7280', paddingVertical: 16 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    borderBottomWidth: 1,
    borderBottomColor: '#e5e7eb',
    paddingVertical: 12,
    paddingHorizontal: 4,
  },
  namaCell: { flexDirection: 'row', alignItems: 'center', gap: 8, paddingRight: 4 },
  thumb: {
    width: 36,
    height: 36,
    borderRadius: 6,
    backgroundColor: '#f3f4f6',
    alignItems: 'center',
    justifyContent: 'center',
  },
  namaText: { flex: 1, gap: 2 },
  namaTenant: { fontSize: 13, fontWeight: '600', color: '#111827' },
  kategori: { fontSize: 11, color: '#6b7280' },
  pemilik: { fontSize: 12, color: '#111827' },
  kantin: { fontSize: 12, color: '#374151' },
  badge: {
    fontSize: 11,
    color: '#374151',
    backgroundColor: '#e5e7eb',
    borderRadius: 6,
    paddingHorizontal: 6,
    paddingVertical: 2,
    overflow: 'hidden',
  },
  badgeNonaktif: { backgroundColor: '#f3f4f6', color: '#b45309' },
  aksiRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'flex-end', gap: 10 },
  pagination: { flexDirection: 'row', justifyContent: 'center', alignItems: 'center', gap: 8, marginTop: 8 },
  pageBtn: {
    minWidth: 34,
    height: 34,
    borderRadius: 6,
    borderWidth: 1,
    borderColor: '#d1d5db',
    alignItems: 'center',
    justifyContent: 'center',
  },
  pageBtnActive: { backgroundColor: '#e5e7eb' },
  pageBtnDisabled: { borderColor: '#f3f4f6' },
  pageText: { fontSize: 13, color: '#374151' },
  pageTextActive: { fontWeight: '700', color: '#111827' },
  pageEllipsis: { fontSize: 13, color: '#6b7280', paddingHorizontal: 4 },
  info: {
    flexDirection: 'row',
    gap: 10,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 12,
    padding: 14,
    marginTop: 8,
  },
  infoTitle: { fontSize: 14, fontWeight: '600', color: '#111827' },
  infoBody: { fontSize: 13, color: '#4b5563' },
  infoText: { flex: 1, gap: 2 },
  backdrop: { flex: 1, backgroundColor: 'rgba(0,0,0,0.35)', justifyContent: 'center', padding: 20 },
  sheet: { backgroundColor: '#fff', borderRadius: 14, padding: 18, gap: 10 },
  sheetTitle: { fontSize: 16, fontWeight: '700', color: '#111827' },
  sheetItem: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingVertical: 10,
    borderBottomWidth: 1,
    borderBottomColor: '#f3f4f6',
  },
  sheetText: { fontSize: 14, color: '#374151' },
  sheetTextActive: { fontWeight: '700', color: '#111827' },
  label: { fontSize: 13, color: '#374151', marginTop: 4 },
  input: {
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 10,
    fontSize: 14,
    color: '#111827',
  },
  chipRow: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: { borderWidth: 1, borderColor: '#d1d5db', borderRadius: 8, paddingHorizontal: 10, paddingVertical: 6 },
  chipActive: { borderColor: '#1f2937', backgroundColor: '#f3f4f6' },
  chipText: { fontSize: 13, color: '#374151' },
  chipTextActive: { fontWeight: '600', color: '#111827' },
  actions: { flexDirection: 'row', justifyContent: 'flex-end', gap: 10, marginTop: 6 },
  btn: { borderRadius: 8, paddingHorizontal: 16, paddingVertical: 10 },
  btnGhost: { borderWidth: 1, borderColor: '#d1d5db' },
  btnGhostText: { fontSize: 14, color: '#374151' },
  btnSolid: { backgroundColor: '#1f2937' },
  btnSolidText: { fontSize: 14, fontWeight: '600', color: '#fff' },
  toggleRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginTop: 4 },
});
