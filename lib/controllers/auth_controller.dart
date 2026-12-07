import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:math' show Random;
import 'package:flutter/foundation.dart';

class UserAddress {
  final String id;
  final String title;
  final String info;
  final String name;
  final String phone;
  final String address;
  final bool isPrimary;
  final DateTime? createdAt;
  final double? latitude;
  final double? longitude;

  const UserAddress({
    required this.id,
    required this.title,
    required this.info,
    required this.name,
    required this.phone,
    required this.address,
    required this.isPrimary,
    this.createdAt,
    this.latitude,
    this.longitude,
  });
}

class AuthController {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  static String? currentName;
  static String? currentUsername;
  static String? currentEmail;
  static bool isCurrentUserAdmin = false;

  static const Set<String> _verificationExemptEmails = {
    'admin@solea.store',
  };

  static bool isVerified(User user) {
    if (user.emailVerified) return true;
    final email = user.email?.trim().toLowerCase();
    return email != null &&
        _verificationExemptEmails.contains(email);
  }

  static final ValueNotifier<Uint8List?> photoNotifier =
      ValueNotifier<Uint8List?>(null);

  static void _applyPhoto(String? b64) {
    if (b64 == null || b64.isEmpty) {
      photoNotifier.value = null;
      return;
    }
    try {
      photoNotifier.value = base64Decode(b64);
    } catch (_) {
      photoNotifier.value = null;
    }
  }
  // Dipakai RegisterPage untuk menentukan pesan sukses.
  static bool lastVerificationEmailSent = false;

  static User? get firebaseUser => _auth.currentUser;
  static String? get currentUid => _auth.currentUser?.uid;

  static Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  static void _clearSession() {
    currentName = null;
    currentUsername = null;
    currentEmail = null;
    isCurrentUserAdmin = false;
    photoNotifier.value = null;
  }

  static String _emailKey(String email) =>
      email.trim().toLowerCase();

  static String _usernameKey(String username) =>
      username.trim().toLowerCase();

  // =========================================================
  // REGISTER FIREBASE
  // =========================================================

