import { Ionicons } from '@expo/vector-icons';
import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { ApiError, clearToken, getToken, ownerFetch } from '../../lib/auth';

type LokasiRingkasan = {
  lokasi_id: string;
  nama_lokasi: string;
  is_utama: boolean;
  pengunjung_hari_ini: number;
  pengunjung_kemarin: number;
  persen_perubahan: number;
};

type Dashboard = {
  tanggal: string;
  total_pengunjung_hari_ini: number;
  total_pengunjung_kemarin: number;
  persen_perubahan: number;
  lokasi: LokasiRingkasan[];
};

export default function Dashboard() {
  const [data, setData] = useState<Dashboard | null>(null);
  const [selected, setSelected] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    (async () => {
      let token: string | null;
      try {
        token = await getToken();
      } catch {
        if (active) setError('Penyimpanan aman tidak dapat diakses');
        return;
      }
      if (!token) {
        router.replace('/login');
        return;
      }
      try {
        const res = await ownerFetch<Dashboard>('/api/v1/owner/dashboard');
        if (active) setData(res);
      } catch (e) {
        if (!active) return;
        if (e instanceof ApiError && e.status === 401) {
          await clearToken();
          router.replace('/login');
          return;
        }
        setError(e instanceof ApiError ? e.message : 'Tidak dapat terhubung ke server');
      }
    })();
    return () => {
      active = false;
    };
  }, []);

  const lokasi = data?.lokasi ?? [];
  const aktifId = selected ?? lokasi.find((l) => l.is_utama)?.lokasi_id ?? lokasi[0]?.lokasi_id;
  const urut = [...lokasi].sort((a, b) => Number(b.lokasi_id === aktifId) - Number(a.lokasi_id === aktifId));
  const aktif = lokasi.find((l) => l.lokasi_id === aktifId) ?? null;
  const tampil = aktif && { total: aktif.pengunjung_hari_ini, persen: aktif.persen_perubahan };

  return (
    <SafeAreaView style={styles.safe} edges={['top']}>
      <ScrollView contentContainerStyle={styles.content}>
        <View style={styles.topBar}>
          <Ionicons name="menu-outline" size={26} color="#1f2937" />
          <View style={styles.topIcons}>
            <Ionicons name="chatbubble-ellipses-outline" size={24} color="#1f2937" />
            <Ionicons name="notifications-outline" size={24} color="#1f2937" />
          </View>
        </View>

        <Text style={styles.greeting}>Selamat pagi,</Text>
        <Text style={styles.name}>Pengelola Kantin</Text>
        <Text style={styles.org}>Universitas Bhayangkara</Text>

        <Text style={styles.section}>Pilih Kantin</Text>
        {error ? <Text style={styles.error}>{error}</Text> : null}
        {!data && !error ? <ActivityIndicator style={styles.loading} /> : null}

        {data ? (
          <View style={styles.pickRow}>
            {urut.map((l) => {
              const aktifPilih = l.lokasi_id === aktifId;
              return (
                <Pressable
                  key={l.lokasi_id}
                  style={[styles.pickCard, aktifPilih && styles.pickCardActive]}
                  onPress={() => setSelected(l.lokasi_id)}
                >
                  <Ionicons name="business-outline" size={30} color="#374151" />
                  <View style={styles.pickText}>
                    <Text style={styles.pickName}>{l.nama_lokasi}</Text>
                    {aktifPilih ? <Text style={styles.badge}>Aktif</Text> : null}
                  </View>
                  <Ionicons name="chevron-forward" size={18} color="#374151" />
                </Pressable>
              );
            })}
          </View>
        ) : null}

        {data && tampil ? (
          <View style={styles.card}>
            <View style={styles.cardHeader}>
              <Text style={styles.cardTitle}>Total Pengunjung Hari Ini</Text>
              <View style={styles.dateRow}>
                <Ionicons name="calendar-outline" size={14} color="#6b7280" />
                <Text style={styles.dateText}>{formatTanggal(data.tanggal)}</Text>
              </View>
            </View>

            <View style={styles.bigRow}>
              <View style={styles.bigIcon}>
                <Ionicons name="people-outline" size={36} color="#374151" />
              </View>
              <View>
                <Text style={styles.bigNumber}>{formatAngka(tampil.total)}</Text>
                <Text style={styles.bigLabel}>pengunjung</Text>
                <Trend persen={tampil.persen} suffix="dibanding kemarin" />
              </View>
            </View>

            <View style={styles.divider} />

            <Text style={styles.cardSubtitle}>Ringkasan per Kantin</Text>
            <View style={styles.perKantinRow}>
              {urut.map((l, idx) => (
                <View
                  key={l.lokasi_id}
                  style={[styles.perKantin, idx > 0 && styles.perKantinBorder]}
                >
                  <Text style={styles.perKantinName}>{l.nama_lokasi}</Text>
                  <View style={styles.perKantinValue}>
                    <Ionicons name="people-outline" size={20} color="#374151" />
                    <Text style={styles.perKantinNumber}>{formatAngka(l.pengunjung_hari_ini)}</Text>
                  </View>
                  <Text style={styles.bigLabel}>pengunjung</Text>
                  <Trend persen={l.persen_perubahan} />
                </View>
              ))}
            </View>
          </View>
        ) : null}

        <Text style={styles.section}>Akses Cepat</Text>
        <QuickAccess
          icon="bar-chart-outline"
          title="Laporan"
          subtitle="Lihat ringkasan pengunjung"
          onPress={() => router.push('/laporan')}
        />
        <QuickAccess
          icon="storefront-outline"
          title="Tenant"
          subtitle="Kelola data tenant di kantin"
          onPress={() => router.push('/tenant')}
        />
        <QuickAccess
          icon="restaurant-outline"
          title="Meja & Kursi"
          subtitle="Kelola data meja dan kursi di kantin"
          onPress={() => router.push('/kelola')}
        />

        <Pressable style={styles.logout} onPress={logout}>
          <Text style={styles.logoutText}>Keluar</Text>
        </Pressable>
      </ScrollView>
    </SafeAreaView>
  );
}

