import 'package:flutter/material.dart';
import '../utils/indonesian_ui_text.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/admin_vm.dart';
import '../../data/models/article.dart';

/// View: Admin Article Edit/Create Screen
/// Allows admin to create or edit articles
class AdminArticleEditScreen extends StatefulWidget {
  final Article? article; // If provided, we're editing; if null, we're creating

  const AdminArticleEditScreen({super.key, this.article});

  @override
  State<AdminArticleEditScreen> createState() => _AdminArticleEditScreenState();
}

class _AdminArticleEditScreenState extends State<AdminArticleEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _readTimeController = TextEditingController();
  
  String _selectedCategory = 'All';
  bool _isFeatured = false;
  String? _imageUrl;

  final List<String> _categories = ['All', 'Health', 'Nutrition', 'Training', 'Grooming'];

  @override
  void initState() {
    super.initState();
    if (widget.article != null) {
      _titleController.text = widget.article!.title;
      _contentController.text = widget.article!.content;
      _readTimeController.text = widget.article!.readTimeMinutes.toString();
      _selectedCategory = widget.article!.category;
      _isFeatured = widget.article!.isFeatured;
      _imageUrl = widget.article!.imageUrl;
    } else {
      // Set default read time for new articles
      _readTimeController.text = '5';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _readTimeController.dispose();
    super.dispose();
  }

  
Future<void> _handleSave() async {
  if (!_formKey.currentState!.validate()) {
    debugPrint('Validasi formulir gagal');
    return;
  }

  final adminVM = context.read<AdminVM>();

  try {
    // Periksa status admin terlebih dahulu.
    await adminVM.checkAdminStatus();

    if (!mounted) return;

    if (!adminVM.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akses admin diperlukan. Silakan masuk sebagai admin.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final readTime =
        int.tryParse(_readTimeController.text) ?? 5;

    debugPrint('Saving article...');
    debugPrint('Title: ${_titleController.text.trim()}');
    debugPrint('Category: $_selectedCategory');

    bool success;

    if (widget.article != null) {
      // Update artikel yang sudah ada.
      final updatedArticle = widget.article!.copyWith(
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        category: _selectedCategory,
        readTimeMinutes: readTime,
        isFeatured: _isFeatured,
        imageUrl: _imageUrl,
        updatedAt: DateTime.now(),
      );

      success = await adminVM.updateArticle(updatedArticle);
    } else {
      // Buat artikel baru.
      success = await adminVM.createArticle(
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        category: _selectedCategory,
        readTimeMinutes: readTime,
        isFeatured: _isFeatured,
        imageUrl: _imageUrl,
      );
    }

    // Widget mungkin sudah ditutup selama proses penyimpanan.
    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Artikel berhasil disimpan.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );

      // Periksa mounted lagi setelah menunggu.
      await Future.delayed(
        const Duration(milliseconds: 500),
      );

      if (!mounted) return;

      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            adminVM.errorMessage ??
                'Gagal menyimpan artikel. Silakan coba lagi.',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  } catch (e, stackTrace) {
    debugPrint('Error while saving article: $e');
    debugPrint('Stack trace: $stackTrace');

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Terjadi kesalahan saat menyimpan artikel.'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    final adminVM = context.watch<AdminVM>();

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: Text(widget.article == null ? 'Artikel Baru' : 'Ubah Artikel'),
        backgroundColor: const Color(0xFF0056B4),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: adminVM.isLoading ? null : _handleSave,
            tooltip: 'Simpan',
          ),
        ],
      ),
      body: adminVM.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title field
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Judul',
                        hintText: 'Masukkan judul artikel',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.title),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Judul artikel wajib diisi.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Category dropdown
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.category),
                      ),
                      items: _categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(IndonesianUiText.articleCategory(category)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedCategory = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    // Content field
                    TextFormField(
                      controller: _contentController,
                      maxLines: 15,
                      decoration: InputDecoration(
                        labelText: 'Isi Artikel',
                        hintText: 'Masukkan isi artikel',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Isi artikel wajib diisi.';
                        }
                        if (value.length < 50) {
                          return 'Isi artikel harus terdiri dari minimal 50 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Read time field
                    TextFormField(
                      controller: _readTimeController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Estimasi Waktu Baca (menit)',
                        hintText: '5',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.access_time),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Masukkan estimasi waktu baca.';
                        }
                        final num = int.tryParse(value);
                        if (num == null || num < 1) {
                          return 'Masukkan angka yang valid (minimal 1).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Image URL field (optional)
                    TextFormField(
                      initialValue: _imageUrl,
                      decoration: InputDecoration(
                        labelText: 'URL Gambar (opsional)',
                        hintText: 'https://example.com/image.jpg',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.image),
                      ),
                      onChanged: (value) {
                        _imageUrl = value.isEmpty ? null : value;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Featured checkbox
                    Card(
                      child: CheckboxListTile(
                        title: const Text('Artikel Pilihan'),
                        subtitle: const Text('Tampilkan artikel ini pada bagian artikel pilihan'),
                        value: _isFeatured,
                        onChanged: (value) {
                          setState(() {
                            _isFeatured = value ?? false;
                          });
                        },
                        activeColor: const Color(0xFF0056B4),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Save button
                    ElevatedButton(
                      onPressed: adminVM.isLoading ? null : _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0056B4),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Simpan Artikel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

