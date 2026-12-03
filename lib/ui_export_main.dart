import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'data/models/pet.dart';
import 'data/models/reminder.dart';
import 'data/models/article.dart';
import 'viewmodels/auth_vm.dart';
import 'viewmodels/pet_vm.dart';
import 'viewmodels/reminder_vm.dart';
import 'viewmodels/health_vm.dart';
import 'viewmodels/navigation_vm.dart';
import 'viewmodels/vets_vm.dart';
import 'viewmodels/admin_vm.dart';
import 'viewmodels/articles_vm.dart';
import 'ui/screens/login.dart';
import 'ui/screens/signup.dart';
import 'ui/screens/admin_login.dart';
import 'ui/screens/admin_articles.dart';
import 'ui/screens/admin_article_edit.dart';
import 'ui/screens/home.dart';
import 'ui/screens/healthtracker.dart';
import 'ui/screens/edit_pet.dart';
import 'ui/screens/edit_reminder.dart';

/// Temporary entry point used only to capture PetPal screens.
/// The normal application entry point (lib/main.dart) is not changed.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? firebaseError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('PetPal UI export: Firebase initialized.');
  } catch (error) {
    firebaseError = error;
    debugPrint('PetPal UI export Firebase error: $error');
  }

  final requestedScreen = Uri.base.queryParameters['screen'] ?? 'login';
  runApp(PetPalExportApp(
    screen: requestedScreen,
    firebaseError: firebaseError,
  ));
}

class PetPalExportApp extends StatelessWidget {
  final String screen;
  final Object? firebaseError;

  const PetPalExportApp({
    super.key,
    required this.screen,
    this.firebaseError,
  });

  int get _tabIndex {
    switch (screen) {
      case 'tab-pets':
        return 1;
      case 'tab-map':
        return 2;
      case 'tab-reminders':
        return 3;
      case 'tab-health':
        return 4;
      case 'tab-articles':
        return 5;
      default:
        return 0;
    }
  }

  Widget _screenForRoute() {
    switch (screen) {
      case 'login':
        return const LoginScreen();
      case 'signup':
        return const SignUpScreen();
      case 'admin-login':
        return const AdminLoginScreen();
      case 'tab-home':
      case 'tab-pets':
      case 'tab-map':
      case 'tab-reminders':
      case 'tab-health':
      case 'tab-articles':
        return const PetContainer();
      case 'health-tracker':
        return const HealthTrackerContainer();
      case 'edit-pet':
        return EditPetScreen(pet: _samplePet());
      case 'edit-reminder':
        return EditReminderScreen(reminder: _sampleReminder());
      case 'admin-articles':
        return const AdminArticlesScreen();
      case 'admin-article-edit':
        return const AdminArticleEditScreen();
      default:
        return const LoginScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (firebaseError != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SelectableText(
                'Firebase initialization failed:\n$firebaseError',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthVM()),
        ChangeNotifierProvider<PetVM>(create: (_) => _ExportPetVM()),
        ChangeNotifierProvider<ReminderVM>(create: (_) => _ExportReminderVM()),
        ChangeNotifierProvider(create: (_) => HealthVM()),
        ChangeNotifierProvider(
          create: (_) => NavigationVM()..setCurrentIndex(_tabIndex),
        ),
        ChangeNotifierProvider(create: (_) => VetsVM()),
        ChangeNotifierProvider<AdminVM>(create: (_) => _ExportAdminVM()),
        ChangeNotifierProvider<ArticlesVM>(create: (_) => _ExportArticlesVM()),
      ],
      child: MaterialApp(
        title: 'PetPal UI Export',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.blue,
          fontFamily: 'Arimo',
        ),
        home: _screenForRoute(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.0),
          ),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Lets the admin-only screen render in this temporary visual preview.
/// This does not change admin permissions in the normal application.
class _ExportPetVM extends PetVM {
  @override
  List<Pet> get pets => [_samplePet()];

  @override
  Pet? get selectedPet => _samplePet();

  @override
  bool get hasPets => true;

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  void selectPet(Pet pet) {}

  @override
  Future<bool> updatePetHealthScore(String petId, int newHealthScore) async => true;
}

class _ExportReminderVM extends ReminderVM {
  @override
  List<Reminder> get reminders => [_sampleReminder()];

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  List<Reminder> getUpcomingReminders({int limit = 2}) =>
      [_sampleReminder()].take(limit).toList();
}

class _ExportArticlesVM extends ArticlesVM {
  @override
  List<Article> get articles {
    final category = selectedCategory ?? 'All';
    if (category == 'All') return _sampleArticles;
    return _sampleArticles.where((article) => article.category == category).toList();
  }

  @override
  List<Article> get featuredArticles =>
      _sampleArticles.where((article) => article.isFeatured).toList();

  @override
  bool get isLoading => false;
}

class _ExportAdminVM extends AdminVM {
  @override
  bool get isAdmin => true;

  @override
  bool get isLoading => false;

  @override
  List<Article> get articles => _sampleArticles;
}

final List<Article> _sampleArticles = [
  Article(
    id: 'ui-export-article-1',
    title: 'Tips Menjaga Kesehatan Hewan Peliharaan',
    content: 'Jaga kesehatan hewan dengan pemeriksaan rutin, nutrisi seimbang, vaksinasi, dan aktivitas fisik yang cukup.',
    category: 'Health',
    createdAt: DateTime(2026, 1, 10),
    updatedAt: DateTime(2026, 1, 10),
    readTimeMinutes: 5,
    isFeatured: true,
  ),
  Article(
    id: 'ui-export-article-2',
    title: 'Panduan Nutrisi untuk Kucing dan Anjing',
    content: 'Pilih makanan sesuai usia, ukuran tubuh, dan kebutuhan masing-masing hewan peliharaan.',
    category: 'Nutrition',
    createdAt: DateTime(2026, 1, 8),
    updatedAt: DateTime(2026, 1, 8),
    readTimeMinutes: 4,
    isFeatured: false,
  ),
];

Pet _samplePet() => Pet(
      id: 'ui-export-pet',
      name: 'Milo',
      breed: 'Domestic Shorthair',
      type: 'Cat',
      age: 2,
      weight: 4.5,
      gender: 'Jantan',
      dateOfBirth: '2024-01-15',
      microchipId: 'PETPAL-001',
      veterinarian: 'Dr. Andi',
      healthScore: 85,
      temperature: 38.5,
      heartRate: 90,
    );

Reminder _sampleReminder() => Reminder(
      id: 'ui-export-reminder',
      petId: 'ui-export-pet',
      petName: 'Milo',
      title: 'Vaksinasi rutin',
      description: 'Jadwal vaksinasi tahunan Milo',
      dateTime: DateTime.now().add(const Duration(days: 2)),
      type: 'vaccination',
      isCompleted: false,
      isUrgent: false,
    );
