import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'cloud_sync_service.dart';
import 'firebase_runtime_config.dart';

class FirebaseConfigurationMissingException implements Exception {
  const FirebaseConfigurationMissingException();
}

class AccountSyncController extends ChangeNotifier {
  AccountSyncController({CloudSyncService? cloudSyncService})
      : _cloudSyncService = cloudSyncService ?? CloudSyncService();

  static const MethodChannel _accountChannel =
      MethodChannel('gps_bahar/accounts');

  final CloudSyncService _cloudSyncService;
  Future<void>? _initialization;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _autoSyncTimer;
  User? _user;
  bool _isConfigured = false;
  bool _isBusy = false;
  bool _disposed = false;
  bool _googleInitialized = false;
  String? _statusKey;
  int _restoreRevision = 0;
  CloudSyncResult? _lastSyncResult;

  User? get user => _user;
  bool get isConfigured => _isConfigured;
  bool get isBusy => _isBusy;
  String? get statusKey => _statusKey;
  int get restoreRevision => _restoreRevision;
  CloudSyncResult? get lastSyncResult => _lastSyncResult;

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    if (!FirebaseRuntimeConfig.isConfigured) {
      _isConfigured = false;
      _notify();
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseRuntimeConfig.options,
        );
      }
      _isConfigured = true;
      _user = FirebaseAuth.instance.currentUser;
      await _authSubscription?.cancel();
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        (user) {
          _user = user;
          _notify();
          if (user != null) unawaited(syncIfEnabled());
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('GPS Bahar authentication state error: $error');
          debugPrintStack(stackTrace: stackTrace);
          _statusKey = 'تعذّر تحديث حالة الحساب';
          _notify();
        },
      );
      _connectivitySubscription =
          Connectivity().onConnectivityChanged.listen(
        (results) {
          if (results.any((result) => result != ConnectivityResult.none)) {
            _scheduleAutoSync();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('GPS Bahar connectivity stream error: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      );
      _notify();
      if (_user != null) unawaited(syncIfEnabled());
    } catch (error, stackTrace) {
      debugPrint('Unable to initialize Firebase for GPS Bahar: $error');
      debugPrintStack(stackTrace: stackTrace);
      _isConfigured = false;
      _statusKey = 'تعذّر تهيئة خدمة الحساب';
      _notify();
    }
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: FirebaseRuntimeConfig.googleServerClientId,
    );
    _googleInitialized = true;
  }

  /// Starts Google authentication only after an explicit user action.
  ///
  /// When [chooseAnotherAccount] is true, the app-level Google selection is
  /// cleared first so the next credential flow can ask the user to choose.
  Future<void> signInWithGoogle({bool chooseAnotherAccount = false}) async {
    await initialize();
    if (!_isConfigured) {
      _statusKey = 'خدمة الحساب غير مهيأة بعد';
      _notify();
      throw const FirebaseConfigurationMissingException();
    }

    _setBusy(true);
    try {
      await _ensureGoogleInitialized();
      if (chooseAnotherAccount) {
        await GoogleSignIn.instance.signOut();
      }

      final googleUser = await GoogleSignIn.instance.authenticate();
      final googleAuthentication = googleUser.authentication;
      final idToken = googleAuthentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Google did not return an ID token.');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);
      _user = userCredential.user;
      _statusKey = 'تم ربط حساب Google';
      _notify();
    } catch (error, stackTrace) {
      debugPrint('Google sign-in failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_user == null) _statusKey = 'تعذّر تسجيل الدخول بحساب Google';
      _notify();
      rethrow;
    } finally {
      _setBusy(false);
    }
  }

  /// Opens Android's system Add Account screen. It does not sign out the
  /// current Firebase user or silently add/select an account.
  Future<void> addGoogleAccountToDevice() async {
    try {
      final result =
          await _accountChannel.invokeMethod<bool>('addGoogleAccount');
      if (result != true) {
        throw PlatformException(
          code: 'add_account_unavailable',
          message: 'Android did not open the Add Google account screen.',
        );
      }
      _statusKey = 'أكمل إضافة الحساب ثم ارجع إلى GPS Bahar';
      _notify();
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Unable to open Android Add Account screen: $error');
      debugPrintStack(stackTrace: stackTrace);
      _statusKey = 'تعذّر فتح إضافة حساب Google';
      _notify();
      rethrow;
    }
  }

  Future<void> signOut() async {
    _setBusy(true);
    try {
      if (_isConfigured) {
        await FirebaseAuth.instance.signOut();
      }
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
      _user = null;
      _statusKey = 'تم تسجيل الخروج؛ بيانات الهاتف محفوظة';
      _notify();
    } finally {
      _setBusy(false);
    }
  }

  /// The first sync is always user initiated. It enables automatic background
  /// sync only after the user has explicitly started a successful sync.
  Future<CloudSyncResult> syncNow({
    bool allowAccountTransfer = false,
  }) async {
    final currentUser = _user;
    if (currentUser == null) {
      throw StateError('Sign in before synchronizing data.');
    }
    await initialize();
    if (!_isConfigured) throw const FirebaseConfigurationMissingException();

    _setBusy(true);
    _statusKey = 'جارٍ مزامنة البيانات';
    _notify();
    try {
      final result = await _cloudSyncService.sync(
        uid: currentUser.uid,
        allowAccountTransfer: allowAccountTransfer,
      );
      _lastSyncResult = result;
      _restoreRevision++;
      _statusKey = 'اكتملت المزامنة';
      _notify();
      return result;
    } on AccountDataOwnershipException {
      _statusKey = 'بيانات الهاتف مرتبطة بحساب آخر';
      _notify();
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('GPS Bahar cloud sync failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _statusKey = 'تعذّرت المزامنة؛ ستبقى البيانات محفوظة في الهاتف';
      _notify();
      rethrow;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> markLocalDataChanged(String category) async {
    if (_disposed) return;

    // Persist the dirty marker before the local save completes, including
    // edits made while signed out or offline.
    try {
      await _cloudSyncService.markLocalChanged(category);
      final currentUser = _user;
      if (_isConfigured &&
          currentUser != null &&
          await _cloudSyncService.canAutoSync(currentUser.uid)) {
        _scheduleAutoSync();
      }
    } catch (error, stackTrace) {
      debugPrint('Unable to queue local cloud sync: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> syncIfEnabled() async {
    final currentUser = _user;
    if (currentUser == null || !_isConfigured || _isBusy || _disposed) return;
    try {
      if (await _cloudSyncService.canAutoSync(currentUser.uid)) {
        await syncNow();
      }
    } on AccountDataOwnershipException {
      // A different account must never receive local data without consent.
    } catch (error, stackTrace) {
      debugPrint('Automatic GPS Bahar sync is pending: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _scheduleAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(seconds: 3), () {
      unawaited(syncIfEnabled());
    });
  }

  void _setBusy(bool value) {
    _isBusy = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _autoSyncTimer?.cancel();
    _authSubscription?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
