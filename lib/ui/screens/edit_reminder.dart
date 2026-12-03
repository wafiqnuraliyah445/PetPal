import 'package:flutter/material.dart';
import '../utils/indonesian_ui_text.dart';
import 'package:provider/provider.dart';
import '../../data/models/reminder.dart';
import '../../viewmodels/reminder_vm.dart';
import '../../viewmodels/pet_vm.dart';

class EditReminderScreen extends StatefulWidget {
  final Reminder? reminder; // null for new reminder

  const EditReminderScreen({
    super.key,
    this.reminder,
  });

  @override
  State<EditReminderScreen> createState() => _EditReminderScreenState();
}

class _EditReminderScreenState extends State<EditReminderScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  
  late String _selectedPetId;
  late String _selectedType;
  late DateTime _selectedDateTime;
  late TimeOfDay _selectedTime;
  bool _isUrgent = false;
  
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final List<Map<String, dynamic>> _reminderTypes = [
    {'value': 'vaccination', 'label': 'Vaksinasi', 'icon': Icons.vaccines},
    {'value': 'grooming', 'label': 'Perawatan', 'icon': Icons.content_cut},
    {'value': 'medication', 'label': 'Pemberian Obat', 'icon': Icons.medication},
    {'value': 'checkup', 'label': 'Pemeriksaan Dokter Hewan', 'icon': Icons.local_hospital},
    {'value': 'training', 'label': 'Pelatihan', 'icon': Icons.school},
    {'value': 'other', 'label': 'Lainnya', 'icon': Icons.event},
  ];

  @override
  void initState() {
    super.initState();
    final petVM = context.read<PetVM>();
    
    if (widget.reminder != null) {
      // Editing existing reminder
      _titleController = TextEditingController(text: widget.reminder!.title);
      _descriptionController = TextEditingController(text: widget.reminder!.description);
      _selectedPetId = widget.reminder!.petId;
      _selectedType = widget.reminder!.type;
      _selectedDateTime = widget.reminder!.dateTime;
      _selectedTime = TimeOfDay.fromDateTime(widget.reminder!.dateTime);
      _isUrgent = widget.reminder!.isUrgent;
    } else {
      // New reminder
      _titleController = TextEditingController();
      _descriptionController = TextEditingController();
      _selectedPetId = petVM.pets.isNotEmpty ? petVM.pets[0].id : '';
      _selectedType = 'vaccination';
      _selectedDateTime = DateTime.now().add(const Duration(days: 1));
      _selectedTime = TimeOfDay(hour: 10, minute: 0);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  
Future<void> _saveReminder() async {
  if (!_formKey.currentState!.validate()) return;

  if (_isLoading) return;

  final reminderVM = context.read<ReminderVM>();
  final petVM = context.read<PetVM>();

  if (petVM.pets.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Silakan tambahkan hewan peliharaan terlebih dahulu.'),
      ),
    );
    return;
  }

  final matchingPets = petVM.pets.where(
    (pet) => pet.id == _selectedPetId,
  );

  if (matchingPets.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Silakan pilih hewan peliharaan yang valid.'),
      ),
    );
    return;
  }

  setState(() => _isLoading = true);

  final selectedPet = matchingPets.first;

  final dateTime = DateTime(
    _selectedDateTime.year,
    _selectedDateTime.month,
    _selectedDateTime.day,
    _selectedTime.hour,
    _selectedTime.minute,
  );

  final reminder = Reminder(
    id: widget.reminder?.id ?? '',
    petId: _selectedPetId,
    petName: selectedPet.name,
    title: _titleController.text.trim(),
    description: _descriptionController.text.trim(),
    dateTime: dateTime,
    type: _selectedType,
    isUrgent: _isUrgent,
    isCompleted: widget.reminder?.isCompleted ?? false,
  );

  bool success;

  try {
    success = widget.reminder == null
        ? await reminderVM.addReminder(reminder)
        : await reminderVM.updateReminder(reminder);
  } catch (e) {
    debugPrint('Failed to save reminder: $e');

    if (!mounted) return;

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Terjadi kesalahan saat menyimpan pengingat.'),
        backgroundColor: Color(0xFFFF5722),
      ),
    );
    return;
  }

  if (!mounted) return;

  setState(() => _isLoading = false);

  if (success) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.reminder == null
              ? 'Pengingat berhasil dibuat.'
              : 'Pengingat berhasil diperbarui.',
        ),
        backgroundColor: const Color(0xFF4CAF50),
      ),
    );

    Navigator.pop(context);
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          reminderVM.errorMessage ?? 'Gagal menyimpan pengingat.',
        ),
        backgroundColor: const Color(0xFFFF5722),
      ),
    );
  }
}

  
Future<void> _confirmDelete() async {
  if (widget.reminder == null || _isLoading) return;

  final confirm = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Hapus Pengingat?'),
      content: const Text(
        'Apakah Anda yakin ingin menghapus pengingat ini?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF5722),
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );

  if (!mounted || confirm != true) return;

  final reminderVM = context.read<ReminderVM>();

  setState(() => _isLoading = true);

  bool success;

  try {
    success = await reminderVM.deleteReminder(widget.reminder!.id);
  } catch (e) {
    debugPrint('Failed to delete reminder: $e');

    if (!mounted) return;

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Terjadi kesalahan saat menghapus pengingat.'),
        backgroundColor: Color(0xFFFF5722),
      ),
    );
    return;
  }

  if (!mounted) return;

  setState(() => _isLoading = false);

  if (success) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengingat berhasil dihapus.'),
        backgroundColor: Color(0xFF4CAF50),
      ),
    );

    Navigator.pop(context);
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          reminderVM.errorMessage ?? 'Gagal menghapus pengingat.',
        ),
        backgroundColor: const Color(0xFFFF5722),
      ),
    );
  }
}

 
Future<void> _selectDate() async {
  final date = await showDatePicker(
    context: context,
    initialDate: _selectedDateTime,
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(
      const Duration(days: 365 * 5),
    ),
  );

  if (!mounted || date == null) return;

  setState(() => _selectedDateTime = date);
}

