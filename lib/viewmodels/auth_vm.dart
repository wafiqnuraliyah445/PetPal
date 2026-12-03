import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Mengelola autentikasi pengguna menggunakan Firebase Authentication.
class AuthVM extends ChangeNotifier {
  FirebaseAuth? _auth;
  StreamSubscription<User?>? _authSubscription;

  bool _isLoading = false;
  String? _errorMessage;
  bool _firebaseInitialized = false;
  bool _disposed = false;

  AuthVM() {
    _initializeFirebase();
  }

  bool get isAuthenticated =>
      _firebaseInitialized && _auth?.currentUser != null;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  User? get currentUser => _auth?.currentUser;

  /// Menghubungkan ViewModel ke Firebase yang sudah diinisialisasi oleh main.dart.
  void _initializeFirebase() {
    if (_firebaseInitialized && _auth != null) return;

    try {
      if (Firebase.apps.isEmpty) {
        _firebaseInitialized = false;
        _errorMessage =
            'Firebase belum diinisialisasi. Silakan muat ulang aplikasi.';
        debugPrint('Firebase belum diinisialisasi saat AuthVM dibuat.');
        return;
      }

      _auth = FirebaseAuth.instance;
      _firebaseInitialized = true;
      _errorMessage = null;

      _authSubscription = _auth!.authStateChanges().listen(
        (User? user) {
          if (!_disposed) {
            notifyListeners();
          }
        },
        onError: (Object error) {
          debugPrint('Kesalahan pada aliran status autentikasi: $error');
        },
      );
    } catch (e, stackTrace) {
      _firebaseInitialized = false;
      _auth = null;
      _errorMessage =
          'Layanan autentikasi belum dapat diakses. Silakan coba kembali.';
      debugPrint('Gagal menginisialisasi Firebase Auth: $e');
      debugPrint('$stackTrace');
    }
  }

  bool _ensureFirebaseReady() {
    if (!_firebaseInitialized || _auth == null) {
      // Coba inisialisasi kembali jika AuthVM dibuat sebelum Firebase siap.
      _initializeFirebase();
    }

    if (_firebaseInitialized && _auth != null) {
      return true;
    }

    _errorMessage =
        'Layanan autentikasi belum siap. Silakan muat ulang aplikasi.';
    notifyListeners();
    return false;
  }

  void _startLoading() {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
  }

  bool _finishSuccess() {
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
    return true;
  }

  bool _finishFailure(String message) {
    _isLoading = false;
    _errorMessage = message;
    notifyListeners();
    return false;
  }

  bool _isKnownPluginCastError(Object error) {
    final message = error.toString();
    return message.contains('PigeonUserDetails') ||
        message.contains('type cast') ||
        message.contains('List<Object?>');
  }

