/// Indonesian labels and formatting helpers for the PetPal user interface.
///
/// These helpers translate display text only. Values stored in the database
/// (such as pet types, article categories, reminder types, and medication
/// frequencies) remain in their original format to preserve compatibility.
class IndonesianUiText {
  static const Map<String, String> _petValues = {
    'dog': 'Anjing',
    'cat': 'Kucing',
    'bird': 'Burung',
    'rabbit': 'Kelinci',
    'hamster': 'Hamster',
    'fish': 'Ikan',
    'other': 'Lainnya',
    'male': 'Jantan',
    'female': 'Betina',
  };

  static const Map<String, String> _articleCategories = {
    'all': 'Semua',
    'health': 'Kesehatan',
    'nutrition': 'Nutrisi',
    'training': 'Pelatihan',
    'grooming': 'Perawatan',
  };

  static const Map<String, String> _reminderTypes = {
    'vaccination': 'Vaksinasi',
    'grooming': 'Perawatan',
    'medication': 'Pemberian Obat',
    'checkup': 'Pemeriksaan Dokter Hewan',
    'training': 'Pelatihan',
    'other': 'Lainnya',
  };

  static const Map<String, String> _medicationFrequencies = {
    'once daily': '1 kali sehari',
    'twice daily': '2 kali sehari',
    'every 8 hours': 'Setiap 8 jam',
    'every 12 hours': 'Setiap 12 jam',
    'as needed': 'Sesuai kebutuhan',
  };

  static const Map<String, String> _severities = {
    'mild': 'Ringan',
    'moderate': 'Sedang',
    'severe': 'Berat',
  };

  static const Map<String, String> _vaccinationStatuses = {
    'given': 'Sudah Diberikan',
    'due': 'Jatuh Tempo',
    'overdue': 'Terlambat',
  };

  static const List<String> _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static String _lookup(Map<String, String> values, String value) {
    return values[value.trim().toLowerCase()] ?? value;
  }

  static String petValue(String value) => _lookup(_petValues, value);
  static String articleCategory(String value) => _lookup(_articleCategories, value);
  static String reminderType(String value) => _lookup(_reminderTypes, value);
  static String medicationFrequency(String value) => _lookup(_medicationFrequencies, value);
  static String severity(String value) => _lookup(_severities, value);
  static String vaccinationStatus(String value) => _lookup(_vaccinationStatuses, value);

  static String readTime(int minutes) => '$minutes menit baca';

  static String formatDate(DateTime date) {
    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  static String formatDateValue(String value) {
    final trimmed = value.trim();
    if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) return formatDate(parsed);
    }
    return value;
  }

  static String formatTime(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}.${minute.toString().padLeft(2, '0')}';
  }

  static String formatReminderDateTime(DateTime dateTime, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final date = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final today = DateTime(reference.year, reference.month, reference.day);
    final difference = date.difference(today).inDays;

    final dayLabel = switch (difference) {
      0 => 'Hari ini',
      1 => 'Besok',
      -1 => 'Kemarin',
      _ => formatDate(dateTime),
    };

    return '$dayLabel, ${formatTime(dateTime.hour, dateTime.minute)}';
  }

  static String veterinarianStatus(bool? isOpen) {
    return isOpen == true ? 'Buka' : isOpen == false ? 'Tutup' : 'Jam operasional tidak diketahui';
  }

  static String distance(String value) {
    return value
        .replaceAll(RegExp(r'\s+away$', caseSensitive: false), ' dari sini')
        .replaceAll(RegExp(r'\s+from here$', caseSensitive: false), ' dari sini');
  }
}