Future<void> _selectTime() async {
  final time = await showTimePicker(
    context: context,
    initialTime: _selectedTime,
  );

  if (!mounted || time == null) return;

  setState(() => _selectedTime = time);
}

  String _formatDate(DateTime date) => IndonesianUiText.formatDate(date);

  @override
  Widget build(BuildContext context) {
    final isNewReminder = widget.reminder == null;
    final petVM = context.watch<PetVM>();
    
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: Text(isNewReminder ? 'Pengingat Baru' : 'Ubah Pengingat'),
        backgroundColor: const Color(0xFF0056B4),
        foregroundColor: Colors.white,
        actions: [
          if (!isNewReminder)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmDelete,
              tooltip: 'Hapus Pengingat',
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
              // Pet Selection
              if (petVM.pets.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFF5722)),
                  ),
                  child: const Text(
                    'Silakan tambahkan hewan peliharaan terlebih dahulu sebelum membuat pengingat.',
                    style: TextStyle(color: Color(0xFFFF5722)),
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                const Text(
                  'Hewan Peliharaan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E5E5)),
                  ),
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedPetId,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.pets, color: Color(0xFF0056B4)),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                    items: petVM.pets.map((pet) {
                      return DropdownMenuItem(
                        value: pet.id,
                        child: Text('${pet.name} (${IndonesianUiText.petValue(pet.type)})'),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() => _selectedPetId = value!),
                  ),
                ),
                const SizedBox(height: 24),

                // Reminder Type
                const Text(
                  'Jenis Pengingat',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _reminderTypes.map((type) {
                    final isSelected = _selectedType == type['value'];
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            type['icon'] as IconData,
                            size: 18,
                            color: isSelected ? Colors.white : const Color(0xFF0056B4),
                          ),
                          const SizedBox(width: 6),
                          Text(type['label'] as String),
                        ],
                      ),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedType = type['value'] as String);
                        }
                      },
                      selectedColor: const Color(0xFF0056B4),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : const Color(0xFF333333),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      side: BorderSide(
                        color: isSelected ? const Color(0xFF0056B4) : const Color(0xFFE5E5E5),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Title
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: 'Judul',
                    prefixIcon: const Icon(Icons.title, color: Color(0xFF0056B4)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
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
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Judul pengingat wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Description
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Deskripsi',
                    prefixIcon: const Icon(Icons.description, color: Color(0xFF0056B4)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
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
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),

                // Date and Time
                const Text(
                  'Tanggal & Waktu',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: _selectDate,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE5E5E5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today, color: Color(0xFF0056B4)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _formatDate(_selectedDateTime),
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _selectTime,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE5E5E5)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.access_time, color: Color(0xFF0056B4)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  IndonesianUiText.formatTime(_selectedTime.hour, _selectedTime.minute),
                                  style: const TextStyle(fontSize: 15),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Urgent Toggle
                Container(
                  decoration: BoxDecoration(
                    color: _isUrgent ? const Color(0xFFFFEBEE) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isUrgent ? const Color(0xFFFF5722) : const Color(0xFFE5E5E5),
                    ),
                  ),
                  child: SwitchListTile(
                    title: const Text(
                      'Tandai sebagai Mendesak',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('Pengingat dengan prioritas tinggi'),
                    value: _isUrgent,
                    onChanged: (value) => setState(() => _isUrgent = value),
                    activeThumbColor: const Color(0xFFFF5722),
                    secondary: Icon(
                      _isUrgent ? Icons.priority_high : Icons.notifications_outlined,
                      color: _isUrgent ? const Color(0xFFFF5722) : const Color(0xFF697282),
                    ),
                  ),
                ),
                const SizedBox(height: 40),

                // Save Button
                ElevatedButton(
                  onPressed: (_isLoading || petVM.pets.isEmpty) ? null : _saveReminder,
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
                      : Text(
                          isNewReminder ? 'Buat Pengingat' : 'Simpan Perubahan',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