  /// Memastikan Firebase telah memperbarui pengguna setelah gangguan plugin.
  Future<bool> _waitForUserWithEmail(String email) async {
    for (int attempt = 0; attempt < 5; attempt++) {
      final user = _auth?.currentUser;
      if (user?.email?.toLowerCase() == email.toLowerCase()) {
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    return false;
  }

  /// Membuat profil Firestore untuk pengguna baru atau memperbarui aktivitas login.
  /// Kegagalan menulis profil tidak membatalkan autentikasi Firebase yang berhasil.
  Future<void> _ensureUserProfile(User user, {String? name}) async {
    try {
      final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final existingProfile = await userRef.get();
      final normalizedName = (name ?? user.displayName ?? '').trim();

      final profileData = <String, dynamic>{
        'uid': user.uid,
        'email': user.email ?? '',
        'lastLoginAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (normalizedName.isNotEmpty) {
        profileData['name'] = normalizedName;
      }
      if (user.photoURL != null) {
        profileData['photoUrl'] = user.photoURL;
      }
      if (!existingProfile.exists) {
        profileData['createdAt'] = FieldValue.serverTimestamp();
      }

      await userRef.set(profileData, SetOptions(merge: true));
      debugPrint('✅ Profil Firestore siap untuk user ${user.uid}');
    } catch (e, stackTrace) {
      debugPrint('⚠️ Profil Firestore belum dapat disimpan: $e');
      debugPrint('$stackTrace');
    }
  }

  /// Masuk menggunakan alamat email dan kata sandi.
  Future<bool> login(String email, String password) async {
    if (!_ensureFirebaseReady()) {
      return false;
    }

    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return _finishFailure('Email dan kata sandi wajib diisi.');
    }

    _startLoading();

    try {
      final credential = await _auth!.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = credential.user ?? _auth!.currentUser;
      if (user != null) {
        await _ensureUserProfile(user);
      }

      return _finishSuccess();
    } on FirebaseAuthException catch (e) {
      debugPrint('Login FirebaseAuthException: ${e.code} - ${e.message}');
      return _finishFailure(_getErrorMessage(e.code));
    } catch (e, stackTrace) {
      debugPrint('Kesalahan saat login: $e');
      debugPrint('$stackTrace');

      // Beberapa versi plugin dapat melempar kesalahan konversi setelah
      // Firebase berhasil memperbarui currentUser. Pastikan emailnya cocok.
      if (_isKnownPluginCastError(e) &&
          await _waitForUserWithEmail(normalizedEmail)) {
        final user = _auth?.currentUser;
        if (user != null) {
          await _ensureUserProfile(user);
        }
        debugPrint('Login terverifikasi melalui Firebase currentUser.');
        return _finishSuccess();
      }

      return _finishFailure(
        'Terjadi kesalahan saat masuk. Periksa koneksi internet dan coba kembali.',
      );
    }
  }

  /// Membuat akun baru menggunakan email dan kata sandi.
  Future<bool> signUp(String name, String email, String password) async {
    if (!_ensureFirebaseReady()) {
      return false;
    }

    final normalizedName = name.trim();
    final normalizedEmail = email.trim();

    if (normalizedName.isEmpty ||
        normalizedEmail.isEmpty ||
        password.isEmpty) {
      return _finishFailure('Nama, email, dan kata sandi wajib diisi.');
    }

    _startLoading();

    try {
      final userCredential = await _auth!.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = userCredential.user;
      if (user != null && normalizedName.isNotEmpty) {
        try {
          await user.updateDisplayName(normalizedName);
          await user.reload();
        } catch (e) {
          // Akun sudah berhasil dibuat; kegagalan nama tampilan tidak
          // membatalkan proses registrasi.
          debugPrint('Nama tampilan gagal diperbarui: $e');
        }
      }

      final currentUser = _auth!.currentUser ?? user;
      if (currentUser != null) {
        await _ensureUserProfile(currentUser, name: normalizedName);
      }

      return _finishSuccess();
    } on FirebaseAuthException catch (e) {
      debugPrint('Kesalahan registrasi: ${e.code} - ${e.message}');
      return _finishFailure(_getErrorMessage(e.code));
    } catch (e, stackTrace) {
      debugPrint('Kesalahan saat registrasi: $e');
      debugPrint('$stackTrace');

      if (_isKnownPluginCastError(e) &&
          await _waitForUserWithEmail(normalizedEmail)) {
        final user = _auth?.currentUser;
        if (user != null && normalizedName.isNotEmpty) {
          try {
            await user.updateDisplayName(normalizedName);
            await user.reload();
          } catch (updateError) {
            debugPrint('Nama tampilan gagal diperbarui: $updateError');
          }
        }

        final currentUser = _auth?.currentUser ?? user;
        if (currentUser != null) {
          await _ensureUserProfile(currentUser, name: normalizedName);
        }

        return _finishSuccess();
      }

      return _finishFailure(
        'Terjadi kesalahan saat membuat akun. Silakan coba kembali.',
      );
    }
  }

  /// Mengirim tautan pengaturan ulang kata sandi ke alamat email pengguna.
  Future<bool> resetPassword(String email) async {
    if (!_ensureFirebaseReady()) {
      return false;
    }

    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      return _finishFailure('Masukkan alamat email terlebih dahulu.');
    }

    _startLoading();

    try {
      await _auth!.sendPasswordResetEmail(email: normalizedEmail);
      return _finishSuccess();
    } on FirebaseAuthException catch (e) {
      debugPrint('Kesalahan reset kata sandi: ${e.code} - ${e.message}');
      return _finishFailure(_getErrorMessage(e.code));
    } catch (e, stackTrace) {
      debugPrint('Kesalahan saat mengirim email pemulihan: $e');
      debugPrint('$stackTrace');
      return _finishFailure(
        'Email pemulihan belum dapat dikirim. Periksa koneksi internet dan coba kembali.',
      );
    }
  }

  /// Keluar dari akun yang sedang digunakan.
  Future<void> logout() async {
    if (!_firebaseInitialized || _auth == null) {
      _errorMessage =
          'Layanan autentikasi belum siap. Silakan muat ulang aplikasi.';
      notifyListeners();
      return;
    }

    _startLoading();

    try {
      await _auth!.signOut();
      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('Kesalahan saat keluar: $e');
      debugPrint('$stackTrace');
      _finishFailure('Gagal keluar dari akun. Silakan coba kembali.');
    }
  }

  /// Menghapus pesan kesalahan yang sedang ditampilkan.
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Mengubah kode kesalahan Firebase menjadi pesan Bahasa Indonesia.
  String _getErrorMessage(String code) {
    switch (code) {
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan kata sandi yang lebih kuat.';
      case 'email-already-in-use':
        return 'Alamat email ini sudah terdaftar.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'user-not-found':
        return 'Akun dengan alamat email tersebut tidak ditemukan.';
      case 'wrong-password':
        return 'Kata sandi yang dimasukkan tidak sesuai.';
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Email atau kata sandi tidak sesuai.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan. Hubungi administrator.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Silakan coba kembali nanti.';
      case 'operation-not-allowed':
        return 'Metode masuk menggunakan email dan kata sandi belum diaktifkan.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa koneksi Anda.';
      case 'invalid-verification-code':
        return 'Kode verifikasi tidak valid.';
      case 'invalid-verification-id':
        return 'ID verifikasi tidak valid.';
      case 'requires-recent-login':
        return 'Silakan masuk kembali sebelum melakukan tindakan ini.';
      case 'account-exists-with-different-credential':
        return 'Akun sudah terdaftar menggunakan metode masuk yang berbeda.';
      default:
        debugPrint('Kode kesalahan Firebase belum dipetakan: $code');
        return 'Autentikasi gagal. Silakan coba kembali.';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }
}
