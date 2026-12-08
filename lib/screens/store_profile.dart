import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';

class StoreProfilePage extends StatefulWidget {
  const StoreProfilePage({super.key});

  @override
  State<StoreProfilePage> createState() => _StoreProfilePageState();
}

class _StoreProfilePageState extends State<StoreProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();

  Map<String, dynamic>? _store;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _tokoSaya() async {
    final request = context.read<CookieRequest>();
    final url = '$baseUrl/toko/api/pemilik/buka/';

    void beriPesan(String pesan) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(pesan)));
    }

    try {
      final status = await request.get(url);
      if (!mounted) return;

      if (status is! Map || status['success'] != true) {
        beriPesan('Status toko tidak bisa dimuat. Pastikan kamu sudah masuk.');
        return;
      }

      final username = status['username'] as String;

      if (status['has_store'] == true) {
        _usernameController.text = username;
        await _loadStore();
        return;
      }

      final formKey = GlobalKey<FormState>();
      final data = <String, String>{};
      const kolom = {
        'name': 'Nama toko',
        'city': 'Kota',
        'description': 'Deskripsi toko',
        'whatsapp_number': 'No. WhatsApp',
      };

      final lanjut = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Buka toko'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final field in kolom.entries)
                    TextFormField(
                      decoration: InputDecoration(labelText: field.value),
                      keyboardType: field.key == 'whatsapp_number'
                          ? TextInputType.phone
                          : TextInputType.text,
                      maxLength: field.key == 'description'
                          ? 300
                          : field.key == 'whatsapp_number'
                          ? 20
                          : null,
                      validator: (value) {
                        if (field.key != 'description' &&
                            (value ?? '').trim().isEmpty) {
                          return '${field.value} perlu diisi.';
                        }
                        return null;
                      },
                      onSaved: (value) =>
                          data[field.key] = (value ?? '').trim(),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                formKey.currentState!.save();
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Buka toko'),
            ),
          ],
        ),
      );

      if (lanjut != true || !mounted) return;

      final hasil = await request.post(url, {
        ...data,
        'csrfmiddlewaretoken': status['csrfmiddlewaretoken'] as String,
      });
      if (!mounted) return;

      if (hasil is Map && hasil['success'] == true) {
        beriPesan('Toko berhasil dibuka.');
        _usernameController.text = username;
        await _loadStore();
      } else {
        beriPesan(
          hasil is Map
              ? (hasil['message'] ?? 'Periksa kembali isian toko.').toString()
              : 'Respons buka toko tidak dikenali.',
        );
      }
    } catch (_) {
      beriPesan('Status toko belum bisa dipastikan. Coba buka Toko saya lagi.');
    }
  }

  Future<void> _loadStore() async {
    if (_loading || !_formKey.currentState!.validate()) return;

    final username = _usernameController.text.trim();
    final request = context.read<CookieRequest>();

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
      _store = null;
    });

    try {
      // Mengambil profil toko melalui Django REST Framework.
      final dynamic response = await request
          .get('$baseUrl/toko/api/${Uri.encodeComponent(username)}/')
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response is Map &&
          response['success'] == true &&
          response['store'] is Map) {
        setState(() {
          _store = Map<String, dynamic>.from(response['store'] as Map);
        });
      } else {
        setState(() {
          _error = 'Data toko tidak tersedia. Periksa username pemilik toko.';
        });
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error =
            'Toko belum dapat dimuat. Pastikan username benar '
            'dan server Django dapat diakses, lalu coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _lihatSizeChart() async {
    String inputBrand = '';

    final brand = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cari size chart'),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama brand'),
          onChanged: (value) => inputBrand = value,
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, inputBrand.trim()),
            child: const Text('Cari'),
          ),
        ],
      ),
    );

    if (!mounted || brand == null || brand.isEmpty) return;

    final url = Uri.parse('$baseUrl/toko/size-chart/json/')
        .replace(queryParameters: {'brand': brand});

    try {
      final data = await context
          .read<CookieRequest>()
          .get(url.toString())
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;
      if (data is! Map ||
          data['success'] != true ||
          data['size_charts'] is! List) {
        throw const FormatException('Respons size chart tidak sesuai.');
      }

      final rows = data['size_charts'] as List;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Size chart: $brand'),
          scrollable: true,
          content: rows.isEmpty
              ? const Text('Belum ada ukuran untuk brand ini.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final row in rows.whereType<Map>())
                      ListTile(
                        title: Text("Ukuran: ${row['size']}"),
                        subtitle: Text(
                          "Dada: ${row['chest_cm']} cm\n"
                          "Panjang: ${row['length_cm']} cm",
                        ),
                      ),
                  ],
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Size chart gagal dimuat. Coba lagi.')),
      );
    }
  }

  Future<void> _editToko(Map<String, dynamic> store) async {
    final form = store['edit_form'];
    if (form is! Map) return;

    const labels = {
      'name': 'Nama toko',
      'city': 'Kota',
      'description': 'Deskripsi toko',
      'whatsapp_number': 'No. WhatsApp',
    };

    final values = <String, String>{
      for (final key in labels.keys) key: form[key]?.toString() ?? '',
    };

    final request = context.read<CookieRequest>();
    final simpan = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profil toko'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in labels.entries)
              TextFormField(
                initialValue: values[field.key],
                decoration: InputDecoration(labelText: field.value),
                maxLines: field.key == 'description' ? 3 : 1,
                maxLength: switch (field.key) {
                  'description' => 300,
                  'whatsapp_number' => 20,
                  _ => null,
                },
                keyboardType: field.key == 'whatsapp_number'
                    ? TextInputType.phone
                    : null,
                onChanged: (value) => values[field.key] = value,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (!mounted || simpan != true) return;

    final username = Uri.encodeComponent(store['username'].toString());
    String pesan;

    try {
      final hasil = await request
          .post('$baseUrl/toko/$username/edit/', {
            ...values,
            'csrfmiddlewaretoken': form['csrfmiddlewaretoken'].toString(),
          })
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (hasil is Map && hasil['success'] == true && hasil['store'] is Map) {
        final terbaru = Map<String, dynamic>.from(hasil['store'] as Map);
        // Pertahankan form pemilik untuk pengeditan berikutnya.
        terbaru['edit_form'] = {
          for (final key in labels.keys) key: terbaru[key],
          'csrfmiddlewaretoken': form['csrfmiddlewaretoken'],
        };
        setState(() => _store = terbaru);
        pesan = 'Profil toko berhasil diperbarui.';
      } else {
        final errors = hasil is Map ? hasil['errors'] : null;
        pesan = errors is Map && errors.isNotEmpty
            ? 'Periksa isian: ${errors.keys.map((k) => labels[k] ?? k).join(', ')}.'
            : 'Profil toko gagal disimpan.';
      }
    } catch (_) {
      pesan = 'Belum bisa memastikan perubahan tersimpan. Cari ulang tokomu.';
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _tutupToko(Map<String, dynamic> store) async {
  if (_loading) return;

  final request = context.read<CookieRequest>();
  final username = store['username'] as String;
  final form = store['edit_form'];
  final token = form is Map ? form['csrfmiddlewaretoken'] : null;

  if (token is! String || token.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Muat ulang Toko saya sebelum menutup toko.')),
    );
    return;
  }

  final setuju = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Tutup ${store['name']}?'),
      content: const Text(
        'Profil toko akan dihapus dan status seller dinonaktifkan. '
        'Listing tetap tersimpan, tetapi tidak tampil di katalog.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Ya, tutup toko'),
        ),
      ],
    ),
  );

  if (!mounted || setuju != true) return;

  setState(() => _loading = true);
  try {
    final hasil = await request.post(
      '$baseUrl/toko/${Uri.encodeComponent(username)}/tutup/',
      {'csrfmiddlewaretoken': token},
    );

    if (!mounted) return;
    final berhasil = hasil is Map && hasil['success'] == true;
    if (berhasil) {
      _usernameController.clear();
      setState(() {
        _store = null;
        _error = null;
      });
    }

    final pesan = hasil is Map ? hasil['message']?.toString() : null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan ?? 'Penutupan toko belum terkonfirmasi.')),
    );
  } catch (_) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cek kembali status toko lewat Toko saya.')),
    );
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}

  Widget _buildStoreCard(Map<String, dynamic> store) {
    final theme = Theme.of(context);
    final counts = store['counts'];
    final available = counts is Map ? counts['tersedia'] ?? 0 : 0;
    final sold = counts is Map ? counts['terjual'] ?? 0 : 0;

    final name = store['name']?.toString() ?? 'Toko';
    final username = store['username']?.toString() ?? '';
    final city = store['city']?.toString() ?? '';
    final description = store['description']?.toString() ?? '';
    final joined = store['joined_display']?.toString() ?? '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.storefront_outlined,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('@$username'),
            if (store['edit_form'] is Map) ...[
              OutlinedButton.icon(
                onPressed: () => _editToko(store),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profil toko'),
              ),
              TextButton.icon(
                onPressed: _loading ? null : () => _tutupToko(store),
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Tutup toko'),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Kota: ${city.isEmpty ? "Belum diisi" : city}'),
            if (joined.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Bergabung sejak $joined'),
            ],
            const Divider(height: 32),
            Text('Tentang toko', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              description.isEmpty
                  ? 'Pemilik belum menambahkan deskripsi toko.'
                  : description,
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('$available produk tersedia')),
                Chip(label: Text('$sold produk terjual')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Toko')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Kenali toko pilihanmu',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _loading ? null : _tokoSaya,
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Toko saya'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _lihatSizeChart,
                icon: const Icon(Icons.straighten),
                label: const Text('Lihat size chart per brand'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Cari menggunakan username pemilik untuk melihat '
                'profil dan ringkasan produk tokonya.',
              ),
              const SizedBox(height: 24),
              Form(
                key: _formKey,
                child: TextFormField(
                  controller: _usernameController,
                  enabled: !_loading,
                  autocorrect: false,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Username pemilik toko',
                    hintText: 'Masukkan username tanpa @',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Isi username pemilik toko terlebih dahulu.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _loadStore(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loading ? null : _loadStore,
                icon: const Icon(Icons.search),
                label: Text(_loading ? 'Memuat toko...' : 'Lihat toko'),
              ),
              const SizedBox(height: 24),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.info_outline),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        TextButton(
                          onPressed: _loadStore,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_store != null)
                _buildStoreCard(_store!)
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Icon(Icons.storefront_outlined, size: 64),
                      SizedBox(height: 16),
                      Text(
                        'Temukan toko preloved favoritmu',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
