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
import QRCode from 'react-native-qrcode-svg';

import { ApiError, clearToken, getToken, ownerFetch, ownerRequest } from '../../lib/auth';
import { nomorHalaman } from '../../lib/pagination';

type Lokasi = { id: string; nama_lokasi: string; is_utama?: boolean };
type MejaItem = {
  id: string;
  lokasi_id: string;
  nama_lokasi: string;
  nomor_meja: string;
  kode_qr: string;
  kapasitas: number;
  aktif: boolean;
};
type LokasiResponse = { id: string; nama_lokasi: string; is_utama: boolean }[];

type Kategori = 'Meja' | 'Kursi';

const PER_HALAMAN = 6;

export default function Kelola() {
  const [lokasi, setLokasi] = useState<Lokasi[]>([]);
  const [lokasiId, setLokasiId] = useState<string | null>(null);
  const [daftar, setDaftar] = useState<MejaItem[]>([]);
  const [kategori, setKategori] = useState<Kategori>('Meja');
  const [cari, setCari] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [editor, setEditor] = useState<{ item: MejaItem | null } | null>(null);
  const [qrItem, setQrItem] = useState<MejaItem | null>(null);
  const [pilihLokasi, setPilihLokasi] = useState(false);
  const [halaman, setHalaman] = useState(1);

  const muat = useCallback(async () => {
    setError(null);
    try {
      const token = await getToken();
      if (!token) {
        router.replace('/login');
        return;
      }
      const [lokasiRes, mejaRes] = await Promise.all([
        ownerFetch<LokasiResponse>('/api/v1/owner/lokasi'),
        ownerFetch<MejaItem[]>('/api/v1/owner/meja'),
      ]);
      setLokasi(lokasiRes.map((l) => ({ id: l.id, nama_lokasi: l.nama_lokasi, is_utama: l.is_utama })));
      setDaftar(mejaRes);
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

  const lokasiAktif = lokasiId ?? lokasi.find((l) => l.is_utama)?.id ?? lokasi[0]?.id ?? null;
  const namaLokasiAktif = lokasi.find((l) => l.id === lokasiAktif)?.nama_lokasi ?? '-';

  const daftarTampil = useMemo(() => {
    const kata = cari.trim().toLowerCase();
    return daftar
      .filter((m) => m.lokasi_id === lokasiAktif)
      .filter((m) => !kata || m.nomor_meja.toLowerCase().includes(kata) || m.kode_qr.toLowerCase().includes(kata))
      .sort((a, b) => a.nomor_meja.localeCompare(b.nomor_meja, 'id', { numeric: true }));
  }, [daftar, lokasiAktif, cari]);

  const mejaAktif = daftarTampil.filter((m) => m.aktif);
  const totalKursi = mejaAktif.reduce((sum, m) => sum + m.kapasitas, 0);

  const totalHalaman = Math.max(1, Math.ceil(daftarTampil.length / PER_HALAMAN));
  const halamanAktif = Math.min(halaman, totalHalaman);
  const pageItems = daftarTampil.slice((halamanAktif - 1) * PER_HALAMAN, halamanAktif * PER_HALAMAN);

  useEffect(() => {
    setHalaman(1);
  }, [cari, lokasiAktif, kategori]);

  async function hapus(item: MejaItem) {
    Alert.alert('Hapus meja', `Hapus ${item.nomor_meja}?`, [
      { text: 'Batal', style: 'cancel' },
      {
        text: 'Hapus',
        style: 'destructive',
        onPress: async () => {
          try {
            await ownerRequest('DELETE', `/api/v1/owner/meja/${item.id}`);
            await muat();
          } catch (e) {
            Alert.alert('Gagal', e instanceof ApiError ? e.message : 'Tidak dapat menghapus meja');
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
            <Text style={styles.title}>Kelola Meja & Kursi</Text>
            <Text style={styles.sub}>Kelola data meja dan kursi di kantin Anda.</Text>
          </View>
        </View>

        <Pressable style={styles.addBtn} onPress={() => setEditor({ item: null })}>
          <Ionicons name="add" size={18} color="#111827" />
          <Text style={styles.addText}>Tambah Meja/Kursi</Text>
        </Pressable>

        <View style={styles.searchRow}>
          <View style={styles.searchBox}>
            <Ionicons name="search-outline" size={18} color="#6b7280" />
            <TextInput
              style={styles.searchInput}
              placeholder="Cari meja atau kursi..."
              placeholderTextColor="#9ca3af"
              value={cari}
              onChangeText={setCari}
            />
          </View>
          <Pressable style={styles.filterBtn} onPress={() => setPilihLokasi(true)}>
            <Ionicons name="filter-outline" size={16} color="#374151" />
            <Text style={styles.filterText}>Filter</Text>
          </Pressable>
        </View>

        <View style={styles.segment}>
          {(['Meja', 'Kursi'] as Kategori[]).map((k) => (
            <Pressable
              key={k}
              style={[styles.segmentItem, kategori === k && styles.segmentActive]}
              onPress={() => setKategori(k)}
            >
              <Text style={[styles.segmentText, kategori === k && styles.segmentTextActive]}>{k}</Text>
            </Pressable>
          ))}
        </View>

        {loading ? <ActivityIndicator style={styles.loading} /> : null}
        {error ? <Text style={styles.error}>{error}</Text> : null}

        {!loading && !error ? (
          <View style={styles.cardRow}>
            <InfoCard
              icon="grid-outline"
              label="Total Meja"
              value={String(mejaAktif.length)}
              caption="Meja aktif"
            />
            <InfoCard
              icon="people-outline"
              label="Total Kursi"
              value={String(totalKursi)}
              caption="Kursi aktif"
            />
            <InfoCard
              icon="location-outline"
              label="Lokasi Saat Ini"
              value={namaLokasiAktif}
              caption="Lokasi yang dipilih"
              small
            />
          </View>
        ) : null}

        {!loading && !error ? (
          <>
            <View style={styles.listHeader}>
              <Text style={styles.section}>Daftar {kategori}</Text>
              <Text style={styles.count}>
                {daftarTampil.length} {kategori === 'Meja' ? 'meja' : 'kursi'}
              </Text>
            </View>

            <View style={styles.tableHead}>
              <Text style={[styles.th, styles.colNama]}>Nama Meja</Text>
              <Text style={[styles.th, styles.colKap]}>Kapasitas</Text>
              <Text style={[styles.th, styles.colAksi]}>Aksi</Text>
            </View>

            {daftarTampil.length === 0 ? (
              <Text style={styles.empty}>Belum ada meja di kantin ini.</Text>
            ) : null}

            {pageItems.map((m) => (
              <View key={m.id} style={styles.row}>
                <View style={[styles.colNama, styles.namaCell]}>
                  <View style={styles.thumb}>
                    <Ionicons name="image-outline" size={18} color="#9ca3af" />
                  </View>
                  <View style={styles.namaText}>
                    <Text style={styles.namaMeja}>Meja {m.nomor_meja}</Text>
                    <Text style={styles.kode}>{m.kode_qr}</Text>
                  </View>
                </View>
                <View style={[styles.colKap, styles.kapRow]}>
                  <Ionicons name="people-outline" size={16} color="#374151" />
                  <Text style={styles.kapText}>{m.kapasitas} orang</Text>
                  {!m.aktif ? <Text style={styles.nonaktif}>Nonaktif</Text> : null}
                </View>
                <View style={[styles.colAksi, styles.aksiRow]}>
                  <Pressable onPress={() => setQrItem(m)} hitSlop={6}>
                    <Ionicons name="qr-code-outline" size={18} color="#374151" />
                  </Pressable>
                  <Pressable onPress={() => setEditor({ item: m })} hitSlop={6}>
                    <Ionicons name="create-outline" size={18} color="#374151" />
                  </Pressable>
                  <Pressable onPress={() => hapus(m)} hitSlop={6}>
                    <Ionicons name="trash-outline" size={18} color="#dc2626" />
                  </Pressable>
                </View>
              </View>
            ))}

            {totalHalaman > 1 ? (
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
                    <Text key={`e${i}`} style={styles.pageEllipsis}>...</Text>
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
            ) : null}
          </>
        ) : null}

        <View style={styles.info}>
          <Ionicons name="information-circle-outline" size={22} color="#374151" />
          <View style={styles.infoText}>
            <Text style={styles.infoTitle}>Informasi</Text>
            <Text style={styles.infoBody}>
              Kelola data meja dan kursi untuk memastikan ketersediaan dan kenyamanan pengunjung.
            </Text>
          </View>
        </View>
      </ScrollView>

      <PilihLokasiModal
        visible={pilihLokasi}
        lokasi={lokasi}
        aktifId={lokasiAktif}
        onPilih={(id) => {
          setLokasiId(id);
          setPilihLokasi(false);
        }}
        onTutup={() => setPilihLokasi(false)}
      />

      <EditorModal
        state={editor}
        lokasi={lokasi}
        lokasiAktif={lokasiAktif}
        onTutup={() => setEditor(null)}
        onSimpan={async () => {
          setEditor(null);
          await muat();
        }}
      />

      <QrModal item={qrItem} onTutup={() => setQrItem(null)} />
    </SafeAreaView>
  );
}

function InfoCard({
  icon,
  label,
  value,
  caption,
  small,
}: {
  icon: React.ComponentProps<typeof Ionicons>['name'];
  label: string;
  value: string;
  caption: string;
  small?: boolean;
}) {
  return (
    <View style={styles.infoCard}>
      <Ionicons name={icon} size={24} color="#374151" />
      <Text style={styles.infoLabel}>{label}</Text>
      <Text style={small ? styles.infoValueSmall : styles.infoValue} numberOfLines={1}>
        {value}
      </Text>
      <Text style={styles.infoCaption}>{caption}</Text>
    </View>
  );
}

function PilihLokasiModal({
  visible,
  lokasi,
  aktifId,
  onPilih,
  onTutup,
}: {
  visible: boolean;
  lokasi: Lokasi[];
  aktifId: string | null;
  onPilih: (id: string) => void;
  onTutup: () => void;
}) {
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onTutup}>
      <Pressable style={styles.backdrop} onPress={onTutup}>
        <View style={styles.sheet}>
          <Text style={styles.sheetTitle}>Pilih Lokasi</Text>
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
  lokasiAktif,
  onTutup,
  onSimpan,
}: {
  state: { item: MejaItem | null } | null;
  lokasi: Lokasi[];
  lokasiAktif: string | null;
  onTutup: () => void;
  onSimpan: () => Promise<void>;
}) {
  const item = state?.item ?? null;
  const [nomor, setNomor] = useState('');
  const [kapasitas, setKapasitas] = useState('4');
  const [lokasiPilih, setLokasiPilih] = useState<string | null>(null);
  const [simpanErr, setSimpanErr] = useState<string | null>(null);
  const [aktif, setAktif] = useState(true);
  const [menyimpan, setMenyimpan] = useState(false);

  useEffect(() => {
    if (!state) return;
    setNomor(item?.nomor_meja ?? '');
    setKapasitas(String(item?.kapasitas ?? 4));
    setLokasiPilih(item?.lokasi_id ?? lokasiAktif);
    setAktif(item?.aktif ?? true);
    setSimpanErr(null);
  }, [state, item, lokasiAktif]);

  async function simpan() {
    const kap = Number(kapasitas);
    if (!nomor.trim() || !lokasiPilih) {
      setSimpanErr('Nomor meja dan lokasi wajib diisi');
      return;
    }
    if (!Number.isInteger(kap) || kap < 1 || kap > 50) {
      setSimpanErr('Kapasitas harus 1 sampai 50 orang');
      return;
    }
    setMenyimpan(true);
    try {
      const body = { lokasi_id: lokasiPilih, nomor_meja: nomor.trim(), kapasitas: kap, aktif };
      if (item) {
        await ownerRequest('PUT', `/api/v1/owner/meja/${item.id}`, body);
      } else {
        await ownerRequest('POST', '/api/v1/owner/meja', body);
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
          <Text style={styles.sheetTitle}>{item ? 'Edit Meja' : 'Tambah Meja/Kursi'}</Text>

          <Text style={styles.label}>Nomor meja</Text>
          <TextInput style={styles.input} value={nomor} onChangeText={setNomor} placeholder="Contoh: 07" maxLength={10} />

          <Text style={styles.label}>Kapasitas kursi (orang)</Text>
          <TextInput
            style={styles.input}
            value={kapasitas}
            onChangeText={setKapasitas}
            keyboardType="number-pad"
            maxLength={2}
          />

          <Pressable style={styles.toggleRow} onPress={() => setAktif((v) => !v)}>
            <Text style={styles.label}>Meja aktif</Text>
            <Ionicons name={aktif ? 'checkbox' : 'square-outline'} size={20} color="#1f2937" />
          </Pressable>

          <Text style={styles.label}>Lokasi</Text>
          <View style={styles.chipRow}>
            {lokasi.map((l) => (
              <Pressable
                key={l.id}
                style={[styles.chip, lokasiPilih === l.id && styles.chipActive]}
                onPress={() => setLokasiPilih(l.id)}
              >
                <Text style={[styles.chipText, lokasiPilih === l.id && styles.chipTextActive]}>{l.nama_lokasi}</Text>
              </Pressable>
            ))}
          </View>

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

function QrModal({ item, onTutup }: { item: MejaItem | null; onTutup: () => void }) {
  return (
    <Modal visible={!!item} transparent animationType="fade" onRequestClose={onTutup}>
      <Pressable style={styles.backdrop} onPress={onTutup}>
        <View style={styles.sheet}>
          <Text style={styles.sheetTitle}>QR Meja {item?.nomor_meja}</Text>
          {item ? (
            <View style={styles.qrBox}>
              <QRCode value={item.kode_qr} size={200} />
            </View>
          ) : null}
          <Text style={styles.kode}>Kode: {item?.kode_qr}</Text>
        </View>
      </Pressable>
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
  segment: {
    flexDirection: 'row',
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 10,
    overflow: 'hidden',
  },
  segmentItem: { flex: 1, alignItems: 'center', paddingVertical: 10 },
  segmentActive: { backgroundColor: '#e5e7eb' },
  segmentText: { fontSize: 14, color: '#374151' },
  segmentTextActive: { fontWeight: '600', color: '#111827' },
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
  infoValueSmall: { fontSize: 15, fontWeight: '700', color: '#111827' },
  infoCaption: { fontSize: 11, color: '#6b7280' },
  listHeader: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginTop: 8 },
  section: { fontSize: 16, fontWeight: '600', color: '#111827' },
  count: { fontSize: 13, color: '#6b7280' },
  tableHead: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: '#f3f4f6',
    borderRadius: 8,
    paddingVertical: 10,
    paddingHorizontal: 10,
  },
  th: { fontSize: 12, fontWeight: '600', color: '#374151' },
  colNama: { flex: 1.6 },
  colKap: { flex: 1 },
  colAksi: { flex: 1.1, alignItems: 'flex-end' },
  empty: { textAlign: 'center', color: '#6b7280', paddingVertical: 16 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    borderBottomWidth: 1,
    borderBottomColor: '#e5e7eb',
    paddingVertical: 12,
    paddingHorizontal: 4,
  },
  namaCell: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  thumb: {
    width: 40,
    height: 40,
    borderRadius: 6,
    backgroundColor: '#f3f4f6',
    alignItems: 'center',
    justifyContent: 'center',
  },
  namaText: { flex: 1, gap: 2 },
  namaMeja: { fontSize: 14, fontWeight: '600', color: '#111827' },
  kode: { fontSize: 12, color: '#6b7280' },
  kapRow: { flexDirection: 'row', alignItems: 'center', gap: 4 },
  kapText: { fontSize: 13, color: '#374151' },
  nonaktif: { fontSize: 11, color: '#b45309' },
  aksiRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'flex-end', gap: 12 },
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
  qrBox: { alignItems: 'center', paddingVertical: 12 },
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
  toggleRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginTop: 4 },
});