  static Future<String?> registerWithFirebase({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    lastVerificationEmailSent = false;

    final cleanName = name.trim();
    final cleanUsername = username.trim();
    final cleanEmail = email.trim();
    final usernameLower = _usernameKey(cleanUsername);

    if (cleanName.length < 3) {
      return 'Nama minimal 3 karakter.';
    }

    if (!RegExp(r'^[a-zA-Z0-9._]{3,20}$')
        .hasMatch(cleanUsername)) {
      return 'Username harus 3–20 karakter dan hanya boleh berisi huruf, angka, titik, atau underscore.';
    }

    if (!RegExp(r'^[\w.\-+]+@([\w-]+\.)+[a-zA-Z]{2,}$')
        .hasMatch(cleanEmail)) {
      return 'Format email tidak valid.';
    }

    if (password.length < 6) {
      return 'Password minimal 6 karakter.';
    }

    User? newUser;
    bool profileSaved = false;

    try {
      final credential =
          await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );

      newUser = credential.user;

      if (newUser == null) {
        await _auth.signOut();
        return 'Akun gagal dibuat. Silakan coba lagi.';
      }

      await newUser.updateDisplayName(cleanName);

      final userRef =
          _db.collection('users').doc(newUser.uid);

      final usernameRef =
          _db.collection('usernames').doc(usernameLower);

      // Simpan profil dan indeks username dalam satu batch.
      final batch = _db.batch();

      batch.set(userRef, {
        'uid': newUser.uid,
        'name': cleanName,
        'username': cleanUsername,
        'usernameLower': usernameLower,
        'email': cleanEmail,
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(usernameRef, {
        'uid': newUser.uid,
        'username': cleanUsername,
        'usernameLower': usernameLower,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      profileSaved = true;

      try {
        await newUser.sendEmailVerification();
        lastVerificationEmailSent = true;
      } on FirebaseAuthException {
        lastVerificationEmailSent = false;
      }

      await _auth.signOut();
      _clearSession();

      return null;
    } on FirebaseAuthException catch (e) {
      if (newUser != null && !profileSaved) {
        try {
          await newUser.delete();
        } catch (_) {}
      }

      try {
        await _auth.signOut();
      } catch (_) {}

      _clearSession();

      return _authErrorMessage(e);
    } on FirebaseException catch (e) {
      if (newUser != null && !profileSaved) {
        try {
          await newUser.delete();
        } catch (_) {}
      }

      try {
        await _auth.signOut();
      } catch (_) {}

      _clearSession();

      if (e.code == 'permission-denied') {
        return 'Firestore menolak penyimpanan profil. Periksa Rules dan pastikan username belum digunakan.';
      }

      return 'Gagal menyimpan profil ke Firestore (${e.code}).';
    } catch (_) {
      if (newUser != null && !profileSaved) {
        try {
          await newUser.delete();
        } catch (_) {}
      }

      try {
        await _auth.signOut();
      } catch (_) {}

      _clearSession();

      return 'Terjadi kesalahan saat membuat akun. Coba lagi.';
    }
  }

  // =========================================================
  // LOGIN FIREBASE
  // =========================================================

  static Future<String?> loginWithFirebase({
    required String email,
    required String password,
  }) async {
    try {
      final credential =
          await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        await _auth.signOut();
        _clearSession();
        return 'Login gagal. Silakan coba lagi.';
      }

      await user.reload();

      final refreshedUser = _auth.currentUser;

      if (refreshedUser == null) {
        _clearSession();
        return 'Sesi login berakhir. Silakan coba lagi.';
      }

      await refreshedUser.getIdToken(true);

      if (!AuthController.isVerified(refreshedUser)) {
        var resendSucceeded = false;

        try {
          await refreshedUser.sendEmailVerification();
          resendSucceeded = true;
        } on FirebaseAuthException {
          resendSucceeded = false;
        }

        await _auth.signOut();
        _clearSession();

        if (resendSucceeded) {
          return 'EMAIL_BELUM_DIVERIFIKASI: Kami sudah mengirim ulang tautan verifikasi ke emailmu. Buka email tersebut, klik tautannya, lalu login kembali.';
        }

        return 'EMAIL_BELUM_DIVERIFIKASI: Email belum terverifikasi dan tautan verifikasi gagal dikirim. Coba lagi nanti.';
      }

      await loadFirebaseProfile();

      return null;
    } on FirebaseAuthException catch (e) {
      try {
        await _auth.signOut();
      } catch (_) {}

      _clearSession();
      return _authErrorMessage(e);
    } on FirebaseException catch (e) {
      _clearSession();

      if (e.code == 'permission-denied') {
        return 'Akses profil ditolak oleh Firestore Rules. Pastikan email terverifikasi dan Rules sudah benar.';
      }

      return 'Gagal memuat profil (${e.code}). Coba lagi.';
    } catch (_) {
      _clearSession();
      return 'Tidak dapat terhubung ke layanan. Periksa internetmu.';
    }
  }

  // =========================================================
  // LOGIN / DAFTAR DENGAN GOOGLE
  // =========================================================

  static final Map<String, Future<void>> _profileCreation = {};

  static bool _isGoogleUser(User user) {
    return user.providerData.any((p) => p.providerId == 'google.com');
  }

  static Future<String?> signInWithGoogle() async {
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..setCustomParameters({'prompt': 'select_account'});

      final credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);

      final user = credential.user;

      if (user == null) {
        await _auth.signOut();
        _clearSession();
        return 'Login Google gagal. Silakan coba lagi.';
      }

      // Membuat profil bila akun ini baru, lalu memuat sesi.
      await loadFirebaseProfile();

      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
        case 'user-cancelled':
        case 'web-context-canceled':
          return null; // dibatalkan user, bukan error

        case 'popup-blocked':
          return 'Popup login diblokir browser. Izinkan popup untuk situs ini lalu coba lagi.';

        case 'account-exists-with-different-credential':
          return 'Email ini sudah terdaftar dengan metode login lain. Masuk menggunakan email dan password.';

        case 'unauthorized-domain':
          return 'Domain ini belum diizinkan untuk login Google. Tambahkan di Firebase Console > Authentication > Settings > Authorized domains.';

        case 'operation-not-allowed':
          return 'Login Google belum diaktifkan di Firebase Console.';

        default:
          try {
            await _auth.signOut();
          } catch (_) {}
          _clearSession();
          return _authErrorMessage(e);
      }
    } on FirebaseException catch (e) {
      try {
        await _auth.signOut();
      } catch (_) {}
      _clearSession();

      if (e.code == 'permission-denied') {
        return 'Profil gagal disimpan karena akses ditolak oleh Firestore Rules.';
      }

      return 'Gagal menyimpan profil (${e.code}). Coba lagi.';
    } catch (_) {
      try {
        await _auth.signOut();
      } catch (_) {}
      _clearSession();
      return 'Login Google gagal. Periksa internetmu lalu coba lagi.';
    }
  }

