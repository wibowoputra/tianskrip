import { router } from 'expo-router';
import { useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  FlatList,
  Modal,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { ApiError, listOwnerSites, loginOwner, type OwnerSite } from '../lib/auth';

export default function LoginScreen() {
  const [sites, setSites] = useState<OwnerSite[]>([]);
  const [site, setSite] = useState<OwnerSite | null>(null);
  const [pickerOpen, setPickerOpen] = useState(false);
  const [siteQuery, setSiteQuery] = useState('');
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    listOwnerSites()
      .then(setSites)
      .catch(() => setError('Daftar kantin tidak dapat dimuat'));
  }, []);

  const filteredSites = useMemo(() => {
    const q = siteQuery.trim().toLowerCase();
    if (!q) return sites;
    return sites.filter(
      (s) => s.folder.toLowerCase().includes(q) || s.name.toLowerCase().includes(q),
    );
  }, [sites, siteQuery]);

  const canSubmit = site !== null && username.trim() !== '' && password !== '' && !loading;

  async function onSubmit() {
    if (!site) return;
    setError(null);
    setLoading(true);
    try {
      await loginOwner(site.folder, username.trim(), password);
      router.replace('/');
    } catch (e) {
      setError(e instanceof ApiError ? e.message : 'Tidak dapat terhubung ke server');
    } finally {
      setLoading(false);
    }
  }

  function pickSite(s: OwnerSite) {
    setSite(s);
    setSiteQuery('');
    setPickerOpen(false);
  }

  return (
    <SafeAreaView style={styles.safe}>
      <View style={styles.container}>
        <Text style={styles.title}>Kantin Owner</Text>
        <Text style={styles.subtitle}>Masuk sebagai pengelola kantin</Text>

        <Text style={styles.label}>Kantin</Text>
        <Pressable
          style={styles.input}
          onPress={() => setPickerOpen(true)}
          disabled={loading || sites.length === 0}
        >
          <Text style={site ? styles.selectedText : styles.placeholder}>
            {site ? `${site.name} (${site.folder})` : 'Pilih kantin'}
          </Text>
        </Pressable>

        <Text style={styles.label}>Username</Text>
        <TextInput
          style={styles.input}
          value={username}
          onChangeText={setUsername}
          autoCapitalize="none"
          autoCorrect={false}
          editable={!loading}
        />

        <Text style={styles.label}>Password</Text>
        <TextInput
          style={styles.input}
          value={password}
          onChangeText={setPassword}
          secureTextEntry
          editable={!loading}
          onSubmitEditing={onSubmit}
        />

        {error ? <Text style={styles.error}>{error}</Text> : null}

        <Pressable
          style={[styles.button, !canSubmit && styles.buttonDisabled]}
          onPress={onSubmit}
          disabled={!canSubmit}
        >
          {loading ? (
            <ActivityIndicator color="#fff" />
          ) : (
            <Text style={styles.buttonText}>Masuk</Text>
          )}
        </Pressable>
      </View>

      <Modal visible={pickerOpen} animationType="slide" onRequestClose={() => setPickerOpen(false)}>
        <SafeAreaView style={styles.safe}>
          <View style={styles.container}>
            <Text style={styles.title}>Pilih kantin</Text>
            <TextInput
              style={styles.input}
              placeholder="Cari kantin..."
              value={siteQuery}
              onChangeText={setSiteQuery}
              autoCapitalize="none"
              autoCorrect={false}
              autoFocus
            />
            <FlatList
              data={filteredSites}
              keyExtractor={(s) => s.folder}
              keyboardShouldPersistTaps="handled"
              ListEmptyComponent={<Text style={styles.subtitle}>Kantin tidak ditemukan</Text>}
              renderItem={({ item }) => (
                <Pressable style={styles.option} onPress={() => pickSite(item)}>
                  <Text style={styles.optionName}>{item.name}</Text>
                  <Text style={styles.optionFolder}>{item.folder}</Text>
                </Pressable>
              )}
            />
            <Pressable style={styles.buttonSecondary} onPress={() => setPickerOpen(false)}>
              <Text style={styles.buttonSecondaryText}>Tutup</Text>
            </Pressable>
          </View>
        </SafeAreaView>
      </Modal>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: '#fff' },
  container: { flex: 1, justifyContent: 'center', paddingHorizontal: 24, gap: 8 },
  title: { fontSize: 28, fontWeight: '700', color: '#1f2937' },
  subtitle: { fontSize: 14, color: '#6b7280', marginBottom: 16 },
  label: { fontSize: 13, color: '#374151', marginTop: 8 },
  input: {
    borderWidth: 1,
    borderColor: '#d1d5db',
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 10,
    fontSize: 16,
    justifyContent: 'center',
  },
  placeholder: { fontSize: 16, color: '#9ca3af' },
  selectedText: { fontSize: 16, color: '#1f2937' },
  option: {
    paddingVertical: 12,
    borderBottomWidth: 1,
    borderBottomColor: '#e5e7eb',
  },
  optionName: { fontSize: 16, color: '#1f2937' },
  optionFolder: { fontSize: 13, color: '#6b7280' },
  error: { color: '#dc2626', marginTop: 8 },
  button: {
    marginTop: 16,
    backgroundColor: '#2563eb',
    borderRadius: 8,
    paddingVertical: 14,
    alignItems: 'center',
  },
  buttonDisabled: { opacity: 0.5 },
  buttonText: { color: '#fff', fontSize: 16, fontWeight: '600' },
  buttonSecondary: {
    borderRadius: 8,
    paddingVertical: 14,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: '#d1d5db',
    marginBottom: 16,
  },
  buttonSecondaryText: { color: '#374151', fontSize: 16, fontWeight: '600' },
});
