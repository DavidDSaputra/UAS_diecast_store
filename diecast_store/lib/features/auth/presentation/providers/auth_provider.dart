import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/constants/google_auth_constants.dart';
import '../../../../core/services/secure_storage.dart';
import '../../data/repositories/auth_repository_impl.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  emailNotVerified,
  error,
}

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late final GoogleSignIn _googleSignIn;
  final AuthRepositoryImpl _repository = AuthRepositoryImpl();

  AuthStatus _status = AuthStatus.initial;
  User? _firebaseUser;
  String? _backendToken;
  String? _errorMessage;
  String? _tempEmail;
  String? _tempPassword;

  AuthStatus get status => _status;
  User? get firebaseUser => _firebaseUser;
  String? get backendToken => _backendToken;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _status == AuthStatus.loading;

  AuthProvider() {
    _googleSignIn = GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: GoogleAuthConstants.serverClientId,
    );
  }

  Future<void> initialize() async {
    final token = await SecureStorageService.getToken();
    final currentUser = _auth.currentUser;

    if (currentUser != null) {
      await currentUser.reload();
      _firebaseUser = _auth.currentUser;
    }

    if (token != null && _firebaseUser?.emailVerified == true) {
      _backendToken = token;
      _status = AuthStatus.authenticated;
    } else if (_firebaseUser != null && !(_firebaseUser?.emailVerified ?? true)) {
      _status = AuthStatus.emailNotVerified;
    } else if (token != null) {
      _backendToken = token;
      _status = AuthStatus.authenticated;
    } else {
      _status = AuthStatus.unauthenticated;
    }

    notifyListeners();
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _setLoading();

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      _firebaseUser = credential.user;
      await _firebaseUser?.updateDisplayName(name);
      await _firebaseUser?.sendEmailVerification();

      _tempEmail = email;
      _tempPassword = password;
      _status = AuthStatus.emailNotVerified;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_mapFirebaseError(e.code));
      return false;
    }
  }

  Future<bool> loginWithEmail({
    required String email,
    required String password,
  }) async {
    _setLoading();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      _firebaseUser = credential.user;

      if (!(_firebaseUser?.emailVerified ?? false)) {
        _status = AuthStatus.emailNotVerified;
        notifyListeners();
        return false;
      }

      return await _verifyTokenToBackend();
    } on FirebaseAuthException catch (e) {
      _setError(_mapFirebaseError(e.code));
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    _setLoading();
    try {
      if (!_supportsGoogleSignIn) {
        _setError('Login Google hanya didukung di Android, iOS, macOS, dan Web.');
        return false;
      }

      if (kIsWeb) {
        final userCred = await _auth.signInWithPopup(GoogleAuthProvider());
        _firebaseUser = userCred.user;
        return await _verifyTokenToBackend();
      }

      await _googleSignIn.signOut();
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _setError('Login Google dibatalkan');
        return false;
      }

      final googleAuth = await googleUser.authentication;
      if (googleAuth.accessToken == null && googleAuth.idToken == null) {
        _setError(
          'Google Sign-In gagal mengambil token. Cek konfigurasi Firebase Android, web client ID, dan SHA-1 debug.',
        );
        return false;
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCred = await _auth.signInWithCredential(credential);
      _firebaseUser = userCred.user;

      return await _verifyTokenToBackend();
    } on PlatformException catch (e) {
      _setError(_mapGooglePlatformError(e));
      return false;
    } on FirebaseAuthException catch (e) {
      _setError(_mapFirebaseAuthError(e));
      return false;
    } catch (e) {
      _setError('Gagal login dengan Google: $e');
      return false;
    }
  }

  Future<void> resendVerificationEmail() async {
    await _firebaseUser?.sendEmailVerification();
  }

  Future<bool> checkEmailVerified() async {
    await _firebaseUser?.reload();
    _firebaseUser = _auth.currentUser;

    if (_firebaseUser?.emailVerified ?? false) {
      return await _verifyTokenToBackend();
    }
    return false;
  }

  Future<bool> loginAfterEmailVerification() async {
    _setLoading();
    await _firebaseUser?.reload();
    _firebaseUser = _auth.currentUser;

    if (!(_firebaseUser?.emailVerified ?? false)) {
      _status = AuthStatus.emailNotVerified;
      notifyListeners();
      return false;
    }

    final credential = await _auth.signInWithEmailAndPassword(
      email: _tempEmail!,
      password: _tempPassword!,
    );
    _firebaseUser = credential.user;
    _tempEmail = null;
    _tempPassword = null;

    return await _verifyTokenToBackend();
  }

  Future<bool> _verifyTokenToBackend() async {
    final firebaseToken = await _firebaseUser?.getIdToken(true);
    if (firebaseToken == null) {
      _setError('Gagal mengambil token Firebase');
      return false;
    }

    try {
      final backendToken = await _repository.verifyFirebaseToken(firebaseToken);
      _backendToken = backendToken;
      await SecureStorageService.saveToken(backendToken);
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on Exception catch (e) {
      _setError(
        'Verifikasi token ke backend gagal. Pastikan service Go aktif dan URL API sudah benar. Detail: $e',
      );
      return false;
    }
  }


  Future<void> logout() async {
    await _auth.signOut();
    await _googleSignIn.signOut();
    await SecureStorageService.clearAll();
    _firebaseUser = null;
    _backendToken = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  void _setLoading() {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();
  }

  void _setError(String message) {
    _status = AuthStatus.error;
    _errorMessage = message;
    notifyListeners();
  }

  bool get _supportsGoogleSignIn {
    if (kIsWeb) return true;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  String _mapFirebaseError(String code) {
    return switch (code) {
      'email-already-in-use' => 'Email sudah terdaftar. Gunakan email lain.',
      'user-not-found' => 'Akun tidak ditemukan. Silakan daftar.',
      'wrong-password' => 'Password salah. Coba lagi.',
      'invalid-email' => 'Format email tidak valid.',
      'weak-password' => 'Password terlalu lemah. Minimal 6 karakter.',
      'network-request-failed' => 'Tidak ada koneksi internet.',
      _ => 'Terjadi kesalahan. Coba lagi.',
    };
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'account-exists-with-different-credential' =>
        'Email ini sudah terdaftar dengan metode login lain.',
      'invalid-credential' =>
        'Credential Google tidak valid. Coba login ulang.',
      'operation-not-allowed' =>
        'Login Google belum diaktifkan di Firebase Authentication.',
      'network-request-failed' =>
        'Koneksi internet bermasalah saat login Google.',
      _ => 'Firebase Auth error (${e.code}): ${e.message ?? 'tanpa detail'}',
    };
  }

  String _mapGooglePlatformError(PlatformException e) {
    final details = '${e.code} ${e.message ?? ''}'.toLowerCase();
    if (details.contains('10') ||
        details.contains('api_exception') ||
        details.contains('developer_error')) {
      return 'Google Sign-In ditolak oleh konfigurasi Android. Biasanya SHA-1/SHA-256 debug belum didaftarkan di Firebase.';
    }

    if (details.contains('sign_in_failed')) {
      return 'Google Sign-In gagal. Periksa koneksi, akun Google di device, dan konfigurasi Firebase.';
    }

    return 'Google Sign-In error (${e.code}): ${e.message ?? 'tanpa detail'}';
  }
}