  static Future<void> _ensureGoogleProfile(User user) {
    return _profileCreation.putIfAbsent(user.uid, () async {
      try {
        await _createGoogleProfile(user);
      } finally {
        _profileCreation.remove(user.uid);
      }
    });
  }

  static Future<void> _createGoogleProfile(User user) async {
    final email = user.email;

    if (email == null || email.isEmpty) {
      throw FirebaseException(
        plugin: 'solea',
        code: 'google-no-email',
        message: 'Akun Google tidak memiliki alamat email.',
      );
    }

    final userRef = _db.collection('users').doc(user.uid);

    // Jangan menimpa profil yang sudah ada.
    if ((await userRef.get()).exists) return;

    final base = _usernameFromEmail(email);
    final displayName = user.displayName?.trim() ?? '';

    const maxAttempts = 6;

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final username = attempt == 0 ? base : _usernameWithSuffix(base);
      final usernameLower = _usernameKey(username);
      final name = displayName.length >= 3 ? displayName : username;

      final usernameRef =
          _db.collection('usernames').doc(usernameLower);

      final batch = _db.batch();

      batch.set(userRef, {
        'uid': user.uid,
        'name': name,
        'username': username,
        'usernameLower': usernameLower,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(usernameRef, {
        'uid': user.uid,
        'username': username,
        'usernameLower': usernameLower,
        'createdAt': FieldValue.serverTimestamp(),
      });

      try {
        await batch.commit();
        return;
      } on FirebaseException catch (e) {
        // Rules menolak kalau username sudah dipakai orang lain,
        // jadi coba lagi dengan angka tambahan.
        final canRetry =
            e.code == 'permission-denied' && attempt < maxAttempts - 1;
        if (!canRetry) rethrow;
      }
    }
  }

  static String _usernameFromEmail(String email) {
    final local = email.split('@').first.toLowerCase();

    final parts = local
        .split(RegExp(r'[._+\-]'))
        .where((p) => p.isNotEmpty)
        .toList();

    var cleaned = (parts.isNotEmpty ? parts.first : local)
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    if (cleaned.length > 14) cleaned = cleaned.substring(0, 14);

    final random = Random();
    while (cleaned.length < 3) {
      cleaned += random.nextInt(10).toString();
    }

    return cleaned;
  }

  static String _usernameWithSuffix(String base) {
    final suffix = (100 + Random().nextInt(900)).toString();
    final trimmed = base.length > 14 ? base.substring(0, 14) : base;
    return '$trimmed$suffix';
  }

  // =========================================================
  // MEMUAT PROFIL DARI FIRESTORE
  // =========================================================

  static Future<void> loadFirebaseProfile() async {
    final user = _auth.currentUser;

    if (user == null) {
      _clearSession();
      return;
    }

    if (!AuthController.isVerified(user)) {
      throw FirebaseAuthException(
        code: 'email-not-verified',
        message: 'Email belum diverifikasi.',
      );
    }

    var snapshot =
        await _db.collection('users').doc(user.uid).get();

    // Pengguna Google yang baru pertama kali masuk belum punya profil.
    // Profil dibuat otomatis (username dari bagian depan email).
    if (!snapshot.exists && _isGoogleUser(user)) {
      await _ensureGoogleProfile(user);
      snapshot = await _db.collection('users').doc(user.uid).get();
    }

    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'profile-not-found',
        message: 'Dokumen profil pengguna tidak ditemukan.',
      );
    }

    currentName =
        data['name'] as String? ??
        user.displayName ??
        'Pengguna SOLEA';

