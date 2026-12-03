import 'package:flutter/material.dart';
import '../utils/indonesian_ui_text.dart';
import 'package:provider/provider.dart';
import '../../data/models/pet.dart';
import '../../viewmodels/pet_vm.dart';

class EditPetScreen extends StatefulWidget {
  final Pet pet;

  const EditPetScreen({
    super.key,
    required this.pet,
  });

  @override
  State<EditPetScreen> createState() => _EditPetScreenState();
}

class _EditPetScreenState extends State<EditPetScreen> {
  late TextEditingController _nameController;
  late TextEditingController _breedController;
  late TextEditingController _ageController;
  late TextEditingController _weightController;
  late TextEditingController _microchipController;
  late TextEditingController _veterinarianController;
  late TextEditingController _dateOfBirthController;
  
  late String _selectedType;
  late String _selectedGender;
  
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.pet.name);
    _breedController = TextEditingController(text: widget.pet.breed);
    _ageController = TextEditingController(text: widget.pet.age.toString());
    _weightController = TextEditingController(text: widget.pet.weight.toString());
    _microchipController = TextEditingController(text: widget.pet.microchipId);
    _veterinarianController = TextEditingController(text: widget.pet.veterinarian);
    _dateOfBirthController = TextEditingController(text: widget.pet.dateOfBirth);
    _selectedType = widget.pet.type;
    // Normalisasi data lama berbahasa Indonesia ke nilai dropdown kanonis.
    // Dropdown memakai value 'Male'/'Female', sedangkan sebagian data lama
    // dapat tersimpan sebagai 'Jantan'/'Betina'.
    _selectedGender = _normalizeGender(widget.pet.gender);
  }

  String _normalizeGender(String gender) {
    switch (gender.trim().toLowerCase()) {
      case 'male':
      case 'jantan':
      case 'laki-laki':
      case 'laki laki':
        return 'Male';
      case 'female':
      case 'betina':
      case 'perempuan':
        return 'Female';
      default:
        // Jangan biarkan nilai kosong membuat DropdownButton error.
        // Nilai tak dikenal tetap dipertahankan dan akan ditambahkan ke opsi.
        return gender.trim().isEmpty ? 'Male' : gender.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _breedController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _microchipController.dispose();
    _veterinarianController.dispose();
    _dateOfBirthController.dispose();
    super.dispose();
  }

  Future<void> _savePet() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      final updatedPet = widget.pet.copyWith(
        name: _nameController.text,
        breed: _breedController.text,
        type: _selectedType,
        age: int.tryParse(_ageController.text) ?? widget.pet.age,
        weight: double.tryParse(_weightController.text) ?? widget.pet.weight,
        gender: _selectedGender,
        microchipId: _microchipController.text,
        veterinarian: _veterinarianController.text,
        dateOfBirth: _dateOfBirthController.text,
      );

      final petVM = context.read<PetVM>();
      final success = await petVM.updatePet(updatedPet);
      
      setState(() => _isLoading = false);
      
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data hewan peliharaan berhasil diperbarui.'),
              backgroundColor: Color(0xFF4CAF50),
            ),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(petVM.errorMessage ?? 'Gagal memperbarui data hewan peliharaan.'),
              backgroundColor: const Color(0xFFFF5722),
            ),
          );
        }
      }
    }
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Hewan Peliharaan?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus ${widget.pet.name}? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5722),
            ),
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              final petVM = context.read<PetVM>();
              final success = await petVM.deletePet(widget.pet.id);
              
              if (context.mounted) {
                Navigator.pop(context); // Close edit screen
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${widget.pet.name} berhasil dihapus.'),
                      backgroundColor: const Color(0xFF4CAF50),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(petVM.errorMessage ?? 'Gagal menghapus data hewan peliharaan.'),
                      backgroundColor: const Color(0xFFFF5722),
                    ),
                  );
                }
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: Text('Ubah Profil ${widget.pet.name}'),
        backgroundColor: const Color(0xFF0056B4),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _confirmDelete,
            tooltip: 'Hapus Hewan Peliharaan',
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pet Avatar
              Center(
                child: Stack(
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF16A8E), Color(0xFFCF3F67)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFF16A8E).withValues(alpha: 0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.pets,
                        size: 60,
                        color: Colors.white,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFF0056B4),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Ketuk untuk mengubah foto (segera hadir)',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF697282),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Basic Information Section
              _buildSectionTitle('Informasi Dasar'),
              const SizedBox(height: 16),
              
              _buildTextField(
                controller: _nameController,
                label: 'Nama Hewan Peliharaan',
                icon: Icons.pets,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Nama hewan peliharaan wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildDropdown(
                      value: _selectedType,
                      label: 'Jenis Hewan',
                      icon: Icons.category,
                      items: ['Dog', 'Cat', 'Bird', 'Rabbit', 'Hamster', 'Fish', 'Other'],
                      onChanged: (value) => setState(() => _selectedType = value!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDropdown(
                      value: _selectedGender,
                      label: 'Jenis Kelamin',
                      icon: Icons.wc,
                      items: ['Male', 'Female'],
                      onChanged: (value) => setState(() => _selectedGender = value!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildTextField(
                controller: _breedController,
                label: 'Ras',
                icon: Icons.info_outline,
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      controller: _ageController,
                      label: 'Usia (tahun)',
                      icon: Icons.cake,
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (int.tryParse(value) == null) {
                            return 'Masukkan usia yang valid.';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTextField(
                      controller: _weightController,
                      label: 'Berat Badan (kg)',
                      icon: Icons.monitor_weight,
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (double.tryParse(value) == null) {
                            return 'Masukkan berat badan yang valid.';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildTextField(
                controller: _dateOfBirthController,
                label: 'Tanggal Lahir',
                icon: Icons.calendar_today,
                readOnly: true,
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().subtract(Duration(days: (widget.pet.age * 365))),
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (date != null) {
                    setState(() {
                      _dateOfBirthController.text = 
                        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
                    });
                  }
                },
              ),
              
              const SizedBox(height: 32),

              // Medical Information Section
              _buildSectionTitle('Informasi Medis'),
              const SizedBox(height: 16),

              _buildTextField(
                controller: _microchipController,
                label: 'ID Microchip',
                icon: Icons.credit_card,
              ),
              const SizedBox(height: 16),

              _buildTextField(
                controller: _veterinarianController,
                label: 'Dokter Hewan',
                icon: Icons.local_hospital,
                maxLines: 2,
              ),

              const SizedBox(height: 40),

              // Save Button
              ElevatedButton(
                onPressed: _isLoading ? null : _savePet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4CAF50),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 3,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text(
                        'Simpan Perubahan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Color(0xFF333333),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
    bool readOnly = false,
    VoidCallback? onTap,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      readOnly: readOnly,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF0056B4)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0056B4), width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required String label,
    required IconData icon,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    // Pastikan initialValue muncul tepat satu kali di daftar item.
    // Ini juga menangani data lama yang memiliki opsi di luar daftar standar.
    final dropdownItems = <String>{...items, value}.toList();

    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF0056B4)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0056B4), width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      items: dropdownItems.map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(IndonesianUiText.petValue(item)),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }
}

