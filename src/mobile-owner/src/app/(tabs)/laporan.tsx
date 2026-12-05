import { StyleSheet, Text } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

export default function Laporan() {
  return (
    <SafeAreaView style={styles.safe}>
      <Text style={styles.title}>Laporan</Text>
      <Text style={styles.sub}>Segera hadir</Text>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: '#fff', alignItems: 'center', justifyContent: 'center' },
  title: { fontSize: 20, fontWeight: '700', color: '#111827' },
  sub: { color: '#6b7280', marginTop: 8 },
});