async function logout() {
  await clearToken();
  router.replace('/login');
}

function Trend({ persen, suffix }: { persen: number; suffix?: string }) {
  const naik = persen >= 0;
  return (
    <View style={styles.trend}>
      <Ionicons name={naik ? 'arrow-up' : 'arrow-down'} size={12} color="#374151" />
      <Text style={styles.trendText}>
        {Math.abs(persen)}%{suffix ? ` ${suffix}` : ''}
      </Text>
    </View>
  );
}

function QuickAccess({
  icon,
  title,
  subtitle,
  onPress,
}: {
  icon: React.ComponentProps<typeof Ionicons>['name'];
  title: string;
  subtitle: string;
  onPress: () => void;
}) {
  return (
    <Pressable style={styles.quick} onPress={onPress}>
      <Ionicons name={icon} size={28} color="#374151" />
      <View style={styles.quickText}>
        <Text style={styles.quickTitle}>{title}</Text>
        <Text style={styles.quickSub}>{subtitle}</Text>
      </View>
      <Ionicons name="chevron-forward" size={18} color="#374151" />
    </Pressable>
  );
}

function formatAngka(n: number) {
  return n.toLocaleString('id-ID');
}

function formatTanggal(iso: string) {
  const d = new Date(`${iso}T00:00:00`);
  return d.toLocaleDateString('id-ID', { day: 'numeric', month: 'long', year: 'numeric' });
}

const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: '#fff' },
  content: { paddingHorizontal: 20, paddingBottom: 32, gap: 12 },
  topBar: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', paddingVertical: 8 },
  topIcons: { flexDirection: 'row', gap: 16 },
  greeting: { fontSize: 18, color: '#1f2937', marginTop: 12 },
  name: { fontSize: 26, fontWeight: '700', color: '#111827' },
  org: { fontSize: 15, color: '#4b5563' },
  section: { fontSize: 16, fontWeight: '600', color: '#111827', marginTop: 12 },
  loading: { marginVertical: 24 },
  error: { color: '#dc2626' },
  pickRow: { flexDirection: 'row', gap: 12 },
  pickCard: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 12,
    padding: 12,
  },
  pickCardActive: { borderColor: '#1f2937', borderWidth: 2 },
  pickText: { flex: 1, gap: 6 },
  pickName: { fontSize: 14, fontWeight: '600', color: '#111827' },
  badge: {
    alignSelf: 'flex-start',
    fontSize: 12,
    color: '#374151',
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 6,
    paddingHorizontal: 8,
    paddingVertical: 2,
    overflow: 'hidden',
  },
  card: {
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 14,
    padding: 16,
    gap: 12,
    marginTop: 8,
  },
  cardHeader: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 6 },
  cardTitle: { fontSize: 15, fontWeight: '600', color: '#111827' },
  cardSubtitle: { fontSize: 15, fontWeight: '600', color: '#111827' },
  dateRow: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  dateText: { fontSize: 13, color: '#6b7280' },
  bigRow: { flexDirection: 'row', alignItems: 'center', gap: 16 },
  bigIcon: {
    width: 84,
    height: 84,
    borderRadius: 42,
    backgroundColor: '#f3f4f6',
    alignItems: 'center',
    justifyContent: 'center',
  },
  bigNumber: { fontSize: 36, fontWeight: '700', color: '#111827' },
  bigLabel: { fontSize: 14, color: '#374151' },
  trend: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    alignSelf: 'flex-start',
    backgroundColor: '#f3f4f6',
    borderRadius: 6,
    paddingHorizontal: 8,
    paddingVertical: 4,
    marginTop: 6,
  },
  trendText: { fontSize: 12, color: '#374151' },
  divider: { height: 1, backgroundColor: '#e5e7eb' },
  perKantinRow: { flexDirection: 'row' },
  perKantin: { flex: 1, paddingHorizontal: 8, gap: 4 },
  perKantinBorder: { borderLeftWidth: 1, borderLeftColor: '#e5e7eb' },
  perKantinName: { fontSize: 13, color: '#374151' },
  perKantinValue: { flexDirection: 'row', alignItems: 'center', gap: 8, marginTop: 4 },
  perKantinNumber: { fontSize: 24, fontWeight: '700', color: '#111827' },
  quick: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 14,
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 12,
    padding: 14,
  },
  quickText: { flex: 1 },
  quickTitle: { fontSize: 16, fontWeight: '600', color: '#111827' },
  quickSub: { fontSize: 13, color: '#6b7280', marginTop: 2 },
  logout: { alignSelf: 'center', marginTop: 16, padding: 8 },
  logoutText: { color: '#2563eb', fontWeight: '600' },
});