    currentUsername = data['username'] as String?;
    currentEmail = user.email;
    bool adminFromCollection = false;
    try {
      final adminDoc =
          await _db.collection('admins').doc(user.uid).get();
      adminFromCollection = adminDoc.exists;
    } catch (_) {}
    isCurrentUserAdmin = adminFromCollection ||
        (data['isAdmin'] == true) ||
        (data['role']?.toString().toLowerCase() == 'admin');
    _applyPhoto(data['photoBase64'] as String?);
  }

  // =========================================================
  // MEMPERBARUI NAMA PROFIL FIREBASE
  // =========================================================

  static Future<String?> updateFirebaseProfile({
    required String name,
  }) async {
    final cleanName = name.trim();

    if (cleanName.length < 3) {
      return 'Nama minimal 3 karakter.';
    }

    final user = _auth.currentUser;

    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }

    if (!AuthController.isVerified(user)) {
      return 'Verifikasi email terlebih dahulu.';
    }

    try {
      await _db.collection('users').doc(user.uid).update({
        'name': cleanName,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      try {
        await user.updateDisplayName(cleanName);
      } on FirebaseAuthException {
        // Profil utama tetap menggunakan data Firestore.
      }

      currentName = cleanName;
      currentEmail = user.email;

      return null;
    } on FirebaseAuthException catch (e) {
      return _authErrorMessage(e);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Perubahan nama ditolak Firestore Rules. Pastikan pengguna sudah login, email terverifikasi, dan aturan update users mengizinkan field name serta updatedAt.';
      }

      if (e.code == 'not-found') {
        return 'Dokumen profil tidak ditemukan di Firestore.';
      }

      return 'Gagal menyimpan nama ke Firestore (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat menyimpan profil. Coba lagi.';
    }
  }

  // =========================================================
  // MEMPERBARUI FOTO PROFIL
  // =========================================================

  static const int _maxPhotoBytes = 500 * 1024;

  static Future<String?> updateProfilePhoto(Uint8List? bytes) async {
    final user = _auth.currentUser;
    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }
    if (bytes != null && bytes.length > _maxPhotoBytes) {
      return 'Ukuran foto terlalu besar. Pilih foto yang lebih kecil.';
    }
    try {
      await _db.collection('users').doc(user.uid).update({
        'photoBase64': bytes == null ? FieldValue.delete() : base64Encode(bytes),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      photoNotifier.value = bytes;
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Ditolak Firestore Rules. Izinkan field photoBase64 pada update users.';
      }
      return 'Gagal menyimpan foto (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat menyimpan foto.';
    }
  }

  static String _localAddressesKey(String uid) => 'solea_addresses_$uid';

  static Map<String, dynamic> _addressToMap(UserAddress item) => {
        'id': item.id,
        'title': item.title,
        'info': item.info,
        'name': item.name,
        'phone': item.phone,
        'address': item.address,
        'isPrimary': item.isPrimary,
        'createdAtMs':
            (item.createdAt ?? DateTime.now()).millisecondsSinceEpoch,
        if (item.latitude != null) 'latitude': item.latitude,
        if (item.longitude != null) 'longitude': item.longitude,
      };

  static double? _toNullableDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static UserAddress? _addressFromMap(Map<dynamic, dynamic> raw) {
    final name = raw['name']?.toString() ?? '';
    final phone = raw['phone']?.toString() ?? '';
    final address = raw['address']?.toString() ?? '';
    if (name.trim().isEmpty && address.trim().isEmpty) return null;

    final id = raw['id']?.toString().trim() ?? '';
    final rawTitle = raw['title']?.toString().trim() ?? '';
    final hasInfo = raw.containsKey('info');
    final rawInfo = raw['info']?.toString().trim() ?? '';
    final isPrimary = raw['isPrimary'] == true;

    DateTime? createdAt;
    final rawCreatedAtMs = raw['createdAtMs'];
    if (rawCreatedAtMs is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreatedAtMs);
    } else if (rawCreatedAtMs is num) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreatedAtMs.toInt());
    }

    return UserAddress(
      id: id.isEmpty ? 'primary' : id,
      title: rawTitle.isEmpty ? 'Alamat pengiriman' : rawTitle,
      info: hasInfo
          ? rawInfo
          : (isPrimary ? 'Alamat utama akun kamu' : ''),
      name: name,
      phone: phone,
      address: address,
      isPrimary: isPrimary,
      createdAt: createdAt,
      latitude: _toNullableDouble(raw['latitude']),
      longitude: _toNullableDouble(raw['longitude']),
    );
  }

  static List<UserAddress> _normalizeAddressList(List<UserAddress> input) {
    if (input.isEmpty) return <UserAddress>[];

    final list = List<UserAddress>.from(input);
    list.sort((a, b) {
      if (a.isPrimary != b.isPrimary) {
        return a.isPrimary ? -1 : 1;
      }
      final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return bTime.compareTo(aTime);
    });

    if (!list.any((item) => item.isPrimary)) {
      final first = list.first;
      list[0] = UserAddress(
        id: first.id,
        title: first.title,
        info: first.info,
        name: first.name,
        phone: first.phone,
        address: first.address,
        isPrimary: true,
        createdAt: first.createdAt,
        latitude: first.latitude,
        longitude: first.longitude,
      );
    }

    return list;
  }

  static Future<List<UserAddress>> _loadLocalAddresses(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localAddressesKey(uid));
      if (raw == null || raw.isEmpty) return <UserAddress>[];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return <UserAddress>[];

      final list = <UserAddress>[];
      for (final item in decoded) {
        if (item is Map) {
          final parsed = _addressFromMap(item);
          if (parsed != null) list.add(parsed);
        }
      }
      return _normalizeAddressList(list);
    } catch (_) {
      return <UserAddress>[];
    }
  }

  static Future<void> _saveLocalAddresses(
    String uid,
    List<UserAddress> addresses,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (addresses.isEmpty) {
        await prefs.remove(_localAddressesKey(uid));
      } else {
        final encoded = jsonEncode(
          addresses.map(_addressToMap).toList(),
        );
        await prefs.setString(_localAddressesKey(uid), encoded);
      }
    } catch (_) {}
  }

  static Future<String?> _persistAddressesToFirestore({
    required String uid,
    required List<UserAddress> addresses,
  }) async {
    final normalized = _normalizeAddressList(addresses);
    final addressRef = _db
        .collection('users')
        .doc(uid)
        .collection('addresses')
        .doc('primary');

    if (normalized.isEmpty) {
      try {
        await addressRef.delete();
        await _saveLocalAddresses(uid, const <UserAddress>[]);
        return null;
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          await _saveLocalAddresses(uid, const <UserAddress>[]);
          return null;
        }
        if (e.code == 'permission-denied') {
          return 'Alamat utama tidak dapat dihapus karena aturan Firestore. Gunakan Edit alamat untuk mengubahnya.';
        }
        return 'Gagal menghapus alamat (${e.code}).';
      }
    }

    final primary = normalized.first;
    final snapshot = await addressRef.get();

    final baseData = <String, dynamic>{
      'uid': uid,
      'name': primary.name,
      'phone': primary.phone,
      'address': primary.address,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (!snapshot.exists) {
      baseData['createdAt'] = FieldValue.serverTimestamp();
    }

    final fullData = <String, dynamic>{
      ...baseData,
      'title': primary.title,
      'info': primary.info,
      'items': normalized.map(_addressToMap).toList(),
    };

    try {
      await addressRef.set(fullData, SetOptions(merge: true));
      await _saveLocalAddresses(uid, normalized);
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Fallback jika Firestore Rules hanya mengizinkan field dasar
        // (uid, name, phone, address, createdAt, updatedAt) pada doc primary.
        try {
          await addressRef.set(baseData, SetOptions(merge: true));
          await _saveLocalAddresses(uid, normalized);
          return null;
        } on FirebaseException catch (inner) {
          if (inner.code == 'permission-denied') {
            return 'Akses alamat ditolak Firestore Rules. Periksa aturan akses alamat.';
          }
          return 'Gagal menyimpan alamat (${inner.code}).';
        }
      }
      return 'Gagal menyimpan alamat (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat menyimpan alamat.';
    }
  }

  // =========================================================
  // MEMUAT DAFTAR ALAMAT DARI FIRESTORE
  // =========================================================

  static Future<List<UserAddress>> loadFirebaseAddresses() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Silakan login kembali.');
    }

    if (!AuthController.isVerified(user)) {
      throw StateError('Verifikasi email terlebih dahulu.');
    }

    final snapshot = await _db
        .collection('users')
        .doc(user.uid)
        .collection('addresses')
        .doc('primary')
        .get();

    final localList = await _loadLocalAddresses(user.uid);

    if (!snapshot.exists) {
      return localList;
    }

    final data = snapshot.data();
    if (data == null) {
      return localList;
    }

    // 1. Jika dokumen Firestore sudah menyimpan daftar items, gunakan itu.
    final rawItems = data['items'];
    if (rawItems is List && rawItems.isNotEmpty) {
      final parsed = <UserAddress>[];
      for (final raw in rawItems) {
        if (raw is Map) {
          final item = _addressFromMap(raw);
          if (item != null) parsed.add(item);
        }
      }
      if (parsed.isNotEmpty) {
        final normalized = _normalizeAddressList(parsed);
        await _saveLocalAddresses(user.uid, normalized);
        return normalized;
      }
    }

    // 2. Jika ada daftar tersimpan lokal (saat rules membatasi field Firestore),
    // gunakan daftar lokal yang sinkron dengan primary doc.
    if (localList.isNotEmpty) {
      return localList;
    }

    // 3. Fallback ke data alamat tunggal lama pada doc primary.
    final rawTitle = data['title']?.toString().trim() ?? '';
    final hasInfo = data.containsKey('info');
    final rawInfo = data['info']?.toString().trim() ?? '';
    final rawCreatedAt = data['createdAt'];
    DateTime? createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      createdAt = rawCreatedAt;
    }

    return [
      UserAddress(
        id: 'primary',
        title: rawTitle.isEmpty ? 'Alamat pengiriman' : rawTitle,
        info: hasInfo ? rawInfo : 'Alamat utama akun kamu',
        name: data['name']?.toString() ?? '',
        phone: data['phone']?.toString() ?? '',
        address: data['address']?.toString() ?? '',
        isPrimary: true,
        createdAt: createdAt,
        latitude: _toNullableDouble(data['latitude']),
        longitude: _toNullableDouble(data['longitude']),
      ),
    ];
  }

  // =========================================================
  // MEMUAT ALAMAT UTAMA DARI FIRESTORE
  // =========================================================

  static Future<Map<String, String>?> loadFirebaseAddress() async {
    final addresses = await loadFirebaseAddresses();

    if (addresses.isEmpty) return null;

    final primary = addresses.first;

    return {
      'id': primary.id,
      'title': primary.title,
      'info': primary.info,
      'name': primary.name,
      'phone': primary.phone,
      'address': primary.address,
    };
  }

  // =========================================================
  // MENYIMPAN ALAMAT KE FIRESTORE
  // =========================================================

  static Future<String?> saveFirebaseAddress({
    String? id,
    String title = 'Alamat pengiriman',
    String info = '',
    required String name,
    required String phone,
    required String address,
    bool isPrimary = false,
    double? latitude,
    double? longitude,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }

    if (!AuthController.isVerified(user)) {
      return 'Verifikasi email terlebih dahulu.';
    }

    final cleanTitle = title.trim();
    final cleanInfo = info.trim();
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    final cleanAddress = address.trim();

    if (cleanTitle.length < 2) {
      return 'Judul alamat minimal 2 karakter.';
    }

    if (cleanName.length < 3) {
      return 'Nama penerima minimal 3 karakter.';
    }

    if (cleanPhone.length < 8) {
      return 'Nomor HP minimal 8 karakter.';
    }

    if (cleanAddress.length < 10) {
      return 'Alamat lengkap minimal 10 karakter.';
    }

    try {
      final current = await loadFirebaseAddresses();
      final isCreating = id == null || id.trim().isEmpty;
      final isFirstAddress = current.isEmpty;

      final targetId = isCreating
          ? (isFirstAddress
              ? 'primary'
              : 'addr_${DateTime.now().microsecondsSinceEpoch}')
          : id;

      final existingIndex = current.indexWhere((item) => item.id == targetId);
      final existingCreatedAt =
          existingIndex != -1 ? current[existingIndex].createdAt : null;
      final existingIsPrimary =
          existingIndex != -1 && current[existingIndex].isPrimary;

      final otherHasPrimary = current.any(
        (item) => item.id != targetId && item.isPrimary,
      );

      final effectiveIsPrimary = isFirstAddress ||
          isPrimary ||
          (!otherHasPrimary && (isCreating ? false : existingIsPrimary));

      final updatedList = <UserAddress>[
        for (final item in current)
          if (item.id != targetId)
            UserAddress(
              id: item.id,
              title: item.title,
              info: item.info,
              name: item.name,
              phone: item.phone,
              address: item.address,
              isPrimary: effectiveIsPrimary ? false : item.isPrimary,
              createdAt: item.createdAt,
              latitude: item.latitude,
              longitude: item.longitude,
            ),
        UserAddress(
          id: targetId,
          title: cleanTitle,
          info: cleanInfo,
          name: cleanName,
          phone: cleanPhone,
          address: cleanAddress,
          isPrimary: effectiveIsPrimary,
          createdAt: existingCreatedAt ?? DateTime.now(),
          latitude: latitude,
          longitude: longitude,
        ),
      ];

      return await _persistAddressesToFirestore(
        uid: user.uid,
        addresses: updatedList,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Akses alamat ditolak Firestore Rules. Periksa aturan akses alamat.';
      }

      return 'Gagal menyimpan alamat (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat menyimpan alamat.';
    }
  }

  // =========================================================
  // MENGATUR ALAMAT UTAMA
  // =========================================================

  static Future<String?> setPrimaryFirebaseAddress(String id) async {
    final user = _auth.currentUser;

    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }

    if (!AuthController.isVerified(user)) {
      return 'Verifikasi email terlebih dahulu.';
    }

    try {
      final current = await loadFirebaseAddresses();
      if (current.isEmpty) return 'Alamat tidak ditemukan.';

      final updatedList = [
        for (final item in current)
          UserAddress(
            id: item.id,
            title: item.title,
            info: item.info,
            name: item.name,
            phone: item.phone,
            address: item.address,
            isPrimary: item.id == id,
            createdAt: item.createdAt,
            latitude: item.latitude,
            longitude: item.longitude,
          ),
      ];

      return await _persistAddressesToFirestore(
        uid: user.uid,
        addresses: updatedList,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Akses alamat ditolak Firestore Rules. Periksa aturan akses alamat.';
      }

      return 'Gagal mengubah alamat utama (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat mengubah alamat utama.';
    }
  }

  // =========================================================
  // MENGHAPUS ALAMAT DARI FIRESTORE
  // =========================================================

  static Future<String?> deleteFirebaseAddress(String id) async {
    final user = _auth.currentUser;

    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }

    if (!AuthController.isVerified(user)) {
      return 'Verifikasi email terlebih dahulu.';
    }

    try {
      final current = await loadFirebaseAddresses();
      final remaining = current.where((item) => item.id != id).toList();

      return await _persistAddressesToFirestore(
        uid: user.uid,
        addresses: remaining,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Akses alamat ditolak Firestore Rules. Periksa aturan akses alamat.';
      }

      return 'Gagal menghapus alamat (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat menghapus alamat.';
    }
  }

  // =========================================================
  // LUPA PASSWORD
  // =========================================================

  static Future<String?> sendFirebasePasswordResetEmail(
    String email,
  ) async {
    if (email.trim().isEmpty) {
      return 'Masukkan email terlebih dahulu.';
    }

    try {
      await _auth.sendPasswordResetEmail(
        email: email.trim(),
      );

      return null;
    } on FirebaseAuthException catch (e) {
      return _authErrorMessage(e);
    } catch (_) {
      return 'Gagal mengirim email reset password.';
    }
  }

  // =========================================================
  // GANTI PASSWORD
  // =========================================================

  static Future<String?> changeFirebasePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;

    if (user == null || user.email == null) {
      return 'Silakan login terlebih dahulu.';
    }

    if (!AuthController.isVerified(user)) {
      return 'Verifikasi email terlebih dahulu.';
    }

    if (oldPassword.isEmpty || newPassword.isEmpty) {
      return 'Semua kolom password wajib diisi.';
    }

    if (newPassword.length < 6) {
      return 'Password baru minimal 6 karakter.';
    }

    if (oldPassword == newPassword) {
      return 'Password baru harus berbeda dari password lama.';
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: oldPassword,
      );

      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);

      return null;
    } on FirebaseAuthException catch (e) {
      return _authErrorMessage(e);
    } catch (_) {
      return 'Gagal mengubah password.';
    }
  }

  // =========================================================
  // LOGOUT FIREBASE
  // =========================================================

  static Future<void> logoutFromFirebase() async {
    _clearSession();
    await _auth.signOut();
  }

  static Future<void> logout() => logoutFromFirebase();

  // =========================================================
  // PESAN ERROR FIREBASE AUTH
  // =========================================================

  static String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan login.';

      case 'invalid-email':
        return 'Format email tidak valid.';

      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';

      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';

      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';

      case 'network-request-failed':
        return 'Jaringan bermasalah. Periksa koneksi internetmu.';

      case 'requires-recent-login':
        return 'Silakan login ulang sebelum melakukan perubahan ini.';

      default:
        return 'Autentikasi gagal (${e.code}).';
    }
  }

  // =========================================================
  // KOMPATIBILITAS AKUN LOKAL LAMA
  // =========================================================

  static final Map<String, Map<String, String>> _localAccounts = {
    'syaaxi@gmail.com': {
      'name': 'Syaaxi',
      'username': 'syaaxi',
      'email': 'Syaaxi@gmail.com',
      'password': '123456',
    },
  };

  static bool emailExists(String email) =>
      _localAccounts.containsKey(_emailKey(email));

  static bool usernameExists(String username) =>
      _localAccounts.values.any(
        (a) => _usernameKey(a['username'] ?? '') ==
            _usernameKey(username),
      );

  static bool login(String identifier, String password) {
    for (final account in _localAccounts.values) {
      if ((_emailKey(account['email'] ?? '') ==
                  _emailKey(identifier) ||
              _usernameKey(account['username'] ?? '') ==
                  _usernameKey(identifier)) &&
          account['password'] == password) {
        currentName = account['name'];
        currentUsername = account['username'];
        currentEmail = account['email'];
        return true;
      }
    }

    return false;
  }

  static String? register(
    String name,
    String email,
    String password, {
    String? username,
  }) {
    final cleanName = name.trim();
    final cleanEmail = email.trim();

    final cleanUsername =
        username?.trim().isNotEmpty == true
            ? username!.trim()
            : cleanName.toLowerCase().replaceAll(
                  RegExp(r'[^a-z0-9._]'),
                  '',
                );

    if (cleanName.length < 3) {
      return 'Nama minimal 3 karakter.';
    }

    if (!RegExp(r'^[\w.\-+]+@([\w-]+\.)+[a-zA-Z]{2,}$')
        .hasMatch(cleanEmail)) {
      return 'Format email tidak valid.';
    }

    if (password.length < 6) {
      return 'Password minimal 6 karakter.';
    }

    if (emailExists(cleanEmail)) {
      return 'Email sudah terdaftar.';
    }

    if (usernameExists(cleanUsername)) {
      return 'Username sudah digunakan.';
    }

    _localAccounts[_emailKey(cleanEmail)] = {
      'name': cleanName,
      'username': cleanUsername,
      'email': cleanEmail,
      'password': password,
    };

    currentName = cleanName;
    currentUsername = cleanUsername;
    currentEmail = cleanEmail;

    return null;
  }

  static String? updateProfile(String name, String email) {
    final oldKey = _emailKey(currentEmail ?? '');
    final newKey = _emailKey(email);
    final account = _localAccounts[oldKey];

    if (account == null) {
      return 'Profil Firebase belum diintegrasikan ke halaman ini.';
    }

    if (newKey != oldKey && _localAccounts.containsKey(newKey)) {
      return 'Email sudah digunakan akun lain.';
    }

    if (name.trim().length < 3) {
      return 'Nama minimal 3 karakter.';
    }

    _localAccounts.remove(oldKey);

    account['name'] = name.trim();
    account['email'] = email.trim();

    _localAccounts[newKey] = account;

    currentName = account['name'];
    currentEmail = account['email'];
    currentUsername = account['username'];

    return null;
  }
}